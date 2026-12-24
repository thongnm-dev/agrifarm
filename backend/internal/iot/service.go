package iot

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrClaimInvalid  = httpx.Validation("Mã thiết bị hoặc mã kích hoạt không đúng", map[string]string{"claim_code": "invalid"})
	ErrDeviceClaimed = httpx.Conflict("DEVICE_CLAIMED", "Thiết bị đã được kích hoạt cho một trang trại khác")
	ErrAlreadyAdded  = httpx.Conflict("DEVICE_ALREADY_ADDED", "Thiết bị đã có trong trang trại")
	ErrTooManyClaims = httpx.NewError(http.StatusTooManyRequests, "TOO_MANY_ATTEMPTS",
		"Bạn đã nhập sai mã quá nhiều lần, vui lòng thử lại sau 15 phút")
	ErrNotSoilSensor = httpx.Validation("Chỉ cảm biến độ ẩm đất mới cần hiệu chuẩn", map[string]string{"type": "not_soil_moisture"})
)

const (
	claimFailWindow = 15 * time.Minute
	claimFailLimit  = 10
)

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
	pub Publisher
	// kick đánh thức vòng đối soát luật tưới để gửi cấu hình ngay (không chặn).
	kick chan struct{}
}

func NewService(db *pgxpool.Pool) *Service {
	return &Service{db: db, now: time.Now, kick: make(chan struct{}, 1)}
}

// ---------- Thiết bị ----------

type ClaimInput struct {
	Serial    string     `json:"serial"`
	ClaimCode string     `json:"claim_code"`
	Name      *string    `json:"name"`
	OrchardID *uuid.UUID `json:"orchard_id"`
	BlockID   *uuid.UUID `json:"block_id"`
}

type DeviceInput struct {
	Name      *string    `json:"name"`
	OrchardID *uuid.UUID `json:"orchard_id"`
	BlockID   *uuid.UUID `json:"block_id"`
}

// checkLocation: vườn/khu vực thuộc trang trại và khu vực nằm trong vườn đã chọn.
func checkLocation(ctx context.Context, q dbutil.Queryer, farmID uuid.UUID, orchardID, blockID *uuid.UUID) error {
	if orchardID != nil {
		if err := dbutil.EnsureInFarm(ctx, q, "orchards", farmID, *orchardID, "orchard_id"); err != nil {
			return err
		}
	}
	if blockID != nil {
		if orchardID == nil {
			return httpx.Validation("Chọn vườn trước khi chọn khu vực", map[string]string{"orchard_id": "required"})
		}
		var ok bool
		if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM orchard_blocks WHERE id=$1 AND orchard_id=$2
			AND farm_id=$3 AND deleted_at IS NULL)`, *blockID, *orchardID, farmID).Scan(&ok); err != nil {
			return err
		}
		if !ok {
			return httpx.Validation("Khu vực không thuộc vườn đã chọn", map[string]string{"block_id": "not_found"})
		}
	}
	return nil
}

func (s *Service) Claim(ctx context.Context, farmID, userID uuid.UUID, in ClaimInput) (*Device, error) {
	serial := strings.ToUpper(strings.TrimSpace(in.Serial))
	code := normalizeCode(in.ClaimCode)
	if serial == "" || code == "" {
		return nil, httpx.Validation("Nhập mã thiết bị và mã kích hoạt trên vỏ hộp", map[string]string{"serial": "required"})
	}
	if err := checkLocation(ctx, s.db, farmID, in.OrchardID, in.BlockID); err != nil {
		return nil, err
	}
	var failures int
	if err := s.db.QueryRow(ctx, `SELECT count(*) FROM audit_logs WHERE farm_id=$1 AND action='device.claim_failed'
		AND created_at > $2`, farmID, s.now().Add(-claimFailWindow)).Scan(&failures); err != nil {
		return nil, err
	}
	if failures >= claimFailLimit {
		return nil, ErrTooManyClaims
	}
	var id uuid.UUID
	var claimHash []byte
	var owner *uuid.UUID
	err := s.db.QueryRow(ctx, `SELECT id, claim_code_hash, farm_id FROM devices WHERE serial=$1`, serial).
		Scan(&id, &claimHash, &owner)
	if errors.Is(err, pgx.ErrNoRows) || (err == nil && string(claimHash) != string(hashSecret(code))) {
		_, _ = s.db.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, payload)
			VALUES ($1,$2,'device.claim_failed','device',$3)`, farmID, userID, mustJSON(map[string]string{"serial": serial}))
		return nil, ErrClaimInvalid
	}
	if err != nil {
		return nil, err
	}
	if owner != nil {
		if *owner == farmID {
			return nil, ErrAlreadyAdded
		}
		return nil, ErrDeviceClaimed
	}
	name := serial
	if v := dbutil.NZ(in.Name); v != nil {
		name = *v
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE devices SET farm_id=$2, name=$3, orchard_id=$4, block_id=$5, claimed_at=now(),
			updated_at=now() WHERE id=$1 AND farm_id IS NULL`, id, farmID, name, in.OrchardID, in.BlockID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return ErrDeviceClaimed
		}
		if _, err := tx.Exec(ctx, `INSERT INTO device_events (device_id, farm_id, kind, payload) VALUES ($1,$2,'CLAIMED',$3)`,
			id, farmID, mustJSON(map[string]any{"user_id": userID})); err != nil {
			return err
		}
		// Thiết bị đã kết nối trước khi được kích hoạt: tạo cảm biến từ danh sách kênh nó đã báo.
		var announced []byte
		if err := tx.QueryRow(ctx, `SELECT announced FROM devices WHERE id=$1`, id).Scan(&announced); err != nil {
			return err
		}
		if len(announced) > 0 {
			var list []announcedSensor
			if json.Unmarshal(announced, &list) == nil {
				if err := upsertSensors(ctx, tx, farmID, id, list); err != nil {
					return err
				}
			}
		}
		_, err = tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
			VALUES ($1,$2,'device.claim','device',$3,$4)`, farmID, userID, id, mustJSON(map[string]string{"serial": serial}))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetDevice(ctx, farmID, id)
}

func mustJSON(v any) []byte {
	b, _ := json.Marshal(v)
	return b
}

const deviceSelect = `SELECT d.id, d.serial, d.kind, COALESCE(d.name, d.serial), d.orchard_id, o.name, d.block_id, b.name,
	d.firmware, COALESCE(d.sample_sec, 0), d.online, d.last_seen_at, d.claimed_at,
	(SELECT count(*) FROM sensors s WHERE s.device_id=d.id AND s.deleted_at IS NULL),
	d.panel_mode, d.estop, d.state_at, d.announced_outputs, d.outputs
	FROM devices d LEFT JOIN orchards o ON o.id=d.orchard_id LEFT JOIN orchard_blocks b ON b.id=d.block_id`

func (s *Service) scanDevices(rows pgx.Rows) ([]Device, error) {
	defer rows.Close()
	now := s.now()
	out := []Device{}
	for rows.Next() {
		var d Device
		var announced, states []byte
		if err := rows.Scan(&d.ID, &d.Serial, &d.Kind, &d.Name, &d.OrchardID, &d.OrchardName, &d.BlockID, &d.BlockName,
			&d.Firmware, &d.SampleSec, &d.Online, &d.LastSeenAt, &d.ClaimedAt, &d.SensorCount,
			&d.PanelMode, &d.EStop, &d.StateAt, &announced, &states); err != nil {
			return nil, err
		}
		d.Outputs = deviceOutputs(announced, states)
		d.Online = deviceOnline(d.Online, d.LastSeenAt, d.SampleSec, now)
		if d.SampleSec == 0 {
			d.SampleSec = defaultSampleSec
		}
		out = append(out, d)
	}
	return out, rows.Err()
}

func deviceOutputs(announced, states []byte) []DeviceOutput {
	var list []announcedSensor
	_ = json.Unmarshal(announced, &list)
	on := map[string]bool{}
	_ = json.Unmarshal(states, &on)
	out := make([]DeviceOutput, 0, len(list))
	for _, a := range list {
		o := DeviceOutput{Channel: a.Channel, Type: a.Type}
		if v, ok := on[a.Channel]; ok {
			o.On = &v
		}
		out = append(out, o)
	}
	return out
}

func (s *Service) ListDevices(ctx context.Context, farmID uuid.UUID) ([]Device, error) {
	rows, err := s.db.Query(ctx, deviceSelect+` WHERE d.farm_id=$1 ORDER BY o.name NULLS LAST, d.name`, farmID)
	if err != nil {
		return nil, err
	}
	return s.scanDevices(rows)
}

func (s *Service) GetDevice(ctx context.Context, farmID, id uuid.UUID) (*Device, error) {
	rows, err := s.db.Query(ctx, deviceSelect+` WHERE d.farm_id=$1 AND d.id=$2`, farmID, id)
	if err != nil {
		return nil, err
	}
	items, err := s.scanDevices(rows)
	if err != nil {
		return nil, err
	}
	if len(items) == 0 {
		return nil, httpx.ErrNotFound
	}
	return &items[0], nil
}

func (s *Service) UpdateDevice(ctx context.Context, farmID, userID, id uuid.UUID, in DeviceInput) (*Device, error) {
	name := dbutil.NZ(in.Name)
	if name == nil {
		return nil, httpx.Validation("Nhập tên thiết bị", map[string]string{"name": "required"})
	}
	if err := checkLocation(ctx, s.db, farmID, in.OrchardID, in.BlockID); err != nil {
		return nil, err
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE devices SET name=$3, orchard_id=$4, block_id=$5, updated_at=now()
			WHERE id=$1 AND farm_id=$2`, id, farmID, *name, in.OrchardID, in.BlockID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return httpx.ErrNotFound
		}
		_, err = tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
			VALUES ($1,$2,'device.update','device',$3,$4)`, farmID, userID, id, mustJSON(in))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetDevice(ctx, farmID, id)
}

// RemoveDevice gỡ thiết bị khỏi trang trại: lịch sử số đo vẫn giữ (cảm biến bị xóa mềm),
// thiết bị có thể được kích hoạt lại bằng mã trên vỏ hộp.
func (s *Service) RemoveDevice(ctx context.Context, farmID, userID, id uuid.UUID) error {
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE devices SET farm_id=NULL, name=NULL, orchard_id=NULL, block_id=NULL,
			claimed_at=NULL, updated_at=now() WHERE id=$1 AND farm_id=$2`, id, farmID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return httpx.ErrNotFound
		}
		if _, err := tx.Exec(ctx, `UPDATE iot_alerts SET closed_at=now() WHERE closed_at IS NULL AND sensor_id IN
			(SELECT id FROM sensors WHERE device_id=$1 AND deleted_at IS NULL)`, id); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE sensors SET deleted_at=now() WHERE device_id=$1 AND deleted_at IS NULL`, id); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO device_events (device_id, farm_id, kind, payload) VALUES ($1,$2,'REMOVED',$3)`,
			id, farmID, mustJSON(map[string]any{"user_id": userID})); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id)
			VALUES ($1,$2,'device.remove','device',$3)`, farmID, userID, id)
		return err
	})
}

// ---------- Cảm biến ----------

const sensorSelect = `SELECT s.id, s.device_id, COALESCE(d.name, d.serial), s.channel, s.type, s.name,
	COALESCE(s.orchard_id, d.orchard_id), o.name, CASE WHEN s.orchard_id IS NULL THEN d.block_id ELSE s.block_id END, b.name,
	s.orchard_id IS NOT NULL,
	s.cal_raw_dry, s.cal_vwc_dry, s.cal_raw_wet, s.cal_vwc_wet, s.calibration_version,
	s.threshold_low, s.threshold_high, s.stale_after_sec, s.last_raw, s.last_value, s.last_reading_at,
	d.online, d.last_seen_at, COALESCE(d.sample_sec, 0)
	FROM sensors s JOIN devices d ON d.id=s.device_id
	LEFT JOIN orchards o ON o.id=COALESCE(s.orchard_id, d.orchard_id)
	LEFT JOIN orchard_blocks b ON b.id=CASE WHEN s.orchard_id IS NULL THEN d.block_id ELSE s.block_id END`

func (s *Service) scanSensors(rows pgx.Rows) ([]Sensor, error) {
	defer rows.Close()
	now := s.now()
	out := []Sensor{}
	for rows.Next() {
		var x Sensor
		var name *string
		var rd, vd, rw, vw *decimal.Decimal
		var staleSec *int
		var devOnline bool
		var devSeen *time.Time
		var sample int
		if err := rows.Scan(&x.ID, &x.DeviceID, &x.DeviceName, &x.Channel, &x.Type, &name,
			&x.OrchardID, &x.OrchardName, &x.BlockID, &x.BlockName, &x.OwnLocation,
			&rd, &vd, &rw, &vw, &x.CalibrationVersion,
			&x.ThresholdLow, &x.ThresholdHigh, &staleSec, &x.LastRaw, &x.LastValue, &x.LastReadingAt,
			&devOnline, &devSeen, &sample); err != nil {
			return nil, err
		}
		x.Unit = sensorUnits[x.Type]
		x.Name = defaultSensorName(x.Type, x.Channel)
		if name != nil {
			x.Name = *name
		}
		if rd != nil && vd != nil && rw != nil && vw != nil {
			x.Calibration = &Calibration{RawDry: *rd, VWCDry: *vd, RawWet: *rw, VWCWet: *vw}
		}
		d := staleAfter(staleSec, sample)
		x.StaleAfterSec = int(d / time.Second)
		x.Stale = x.LastReadingAt == nil || now.Sub(*x.LastReadingAt) > d || !deviceOnline(devOnline, devSeen, sample, now)
		x.Level = Level(x.LastValue, x.ThresholdLow, x.ThresholdHigh)
		out = append(out, x)
	}
	return out, rows.Err()
}

func defaultSensorName(typ, ch string) string {
	names := map[string]string{SoilMoisture: "Độ ẩm đất", SoilTemp: "Nhiệt độ đất", AirTemp: "Nhiệt độ không khí",
		AirHumidity: "Độ ẩm không khí", Rain: "Lượng mưa"}
	return names[typ] + " (" + ch + ")"
}

func (s *Service) ListSensors(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID) ([]Sensor, error) {
	rows, err := s.db.Query(ctx, sensorSelect+` WHERE s.farm_id=$1 AND s.deleted_at IS NULL AND d.farm_id=$1
		AND ($2::uuid IS NULL OR COALESCE(s.orchard_id, d.orchard_id)=$2)
		ORDER BY o.name NULLS LAST, CASE s.type WHEN 'SOIL_MOISTURE' THEN 0 ELSE 1 END, s.name NULLS LAST, s.channel`,
		farmID, orchardID)
	if err != nil {
		return nil, err
	}
	return s.scanSensors(rows)
}

func (s *Service) GetSensor(ctx context.Context, farmID, id uuid.UUID) (*Sensor, error) {
	rows, err := s.db.Query(ctx, sensorSelect+` WHERE s.farm_id=$1 AND s.id=$2 AND s.deleted_at IS NULL AND d.farm_id=$1`,
		farmID, id)
	if err != nil {
		return nil, err
	}
	items, err := s.scanSensors(rows)
	if err != nil {
		return nil, err
	}
	if len(items) == 0 {
		return nil, httpx.ErrNotFound
	}
	return &items[0], nil
}

type SensorInput struct {
	Name          *string    `json:"name"`
	OrchardID     *uuid.UUID `json:"orchard_id"` // nil = theo vị trí của thiết bị
	BlockID       *uuid.UUID `json:"block_id"`
	ThresholdLow  *string    `json:"threshold_low"`
	ThresholdHigh *string    `json:"threshold_high"`
	StaleAfterMin *int       `json:"stale_after_min"`
}

func optDecimal(p *string, field string) (*decimal.Decimal, error) {
	v := dbutil.NZ(p)
	if v == nil {
		return nil, nil
	}
	d, err := decimal.NewFromString(*v)
	if err != nil {
		return nil, httpx.Validation("Giá trị không hợp lệ", map[string]string{field: "invalid"})
	}
	return &d, nil
}

func (s *Service) UpdateSensor(ctx context.Context, farmID, userID, id uuid.UUID, in SensorInput) (*Sensor, error) {
	low, err := optDecimal(in.ThresholdLow, "threshold_low")
	if err != nil {
		return nil, err
	}
	high, err := optDecimal(in.ThresholdHigh, "threshold_high")
	if err != nil {
		return nil, err
	}
	if low != nil && high != nil && !low.LessThan(*high) {
		return nil, httpx.Validation("Ngưỡng thấp phải nhỏ hơn ngưỡng cao", map[string]string{"threshold_low": "not_below_high"})
	}
	var staleSec *int
	if in.StaleAfterMin != nil {
		if *in.StaleAfterMin < 5 || *in.StaleAfterMin > 24*60 {
			return nil, httpx.Validation("Thời gian coi là số đo cũ từ 5 phút đến 24 giờ", map[string]string{"stale_after_min": "out_of_range"})
		}
		v := *in.StaleAfterMin * 60
		staleSec = &v
	}
	if err := checkLocation(ctx, s.db, farmID, in.OrchardID, in.BlockID); err != nil {
		return nil, err
	}
	var typ string
	if err := s.db.QueryRow(ctx, `SELECT type FROM sensors WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`, id, farmID).
		Scan(&typ); errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	} else if err != nil {
		return nil, err
	}
	if typ == SoilMoisture || typ == AirHumidity {
		for f, v := range map[string]*decimal.Decimal{"threshold_low": low, "threshold_high": high} {
			if v != nil && (v.IsNegative() || v.GreaterThan(decimal.NewFromInt(100))) {
				return nil, httpx.Validation("Ngưỡng độ ẩm phải từ 0 đến 100%", map[string]string{f: "out_of_range"})
			}
		}
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `UPDATE sensors SET name=$3, orchard_id=$4, block_id=$5, threshold_low=$6, threshold_high=$7,
			stale_after_sec=$8, updated_at=now() WHERE id=$1 AND farm_id=$2`,
			id, farmID, dbutil.NZ(in.Name), in.OrchardID, in.BlockID, low, high, staleSec); err != nil {
			return err
		}
		// Ngưỡng đổi: đóng cảnh báo đang mở, số đo kế tiếp sẽ đánh giá lại theo ngưỡng mới.
		if _, err := tx.Exec(ctx, `UPDATE iot_alerts SET closed_at=now() WHERE sensor_id=$1 AND closed_at IS NULL
			AND ((kind='LOW' AND threshold IS DISTINCT FROM $2::numeric) OR (kind='HIGH' AND threshold IS DISTINCT FROM $3::numeric))`,
			id, low, high); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
			VALUES ($1,$2,'sensor.update','sensor',$3,$4)`, farmID, userID, id, mustJSON(in))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetSensor(ctx, farmID, id)
}

type CalibrationInput struct {
	RawDry string `json:"raw_dry"`
	VWCDry string `json:"vwc_dry"`
	RawWet string `json:"raw_wet"`
	VWCWet string `json:"vwc_wet"`
}

// Calibrate lưu phiên bản hiệu chuẩn mới. Số đo cũ giữ nguyên giá trị và phiên bản đã dùng khi ghi (ADR-009 quy tắc 10).
func (s *Service) Calibrate(ctx context.Context, farmID, userID, id uuid.UUID, in CalibrationInput) (*Sensor, error) {
	var c Calibration
	fields := []struct {
		dst   *decimal.Decimal
		src   string
		field string
	}{{&c.RawDry, in.RawDry, "raw_dry"}, {&c.VWCDry, in.VWCDry, "vwc_dry"}, {&c.RawWet, in.RawWet, "raw_wet"}, {&c.VWCWet, in.VWCWet, "vwc_wet"}}
	for _, f := range fields {
		d, err := decimal.NewFromString(strings.TrimSpace(f.src))
		if err != nil {
			return nil, httpx.Validation("Giá trị hiệu chuẩn không hợp lệ", map[string]string{f.field: "invalid"})
		}
		*f.dst = d
	}
	hundred := decimal.NewFromInt(100)
	if c.VWCDry.IsNegative() || c.VWCWet.GreaterThan(hundred) || !c.VWCDry.LessThan(c.VWCWet) {
		return nil, httpx.Validation("VWC đất khô phải nhỏ hơn VWC đất ướt, trong khoảng 0–100%", map[string]string{"vwc_wet": "invalid"})
	}
	if c.RawDry.Equal(c.RawWet) {
		return nil, httpx.Validation("Giá trị thô ở đất khô và đất ướt phải khác nhau", map[string]string{"raw_wet": "equal_to_dry"})
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var typ string
		var ver int
		err := tx.QueryRow(ctx, `SELECT type, calibration_version FROM sensors WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL
			FOR UPDATE`, id, farmID).Scan(&typ, &ver)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if typ != SoilMoisture {
			return ErrNotSoilSensor
		}
		ver++
		if _, err := tx.Exec(ctx, `INSERT INTO sensor_calibrations (id, sensor_id, version, raw_dry, vwc_dry, raw_wet, vwc_wet, created_by)
			VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`, uuid.New(), id, ver, c.RawDry, c.VWCDry, c.RawWet, c.VWCWet, userID); err != nil {
			return err
		}
		// Giá trị hiện tại được tính lại theo hiệu chuẩn mới để màn giám sát không hiển thị số cũ.
		if _, err := tx.Exec(ctx, `UPDATE sensors SET cal_raw_dry=$2, cal_vwc_dry=$3, cal_raw_wet=$4, cal_vwc_wet=$5,
			calibration_version=$6, last_value=CASE WHEN last_raw IS NULL THEN NULL ELSE $7::numeric END, updated_at=now()
			WHERE id=$1`, id, c.RawDry, c.VWCDry, c.RawWet, c.VWCWet, ver, lastValueAfter(ctx, tx, id, c)); err != nil {
			return err
		}
		// Luật tưới tự động tính VWC ngay trên bộ điều khiển nên hiệu chuẩn phải được gửi xuống lại.
		if _, err := tx.Exec(ctx, `UPDATE devices SET config_version=config_version+1
			WHERE id=(SELECT device_id FROM sensors WHERE id=$1 AND zone_id IS NOT NULL)`, id); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
			VALUES ($1,$2,'sensor.calibrate','sensor',$3,$4)`, farmID, userID, id, mustJSON(in))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetSensor(ctx, farmID, id)
}

func lastValueAfter(ctx context.Context, tx pgx.Tx, id uuid.UUID, c Calibration) *decimal.Decimal {
	var raw *decimal.Decimal
	if err := tx.QueryRow(ctx, `SELECT last_raw FROM sensors WHERE id=$1`, id).Scan(&raw); err != nil || raw == nil {
		return nil
	}
	v := c.Apply(*raw)
	return &v
}

// ---------- Màn giám sát ----------

type Alert struct {
	ID          uuid.UUID       `json:"id"`
	SensorID    uuid.UUID       `json:"sensor_id"`
	SensorName  string          `json:"sensor_name"`
	OrchardID   *uuid.UUID      `json:"orchard_id"`
	OrchardName *string         `json:"orchard_name"`
	Kind        string          `json:"kind"`
	Threshold   decimal.Decimal `json:"threshold"`
	LastValue   decimal.Decimal `json:"last_value"`
	Unit        string          `json:"unit"`
	OpenedAt    time.Time       `json:"opened_at"`
}

// OrchardSummary: số đo tổng hợp của một vườn cho Tổng quan, card vườn và đầu trang WF-13.
type OrchardSummary struct {
	OrchardID    uuid.UUID        `json:"orchard_id"`
	OrchardName  string           `json:"orchard_name"`
	SoilMoisture *decimal.Decimal `json:"soil_moisture"` // trung vị các đầu dò còn mới
	MoistureAt   *time.Time       `json:"moisture_at"`
	Level        string           `json:"level"`
	// Số đầu dò độ ẩm còn mới và số đầu dò đang ở mức Level: trung vị có thể nằm trong ngưỡng
	// trong khi một đầu dò thấp, nên app ghi rõ "1/2 điểm thấp" thay vì chỉ "Thấp".
	ProbeCount  int              `json:"probe_count"`
	LevelCount  int              `json:"level_count"`
	AirTemp     *decimal.Decimal `json:"air_temp"`
	AirHumidity *decimal.Decimal `json:"air_humidity"`
	RainToday   *decimal.Decimal `json:"rain_today"`
	Stale       bool             `json:"stale"` // có cảm biến nhưng không còn số đo mới
	OpenAlerts  int              `json:"open_alerts"`
}

type Overview struct {
	ServerTime     time.Time        `json:"server_time"`
	DevicesOnline  int              `json:"devices_online"`
	DevicesOffline int              `json:"devices_offline"`
	Devices        []Device         `json:"devices"`
	Orchards       []OrchardSummary `json:"orchards"`
	Sensors        []Sensor         `json:"sensors"`
	Alerts         []Alert          `json:"alerts"`
}

func (s *Service) Overview(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID) (*Overview, error) {
	devices, err := s.ListDevices(ctx, farmID)
	if err != nil {
		return nil, err
	}
	all, err := s.ListSensors(ctx, farmID, nil)
	if err != nil {
		return nil, err
	}
	alerts, err := s.openAlerts(ctx, farmID)
	if err != nil {
		return nil, err
	}
	rain, err := s.rainToday(ctx, farmID)
	if err != nil {
		return nil, err
	}
	ov := &Overview{ServerTime: s.now().UTC(), Devices: devices, Alerts: []Alert{}, Sensors: []Sensor{}}
	for _, d := range devices {
		if d.Online {
			ov.DevicesOnline++
		} else {
			ov.DevicesOffline++
		}
	}
	ov.Orchards = summarize(all, alerts, rain)
	for _, x := range all {
		if orchardID == nil || (x.OrchardID != nil && *x.OrchardID == *orchardID) {
			ov.Sensors = append(ov.Sensors, x)
		}
	}
	for _, a := range alerts {
		if orchardID == nil || (a.OrchardID != nil && *a.OrchardID == *orchardID) {
			ov.Alerts = append(ov.Alerts, a)
		}
	}
	return ov, nil
}

func summarize(sensors []Sensor, alerts []Alert, rain map[uuid.UUID]decimal.Decimal) []OrchardSummary {
	type acc struct {
		sum               OrchardSummary
		soil, temp, hum   []decimal.Decimal
		hasSoil, freshAny bool
		worst             string
		levels            map[string]int
		hasRain           bool
		latestSoil        *time.Time
	}
	order := []uuid.UUID{}
	m := map[uuid.UUID]*acc{}
	rank := map[string]int{LevelUnknown: 0, LevelNormal: 1, LevelHigh: 2, LevelLow: 3}
	for _, x := range sensors {
		if x.OrchardID == nil {
			continue
		}
		a, ok := m[*x.OrchardID]
		if !ok {
			name := ""
			if x.OrchardName != nil {
				name = *x.OrchardName
			}
			a = &acc{sum: OrchardSummary{OrchardID: *x.OrchardID, OrchardName: name, Level: LevelUnknown}, worst: LevelUnknown}
			m[*x.OrchardID] = a
			order = append(order, *x.OrchardID)
		}
		if x.Type == Rain {
			a.hasRain = true
		}
		if x.Stale || x.LastValue == nil {
			continue
		}
		a.freshAny = true
		switch x.Type {
		case SoilMoisture:
			a.soil = append(a.soil, *x.LastValue)
			if a.latestSoil == nil || x.LastReadingAt.After(*a.latestSoil) {
				a.latestSoil = x.LastReadingAt
			}
			if rank[x.Level] > rank[a.worst] {
				a.worst = x.Level
			}
			if a.levels == nil {
				a.levels = map[string]int{}
			}
			a.levels[x.Level]++
		case AirTemp:
			a.temp = append(a.temp, *x.LastValue)
		case AirHumidity:
			a.hum = append(a.hum, *x.LastValue)
		}
	}
	for _, al := range alerts {
		if al.OrchardID != nil {
			if a, ok := m[*al.OrchardID]; ok {
				a.sum.OpenAlerts++
			}
		}
	}
	out := make([]OrchardSummary, 0, len(order))
	for _, id := range order {
		a := m[id]
		a.sum.SoilMoisture = median(a.soil)
		a.sum.MoistureAt = a.latestSoil
		a.sum.Level = a.worst
		a.sum.ProbeCount = len(a.soil)
		a.sum.LevelCount = a.levels[a.worst]
		a.sum.AirTemp = median(a.temp)
		a.sum.AirHumidity = median(a.hum)
		if a.hasRain {
			v := rain[id]
			a.sum.RainToday = &v
		}
		a.sum.Stale = !a.freshAny
		out = append(out, a.sum)
	}
	return out
}

func (s *Service) openAlerts(ctx context.Context, farmID uuid.UUID) ([]Alert, error) {
	rows, err := s.db.Query(ctx, `SELECT a.id, a.sensor_id, s.type, s.channel, s.name, COALESCE(s.orchard_id, d.orchard_id), o.name,
		a.kind, a.threshold, a.last_value, a.opened_at
		FROM iot_alerts a JOIN sensors s ON s.id=a.sensor_id JOIN devices d ON d.id=s.device_id
		LEFT JOIN orchards o ON o.id=COALESCE(s.orchard_id, d.orchard_id)
		WHERE a.farm_id=$1 AND a.closed_at IS NULL AND s.deleted_at IS NULL ORDER BY a.opened_at DESC`, farmID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := []Alert{}
	for rows.Next() {
		var a Alert
		var typ, ch string
		var name *string
		if err := rows.Scan(&a.ID, &a.SensorID, &typ, &ch, &name, &a.OrchardID, &a.OrchardName, &a.Kind, &a.Threshold,
			&a.LastValue, &a.OpenedAt); err != nil {
			return nil, err
		}
		a.SensorName = defaultSensorName(typ, ch)
		if name != nil {
			a.SensorName = *name
		}
		a.Unit = sensorUnits[typ]
		out = append(out, a)
	}
	return out, rows.Err()
}

// rainToday: tổng lượng mưa từ 0h hôm nay (giờ Việt Nam) theo vườn.
func (s *Service) rainToday(ctx context.Context, farmID uuid.UUID) (map[uuid.UUID]decimal.Decimal, error) {
	now := s.now().In(dbutil.VNLocation)
	start := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, dbutil.VNLocation)
	rows, err := s.db.Query(ctx, `SELECT COALESCE(s.orchard_id, d.orchard_id), SUM(r.value)
		FROM sensor_readings r JOIN sensors s ON s.id=r.sensor_id JOIN devices d ON d.id=s.device_id
		WHERE r.farm_id=$1 AND s.type='RAIN' AND s.deleted_at IS NULL AND r.measured_at >= $2
		AND COALESCE(s.orchard_id, d.orchard_id) IS NOT NULL GROUP BY 1`, farmID, start)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := map[uuid.UUID]decimal.Decimal{}
	for rows.Next() {
		var id uuid.UUID
		var v decimal.Decimal
		if err := rows.Scan(&id, &v); err != nil {
			return nil, err
		}
		out[id] = v
	}
	return out, rows.Err()
}

// ---------- Lịch sử ----------

type ReadingPoint struct {
	T   time.Time       `json:"t"`
	Avg decimal.Decimal `json:"avg"`
	Min decimal.Decimal `json:"min"`
	Max decimal.Decimal `json:"max"`
}

type History struct {
	Sensor    Sensor         `json:"sensor"`
	Period    string         `json:"period"`
	BucketSec int            `json:"bucket_sec"`
	UsesRaw   bool           `json:"uses_raw"` // cảm biến độ ẩm chưa hiệu chuẩn: biểu đồ giá trị thô
	Points    []ReadingPoint `json:"points"`
}

var periods = map[string]struct {
	span   time.Duration
	bucket int
}{
	"1d":  {24 * time.Hour, 600},
	"7d":  {7 * 24 * time.Hour, 3600},
	"30d": {30 * 24 * time.Hour, 6 * 3600},
}

func (s *Service) Readings(ctx context.Context, farmID, sensorID uuid.UUID, period string) (*History, error) {
	if period == "" {
		period = "1d"
	}
	p, ok := periods[period]
	if !ok {
		return nil, httpx.Validation("Khoảng thời gian không hợp lệ", map[string]string{"period": "invalid"})
	}
	sensor, err := s.GetSensor(ctx, farmID, sensorID)
	if err != nil {
		return nil, err
	}
	h := &History{Sensor: *sensor, Period: period, BucketSec: p.bucket, Points: []ReadingPoint{}}
	col := "r.value"
	if sensor.Type == SoilMoisture && sensor.Calibration == nil {
		col = "r.raw"
		h.UsesRaw = true
	}
	rows, err := s.db.Query(ctx, `SELECT to_timestamp(floor(extract(epoch FROM r.measured_at) / $3) * $3) AS t,
		round(avg(`+col+`), 2), min(`+col+`), max(`+col+`)
		FROM sensor_readings r WHERE r.sensor_id=$1 AND r.farm_id=$2 AND r.measured_at >= $4 AND `+col+` IS NOT NULL
		GROUP BY 1 ORDER BY 1`, sensorID, farmID, p.bucket, s.now().Add(-p.span))
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var pt ReadingPoint
		if err := rows.Scan(&pt.T, &pt.Avg, &pt.Min, &pt.Max); err != nil {
			return nil, err
		}
		pt.T = pt.T.UTC()
		h.Points = append(h.Points, pt)
	}
	return h, rows.Err()
}
