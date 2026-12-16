package iot

import (
	"context"
	"encoding/json"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// ---------- Máy bơm ----------

type Pump struct {
	ID           uuid.UUID        `json:"id"`
	Name         string           `json:"name"`
	DeviceID     uuid.UUID        `json:"device_id"`
	DeviceName   string           `json:"device_name"`
	Channel      string           `json:"channel"`
	MaxOpenZones int              `json:"max_open_zones"`
	MaxRunSec    int              `json:"max_run_sec"`
	FlowLPM      *decimal.Decimal `json:"flow_lpm"`
	On           *bool            `json:"on"` // trạng thái bộ điều khiển báo; nil = chưa biết
}

type PumpInput struct {
	Name         string    `json:"name"`
	DeviceID     uuid.UUID `json:"device_id"`
	Channel      string    `json:"channel"`
	MaxOpenZones int       `json:"max_open_zones"`
	MaxRunMin    int       `json:"max_run_min"`
	FlowLPM      *string   `json:"flow_lpm"`
}

// deviceActuators đọc danh sách đầu ra thiết bị đã báo và trạng thái bật/tắt hiện tại.
func deviceActuators(ctx context.Context, q dbutil.Queryer, farmID, deviceID uuid.UUID) (map[string]string, error) {
	var raw []byte
	err := q.QueryRow(ctx, `SELECT announced_outputs FROM devices WHERE id=$1 AND farm_id=$2`, deviceID, farmID).Scan(&raw)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.Validation("Thiết bị không thuộc trang trại", map[string]string{"device_id": "not_found"})
	}
	if err != nil {
		return nil, err
	}
	var list []announcedSensor
	_ = json.Unmarshal(raw, &list)
	out := map[string]string{}
	for _, a := range list {
		out[a.Channel] = a.Type
	}
	return out, nil
}

func (s *Service) validatePump(ctx context.Context, farmID uuid.UUID, in *PumpInput) error {
	in.Name = strings.TrimSpace(in.Name)
	if in.Name == "" {
		return httpx.Validation("Nhập tên máy bơm", map[string]string{"name": "required"})
	}
	acts, err := deviceActuators(ctx, s.db, farmID, in.DeviceID)
	if err != nil {
		return err
	}
	if acts[in.Channel] != ActuatorPump {
		return httpx.Validation("Bộ điều khiển chưa báo đầu ra bơm này", map[string]string{"channel": "not_pump_output"})
	}
	if in.MaxOpenZones == 0 {
		in.MaxOpenZones = 1
	}
	if in.MaxOpenZones < 1 || in.MaxOpenZones > 16 {
		return httpx.Validation("Số vùng mở cùng lúc từ 1 đến 16", map[string]string{"max_open_zones": "out_of_range"})
	}
	if in.MaxRunMin == 0 {
		in.MaxRunMin = 60
	}
	if in.MaxRunMin < 1 || in.MaxRunMin > 240 {
		return httpx.Validation("Thời gian chạy tối đa của bơm từ 1 đến 240 phút", map[string]string{"max_run_min": "out_of_range"})
	}
	return nil
}

func (s *Service) CreatePump(ctx context.Context, farmID, userID uuid.UUID, in PumpInput) (*Pump, error) {
	if err := s.validatePump(ctx, farmID, &in); err != nil {
		return nil, err
	}
	flow, err := optDecimal(in.FlowLPM, "flow_lpm")
	if err != nil {
		return nil, err
	}
	id := uuid.New()
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `INSERT INTO pumps (id, farm_id, name, device_id, channel, max_open_zones, max_run_sec, flow_lpm)
			VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`, id, farmID, in.Name, in.DeviceID, in.Channel, in.MaxOpenZones,
			in.MaxRunMin*60, flow); err != nil {
			if strings.Contains(err.Error(), "pumps_device_channel_idx") {
				return httpx.Conflict("OUTPUT_IN_USE", "Đầu ra này đã được gán cho máy bơm khác")
			}
			return err
		}
		if err := bumpConfig(ctx, tx, in.DeviceID); err != nil {
			return err
		}
		return auditTx(ctx, tx, farmID, userID, "pump.create", "pump", id, in)
	})
	if err != nil {
		return nil, err
	}
	return s.getPump(ctx, farmID, id)
}

func (s *Service) UpdatePump(ctx context.Context, farmID, userID, id uuid.UUID, in PumpInput) (*Pump, error) {
	if err := s.validatePump(ctx, farmID, &in); err != nil {
		return nil, err
	}
	flow, err := optDecimal(in.FlowLPM, "flow_lpm")
	if err != nil {
		return nil, err
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		// Vùng tưới phải cùng bộ điều khiển với bơm (trình tự van → bơm chạy tại chỗ, ADR-009 quy tắc 7).
		var conflict bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM irrigation_zones WHERE pump_id=$1 AND deleted_at IS NULL
			AND device_id <> $2)`, id, in.DeviceID).Scan(&conflict); err != nil {
			return err
		}
		if conflict {
			return httpx.Validation("Bơm đang cấp nước cho vùng tưới trên bộ điều khiển khác", map[string]string{"device_id": "zones_on_other_device"})
		}
		if _, err := tx.Exec(ctx, `UPDATE devices SET config_version=config_version+1
			WHERE id IN (SELECT device_id FROM pumps WHERE id=$1) OR id=$2`, id, in.DeviceID); err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `UPDATE pumps SET name=$3, device_id=$4, channel=$5, max_open_zones=$6, max_run_sec=$7,
			flow_lpm=$8, updated_at=now() WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
			id, farmID, in.Name, in.DeviceID, in.Channel, in.MaxOpenZones, in.MaxRunMin*60, flow)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return httpx.ErrNotFound
		}
		return auditTx(ctx, tx, farmID, userID, "pump.update", "pump", id, in)
	})
	if err != nil {
		return nil, err
	}
	return s.getPump(ctx, farmID, id)
}

func (s *Service) DeletePump(ctx context.Context, farmID, userID, id uuid.UUID) error {
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var used bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM irrigation_zones WHERE pump_id=$1 AND deleted_at IS NULL)`, id).
			Scan(&used); err != nil {
			return err
		}
		if used {
			return httpx.Conflict("PUMP_IN_USE", "Hãy xóa hoặc chuyển các vùng tưới đang dùng bơm này trước")
		}
		if _, err := tx.Exec(ctx, `UPDATE devices SET config_version=config_version+1
			WHERE id IN (SELECT device_id FROM pumps WHERE id=$1 AND farm_id=$2)`, id, farmID); err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `UPDATE pumps SET deleted_at=now() WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`, id, farmID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return httpx.ErrNotFound
		}
		return auditTx(ctx, tx, farmID, userID, "pump.delete", "pump", id, nil)
	})
}

func (s *Service) ListPumps(ctx context.Context, farmID uuid.UUID) ([]Pump, error) {
	return s.queryPumps(ctx, `WHERE p.farm_id=$1 AND p.deleted_at IS NULL ORDER BY p.name`, farmID)
}

func (s *Service) getPump(ctx context.Context, farmID, id uuid.UUID) (*Pump, error) {
	items, err := s.queryPumps(ctx, `WHERE p.farm_id=$1 AND p.id=$2 AND p.deleted_at IS NULL`, farmID, id)
	if err != nil {
		return nil, err
	}
	if len(items) == 0 {
		return nil, httpx.ErrNotFound
	}
	return &items[0], nil
}

func (s *Service) queryPumps(ctx context.Context, where string, args ...any) ([]Pump, error) {
	rows, err := s.db.Query(ctx, `SELECT p.id, p.name, p.device_id, COALESCE(d.name, d.serial), p.channel, p.max_open_zones,
		p.max_run_sec, p.flow_lpm, d.outputs FROM pumps p JOIN devices d ON d.id=p.device_id `+where, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := []Pump{}
	for rows.Next() {
		var p Pump
		var outputs []byte
		if err := rows.Scan(&p.ID, &p.Name, &p.DeviceID, &p.DeviceName, &p.Channel, &p.MaxOpenZones, &p.MaxRunSec,
			&p.FlowLPM, &outputs); err != nil {
			return nil, err
		}
		p.On = outputState(outputs, p.Channel)
		out = append(out, p)
	}
	return out, rows.Err()
}

func outputState(raw []byte, ch string) *bool {
	if len(raw) == 0 {
		return nil
	}
	var m map[string]bool
	if json.Unmarshal(raw, &m) != nil {
		return nil
	}
	v, ok := m[ch]
	if !ok {
		return nil
	}
	return &v
}

// bumpConfig tăng phiên bản cấu hình của bộ điều khiển; vòng đối soát gửi cấu hình mới qua topic config.
func bumpConfig(ctx context.Context, tx pgx.Tx, deviceIDs ...uuid.UUID) error {
	_, err := tx.Exec(ctx, `UPDATE devices SET config_version=config_version+1 WHERE id = ANY($1)`, deviceIDs)
	return err
}

func auditTx(ctx context.Context, tx pgx.Tx, farmID, userID uuid.UUID, action, entity string, id uuid.UUID, payload any) error {
	var b []byte
	if payload != nil {
		b = mustJSON(payload)
	}
	_, err := tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
		VALUES ($1,$2,$3,$4,$5,$6)`, farmID, userID, action, entity, id, b)
	return err
}

// ---------- Vùng tưới ----------

type Run struct {
	ID         uuid.UUID        `json:"id"`
	ZoneID     uuid.UUID        `json:"zone_id"`
	ZoneName   string           `json:"zone_name"`
	Source     string           `json:"source"`
	StartedBy  *string          `json:"started_by"`
	StartedAt  time.Time        `json:"started_at"`
	PlannedSec *int             `json:"planned_sec"`
	EndedAt    *time.Time       `json:"ended_at"`
	ActualSec  *int             `json:"actual_sec"`
	Liters     *decimal.Decimal `json:"liters"`
	EndReason  *string          `json:"end_reason"`
}

type Command struct {
	ID          uuid.UUID  `json:"id"`
	ZoneID      *uuid.UUID `json:"zone_id"`
	Action      string     `json:"action"`
	DurationSec *int       `json:"duration_sec"`
	Status      string     `json:"status"`
	Reason      *string    `json:"reason"`
	CreatedAt   time.Time  `json:"created_at"`
	ResolvedAt  *time.Time `json:"resolved_at"`
}

type Zone struct {
	ID             uuid.UUID        `json:"id"`
	Name           string           `json:"name"`
	OrchardID      uuid.UUID        `json:"orchard_id"`
	OrchardName    string           `json:"orchard_name"`
	BlockIDs       []uuid.UUID      `json:"block_ids"`
	BlockNames     []string         `json:"block_names"`
	PumpID         uuid.UUID        `json:"pump_id"`
	PumpName       string           `json:"pump_name"`
	DeviceID       uuid.UUID        `json:"device_id"`
	DeviceName     string           `json:"device_name"`
	ValveChannel   string           `json:"valve_channel"`
	MaxRunSec      int              `json:"max_run_sec"`
	DailyMaxSec    int              `json:"daily_max_sec"`
	DailyMaxStarts int              `json:"daily_max_starts"`
	MaxLiters      *decimal.Decimal `json:"max_liters"`
	SensorIDs      []uuid.UUID      `json:"sensor_ids"`

	// Trạng thái do bộ điều khiển xác nhận (WF-14: chỉ hiện "đang tưới" khi thiết bị đã báo).
	DeviceOnline  bool             `json:"device_online"`
	PanelMode     *string          `json:"panel_mode"`
	EStop         *bool            `json:"estop"`
	StateAt       *time.Time       `json:"state_at"`
	ValveOpen     *bool            `json:"valve_open"`
	PumpOn        *bool            `json:"pump_on"`
	Running       *Run             `json:"running"`
	Pending       *Command         `json:"pending_command"`
	UsedTodaySec  int              `json:"used_today_sec"`
	StartsToday   int              `json:"starts_today"`
	SoilMoisture  *decimal.Decimal `json:"soil_moisture"`
	MoistureAt    *time.Time       `json:"moisture_at"`
	MoistureLevel string           `json:"moisture_level"`
	ThresholdLow  *decimal.Decimal `json:"threshold_low"`
	ThresholdHigh *decimal.Decimal `json:"threshold_high"`
	CanStart      bool             `json:"can_start"`
	BlockedReason *string          `json:"blocked_reason"` // vì sao chưa bật được (để app giải thích)
	Rule          *RuleSummary     `json:"rule"`           // luật tưới tự động; nil = chưa có
}

type ZoneInput struct {
	Name           string      `json:"name"`
	OrchardID      uuid.UUID   `json:"orchard_id"`
	BlockIDs       []uuid.UUID `json:"block_ids"`
	PumpID         uuid.UUID   `json:"pump_id"`
	ValveChannel   string      `json:"valve_channel"`
	MaxRunMin      int         `json:"max_run_min"`
	DailyMaxMin    int         `json:"daily_max_min"`
	DailyMaxStarts int         `json:"daily_max_starts"`
	MaxLiters      *string     `json:"max_liters"`
	SensorIDs      []uuid.UUID `json:"sensor_ids"`
}

func (s *Service) validateZone(ctx context.Context, farmID uuid.UUID, in *ZoneInput) (deviceID uuid.UUID, maxLiters *decimal.Decimal, err error) {
	in.Name = strings.TrimSpace(in.Name)
	if in.Name == "" {
		return deviceID, nil, httpx.Validation("Nhập tên vùng tưới", map[string]string{"name": "required"})
	}
	if err := dbutil.EnsureInFarm(ctx, s.db, "orchards", farmID, in.OrchardID, "orchard_id"); err != nil {
		return deviceID, nil, err
	}
	for _, b := range in.BlockIDs {
		bid := b
		if err := checkLocation(ctx, s.db, farmID, &in.OrchardID, &bid); err != nil {
			return deviceID, nil, err
		}
	}
	var pumpMax int
	err = s.db.QueryRow(ctx, `SELECT device_id, max_run_sec FROM pumps WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
		in.PumpID, farmID).Scan(&deviceID, &pumpMax)
	if errors.Is(err, pgx.ErrNoRows) {
		return deviceID, nil, httpx.Validation("Chọn máy bơm", map[string]string{"pump_id": "not_found"})
	}
	if err != nil {
		return deviceID, nil, err
	}
	acts, err := deviceActuators(ctx, s.db, farmID, deviceID)
	if err != nil {
		return deviceID, nil, err
	}
	if acts[in.ValveChannel] != ActuatorValve {
		return deviceID, nil, httpx.Validation("Bộ điều khiển của bơm chưa báo đầu ra van này", map[string]string{"valve_channel": "not_valve_output"})
	}
	if in.MaxRunMin == 0 {
		in.MaxRunMin = 15
	}
	if in.DailyMaxMin == 0 {
		in.DailyMaxMin = 3 * in.MaxRunMin
	}
	if in.DailyMaxStarts == 0 {
		in.DailyMaxStarts = 3
	}
	switch {
	case in.MaxRunMin < 1 || in.MaxRunMin*60 > pumpMax:
		return deviceID, nil, httpx.Validation("Tối đa mỗi lần phải từ 1 phút đến giới hạn của máy bơm", map[string]string{"max_run_min": "out_of_range"})
	case in.DailyMaxMin < in.MaxRunMin || in.DailyMaxMin > 1440:
		return deviceID, nil, httpx.Validation("Tối đa mỗi ngày phải lớn hơn hoặc bằng tối đa mỗi lần", map[string]string{"daily_max_min": "out_of_range"})
	case in.DailyMaxStarts < 1 || in.DailyMaxStarts > 48:
		return deviceID, nil, httpx.Validation("Số lần bật mỗi ngày từ 1 đến 48", map[string]string{"daily_max_starts": "out_of_range"})
	}
	maxLiters, err = optDecimal(in.MaxLiters, "max_liters")
	if err != nil {
		return deviceID, nil, err
	}
	if maxLiters != nil && !maxLiters.IsPositive() {
		return deviceID, nil, httpx.Validation("Lượng nước tối đa phải lớn hơn 0", map[string]string{"max_liters": "invalid"})
	}
	for _, sid := range in.SensorIDs {
		var typ string
		err := s.db.QueryRow(ctx, `SELECT type FROM sensors WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`, sid, farmID).Scan(&typ)
		if err != nil || typ != SoilMoisture {
			return deviceID, nil, httpx.Validation("Chỉ gán cảm biến độ ẩm đất của trang trại", map[string]string{"sensor_ids": "invalid"})
		}
	}
	return deviceID, maxLiters, nil
}

func (s *Service) saveZoneLinks(ctx context.Context, tx pgx.Tx, zoneID uuid.UUID, in ZoneInput) error {
	if _, err := tx.Exec(ctx, `DELETE FROM irrigation_zone_blocks WHERE zone_id=$1`, zoneID); err != nil {
		return err
	}
	for _, b := range in.BlockIDs {
		if _, err := tx.Exec(ctx, `INSERT INTO irrigation_zone_blocks (zone_id, block_id) VALUES ($1,$2) ON CONFLICT DO NOTHING`,
			zoneID, b); err != nil {
			return err
		}
	}
	if _, err := tx.Exec(ctx, `UPDATE sensors SET zone_id=NULL WHERE zone_id=$1 AND NOT (id = ANY($2))`, zoneID, in.SensorIDs); err != nil {
		return err
	}
	_, err := tx.Exec(ctx, `UPDATE sensors SET zone_id=$1 WHERE id = ANY($2)`, zoneID, in.SensorIDs)
	return err
}

func (s *Service) CreateZone(ctx context.Context, farmID, userID uuid.UUID, in ZoneInput) (*Zone, error) {
	deviceID, maxLiters, err := s.validateZone(ctx, farmID, &in)
	if err != nil {
		return nil, err
	}
	id := uuid.New()
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `INSERT INTO irrigation_zones (id, farm_id, name, orchard_id, pump_id, device_id, valve_channel,
			max_run_sec, daily_max_sec, daily_max_starts, max_liters) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)`,
			id, farmID, in.Name, in.OrchardID, in.PumpID, deviceID, in.ValveChannel, in.MaxRunMin*60, in.DailyMaxMin*60,
			in.DailyMaxStarts, maxLiters); err != nil {
			if strings.Contains(err.Error(), "irrigation_zones_valve_idx") {
				return httpx.Conflict("OUTPUT_IN_USE", "Van này đã được gán cho vùng tưới khác")
			}
			return err
		}
		if err := s.saveZoneLinks(ctx, tx, id, in); err != nil {
			return err
		}
		if err := bumpConfig(ctx, tx, deviceID); err != nil {
			return err
		}
		return auditTx(ctx, tx, farmID, userID, "zone.create", "irrigation_zone", id, in)
	})
	if err != nil {
		return nil, err
	}
	return s.GetZone(ctx, farmID, id)
}

func (s *Service) UpdateZone(ctx context.Context, farmID, userID, id uuid.UUID, in ZoneInput) (*Zone, error) {
	deviceID, maxLiters, err := s.validateZone(ctx, farmID, &in)
	if err != nil {
		return nil, err
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var running bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM irrigation_runs WHERE zone_id=$1 AND ended_at IS NULL)`, id).
			Scan(&running); err != nil {
			return err
		}
		var oldValve string
		var oldDevice uuid.UUID
		err := tx.QueryRow(ctx, `SELECT valve_channel, device_id FROM irrigation_zones WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
			id, farmID).Scan(&oldValve, &oldDevice)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if running && (oldValve != in.ValveChannel || oldDevice != deviceID) {
			return httpx.Conflict("ZONE_RUNNING", "Vùng đang tưới, hãy dừng tưới trước khi đổi van hoặc bơm")
		}
		if _, err := tx.Exec(ctx, `UPDATE irrigation_zones SET name=$3, orchard_id=$4, pump_id=$5, device_id=$6, valve_channel=$7,
			max_run_sec=$8, daily_max_sec=$9, daily_max_starts=$10, max_liters=$11, updated_at=now() WHERE id=$1 AND farm_id=$2`,
			id, farmID, in.Name, in.OrchardID, in.PumpID, deviceID, in.ValveChannel, in.MaxRunMin*60, in.DailyMaxMin*60,
			in.DailyMaxStarts, maxLiters); err != nil {
			if strings.Contains(err.Error(), "irrigation_zones_valve_idx") {
				return httpx.Conflict("OUTPUT_IN_USE", "Van này đã được gán cho vùng tưới khác")
			}
			return err
		}
		if err := s.saveZoneLinks(ctx, tx, id, in); err != nil {
			return err
		}
		if err := bumpConfig(ctx, tx, oldDevice, deviceID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE irrigation_rules SET config_version=(SELECT config_version FROM devices WHERE id=$2)
			WHERE zone_id=$1 AND deleted_at IS NULL`, id, deviceID); err != nil {
			return err
		}
		return auditTx(ctx, tx, farmID, userID, "zone.update", "irrigation_zone", id, in)
	})
	if err != nil {
		return nil, err
	}
	return s.GetZone(ctx, farmID, id)
}

func (s *Service) DeleteZone(ctx context.Context, farmID, userID, id uuid.UUID) error {
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var running bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM irrigation_runs WHERE zone_id=$1 AND ended_at IS NULL)`, id).
			Scan(&running); err != nil {
			return err
		}
		if running {
			return httpx.Conflict("ZONE_RUNNING", "Vùng đang tưới, hãy dừng tưới trước khi xóa")
		}
		var deviceID uuid.UUID
		err := tx.QueryRow(ctx, `UPDATE irrigation_zones SET deleted_at=now() WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL
			RETURNING device_id`, id, farmID).Scan(&deviceID)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE irrigation_rules SET deleted_at=now() WHERE zone_id=$1 AND deleted_at IS NULL`, id); err != nil {
			return err
		}
		if err := bumpConfig(ctx, tx, deviceID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE sensors SET zone_id=NULL WHERE zone_id=$1`, id); err != nil {
			return err
		}
		return auditTx(ctx, tx, farmID, userID, "zone.delete", "irrigation_zone", id, nil)
	})
}

func (s *Service) ListZones(ctx context.Context, farmID uuid.UUID) ([]Zone, error) {
	return s.loadZones(ctx, farmID, nil)
}

func (s *Service) GetZone(ctx context.Context, farmID, id uuid.UUID) (*Zone, error) {
	items, err := s.loadZones(ctx, farmID, &id)
	if err != nil {
		return nil, err
	}
	if len(items) == 0 {
		return nil, httpx.ErrNotFound
	}
	return &items[0], nil
}

func vnDayStart(now time.Time) time.Time {
	t := now.In(dbutil.VNLocation)
	return time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, dbutil.VNLocation)
}

func (s *Service) loadZones(ctx context.Context, farmID uuid.UUID, id *uuid.UUID) ([]Zone, error) {
	if _, err := s.db.Exec(ctx, `UPDATE irrigation_commands SET status='EXPIRED', resolved_at=now(), reason='NO_ACK'
		WHERE farm_id=$1 AND status='PENDING' AND created_at < now() - make_interval(secs => ttl_sec + 5)`, farmID); err != nil {
		return nil, err
	}
	now := s.now()
	rows, err := s.db.Query(ctx, `SELECT z.id, z.name, z.orchard_id, o.name, z.pump_id, p.name, z.device_id, COALESCE(d.name, d.serial),
		z.valve_channel, p.channel, z.max_run_sec, z.daily_max_sec, z.daily_max_starts, z.max_liters,
		d.online, d.last_seen_at, COALESCE(d.sample_sec, 0), d.panel_mode, d.estop, d.state_at, d.outputs,
		COALESCE((SELECT array_agg(b.block_id ORDER BY ob.name) FROM irrigation_zone_blocks b JOIN orchard_blocks ob ON ob.id=b.block_id
			WHERE b.zone_id=z.id), '{}'),
		COALESCE((SELECT array_agg(ob.name ORDER BY ob.name) FROM irrigation_zone_blocks b JOIN orchard_blocks ob ON ob.id=b.block_id
			WHERE b.zone_id=z.id), '{}'),
		COALESCE((SELECT array_agg(id) FROM sensors WHERE zone_id=z.id AND deleted_at IS NULL), '{}'),
		COALESCE((SELECT sum(COALESCE(r.actual_sec, extract(epoch FROM now() - r.started_at)::int)) FROM irrigation_runs r
			WHERE r.zone_id=z.id AND r.started_at >= $3), 0),
		(SELECT count(*) FROM irrigation_runs r WHERE r.zone_id=z.id AND r.started_at >= $3)
		FROM irrigation_zones z JOIN orchards o ON o.id=z.orchard_id JOIN pumps p ON p.id=z.pump_id JOIN devices d ON d.id=z.device_id
		WHERE z.farm_id=$1 AND z.deleted_at IS NULL AND ($2::uuid IS NULL OR z.id=$2)
		ORDER BY o.name, z.name`, farmID, id, vnDayStart(now))
	if err != nil {
		return nil, err
	}
	zones := []Zone{}
	for rows.Next() {
		var z Zone
		var pumpCh string
		var lastSeen *time.Time
		var sample int
		var outputs []byte
		if err := rows.Scan(&z.ID, &z.Name, &z.OrchardID, &z.OrchardName, &z.PumpID, &z.PumpName, &z.DeviceID, &z.DeviceName,
			&z.ValveChannel, &pumpCh, &z.MaxRunSec, &z.DailyMaxSec, &z.DailyMaxStarts, &z.MaxLiters,
			&z.DeviceOnline, &lastSeen, &sample, &z.PanelMode, &z.EStop, &z.StateAt, &outputs,
			&z.BlockIDs, &z.BlockNames, &z.SensorIDs, &z.UsedTodaySec, &z.StartsToday); err != nil {
			rows.Close()
			return nil, err
		}
		z.DeviceOnline = deviceOnline(z.DeviceOnline, lastSeen, sample, now)
		z.ValveOpen = outputState(outputs, z.ValveChannel)
		z.PumpOn = outputState(outputs, pumpCh)
		zones = append(zones, z)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	sensors, err := s.ListSensors(ctx, farmID, nil)
	if err != nil {
		return nil, err
	}
	for i := range zones {
		z := &zones[i]
		run, err := s.openRun(ctx, z.ID)
		if err != nil {
			return nil, err
		}
		z.Running = run
		if err := s.pendingCommand(ctx, z); err != nil {
			return nil, err
		}
		var vals []decimal.Decimal
		z.MoistureLevel = LevelUnknown
		rank := map[string]int{LevelUnknown: 0, LevelNormal: 1, LevelHigh: 2, LevelLow: 3}
		for _, sid := range z.SensorIDs {
			for _, x := range sensors {
				if x.ID != sid {
					continue
				}
				if z.ThresholdLow == nil && z.ThresholdHigh == nil {
					z.ThresholdLow, z.ThresholdHigh = x.ThresholdLow, x.ThresholdHigh
				}
				if x.Stale || x.LastValue == nil {
					continue
				}
				vals = append(vals, *x.LastValue)
				if z.MoistureAt == nil || x.LastReadingAt.After(*z.MoistureAt) {
					z.MoistureAt = x.LastReadingAt
				}
				if rank[x.Level] > rank[z.MoistureLevel] {
					z.MoistureLevel = x.Level
				}
			}
		}
		z.SoilMoisture = median(vals)
		if reason := startBlocked(z, 0); reason != nil {
			msg := reason.Message
			z.BlockedReason = &msg
		} else {
			z.CanStart = true
		}
	}
	if err := s.ruleSummaries(ctx, farmID, zones); err != nil {
		return nil, err
	}
	return zones, nil
}

func (s *Service) openRun(ctx context.Context, zoneID uuid.UUID) (*Run, error) {
	runs, err := s.queryRuns(ctx, `WHERE r.zone_id=$1 AND r.ended_at IS NULL`, zoneID)
	if err != nil || len(runs) == 0 {
		return nil, err
	}
	return &runs[0], nil
}

func (s *Service) pendingCommand(ctx context.Context, z *Zone) error {
	var c Command
	err := s.db.QueryRow(ctx, `SELECT id, zone_id, action, duration_sec, status, reason, created_at, resolved_at
		FROM irrigation_commands WHERE zone_id=$1 AND status='PENDING' ORDER BY created_at DESC LIMIT 1`, z.ID).
		Scan(&c.ID, &c.ZoneID, &c.Action, &c.DurationSec, &c.Status, &c.Reason, &c.CreatedAt, &c.ResolvedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}
	z.Pending = &c
	return nil
}

func (s *Service) queryRuns(ctx context.Context, where string, args ...any) ([]Run, error) {
	rows, err := s.db.Query(ctx, `SELECT r.id, r.zone_id, z.name, r.source, u.full_name, r.started_at, r.planned_sec, r.ended_at,
		r.actual_sec, r.liters, r.end_reason
		FROM irrigation_runs r JOIN irrigation_zones z ON z.id=r.zone_id LEFT JOIN users u ON u.id=r.started_by `+where, args...)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Run, error) {
		var x Run
		err := r.Scan(&x.ID, &x.ZoneID, &x.ZoneName, &x.Source, &x.StartedBy, &x.StartedAt, &x.PlannedSec, &x.EndedAt,
			&x.ActualSec, &x.Liters, &x.EndReason)
		return x, err
	})
}

// ListRuns: lịch sử tưới (mới nhất trước), lọc theo vùng nếu có.
func (s *Service) ListRuns(ctx context.Context, farmID uuid.UUID, zoneID *uuid.UUID, limit int) ([]Run, error) {
	if limit <= 0 || limit > 200 {
		limit = 50
	}
	return s.queryRuns(ctx, `WHERE r.farm_id=$1 AND ($2::uuid IS NULL OR r.zone_id=$2) ORDER BY r.started_at DESC LIMIT $3`,
		farmID, zoneID, limit)
}
