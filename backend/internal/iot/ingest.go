package iot

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"regexp"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
)

// StatusMessage: topic af/v1/{serial}/status, retained. Last Will của thiết bị là {"online":false}.
type StatusMessage struct {
	Online    bool              `json:"online"`
	Firmware  string            `json:"fw"`
	SampleSec int               `json:"sample_sec"`
	Sensors   []announcedSensor `json:"sensors"`
	// Phần điều khiển tưới (bộ điều khiển có relay): công tắc tủ điện, dừng khẩn cấp,
	// danh sách đầu ra và trạng thái bật/tắt hiện tại. Gửi lại mỗi khi thay đổi.
	Mode      *string           `json:"mode"`
	EStop     *bool             `json:"estop"`
	Actuators []announcedSensor `json:"actuators"`
	Outputs   map[string]bool   `json:"outputs"`
	// Phiên bản cấu hình luật tưới (topic config) thiết bị đang áp dụng.
	ConfigVersion *int `json:"config_version"`
}

// TelemetryMessage: topic af/v1/{serial}/telemetry, QoS 1.
// ts là giây Unix theo đồng hồ thiết bị (0 hoặc bỏ trống khi thiết bị chưa có giờ).
type TelemetryMessage struct {
	MsgID    string `json:"msg_id"`
	TS       int64  `json:"ts"`
	Readings []struct {
		Channel string           `json:"ch"`
		Raw     *decimal.Decimal `json:"raw"`
		Value   *decimal.Decimal `json:"value"`
	} `json:"readings"`
}

var channelRe = regexp.MustCompile(`^[a-z0-9_]{1,32}$`)

// Ingestor ghi dữ liệu thiết bị gửi lên. Mỗi thông điệp chạy trong một transaction.
type Ingestor struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewIngestor(db *pgxpool.Pool) *Ingestor { return &Ingestor{db: db, now: time.Now} }

type deviceRow struct {
	id     uuid.UUID
	farmID *uuid.UUID
	online bool
}

func loadDevice(ctx context.Context, tx pgx.Tx, serial string) (*deviceRow, error) {
	var d deviceRow
	err := tx.QueryRow(ctx, `SELECT id, farm_id, online FROM devices WHERE serial=$1 FOR UPDATE`, serial).
		Scan(&d.id, &d.farmID, &d.online)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &d, err
}

func deviceEvent(ctx context.Context, tx pgx.Tx, d *deviceRow, kind string, payload any) error {
	var b []byte
	if payload != nil {
		b, _ = json.Marshal(payload)
	}
	_, err := tx.Exec(ctx, `INSERT INTO device_events (device_id, farm_id, kind, payload) VALUES ($1,$2,$3,$4)`,
		d.id, d.farmID, kind, b)
	return err
}

// HandleStatus cập nhật trạng thái trực tuyến, firmware, chu kỳ đo và danh sách kênh đo.
func (in *Ingestor) HandleStatus(ctx context.Context, serial string, payload []byte) error {
	var msg StatusMessage
	if err := json.Unmarshal(payload, &msg); err != nil {
		return fmt.Errorf("status %s: %w", serial, err)
	}
	now := in.now()
	return database.WithTx(ctx, in.db, func(tx pgx.Tx) error {
		d, err := loadDevice(ctx, tx, serial)
		if err != nil || d == nil {
			return err
		}
		var fw *string
		if msg.Firmware != "" {
			fw = &msg.Firmware
		}
		var sample *int
		if msg.SampleSec > 0 && msg.SampleSec <= 86400 {
			sample = &msg.SampleSec
		}
		var announced []byte
		if msg.Sensors != nil {
			announced, _ = json.Marshal(msg.Sensors)
		}
		var actuators, outputs []byte
		if msg.Actuators != nil {
			actuators, _ = json.Marshal(validActuators(msg.Actuators))
		}
		if msg.Outputs != nil {
			outputs, _ = json.Marshal(msg.Outputs)
		}
		mode := msg.Mode
		if mode != nil && *mode != "AUTO" && *mode != "MANUAL" && *mode != "OFF" {
			mode = nil
		}
		hasState := mode != nil || msg.EStop != nil || outputs != nil
		if _, err := tx.Exec(ctx, `UPDATE devices SET online=$2, firmware=COALESCE($3, firmware),
			sample_sec=COALESCE($4, sample_sec), announced=COALESCE($6, announced),
			announced_outputs=COALESCE($7, announced_outputs), panel_mode=COALESCE($8, panel_mode),
			estop=COALESCE($9, estop), outputs=COALESCE($10, outputs),
			state_at=CASE WHEN $11 THEN $5 ELSE state_at END,
			last_seen_at=CASE WHEN $2 THEN $5 ELSE last_seen_at END, updated_at=now() WHERE id=$1`,
			d.id, msg.Online, fw, sample, now, announced, actuators, mode, msg.EStop, outputs, hasState); err != nil {
			return err
		}
		if d.farmID == nil {
			return nil
		}
		if msg.ConfigVersion != nil {
			// Thiết bị báo phiên bản cũ hơn bản cần có (mất cấu hình retained, vừa nạp lại firmware...):
			// đánh dấu chưa gửi để vòng đối soát gửi lại.
			if _, err := tx.Exec(ctx, `UPDATE devices SET config_applied_version=$2, config_applied_at=$3,
				config_sent_version=CASE WHEN $2 < config_version THEN LEAST(config_sent_version, $2) ELSE config_sent_version END
				WHERE id=$1`, d.id, *msg.ConfigVersion, now); err != nil {
				return err
			}
		}
		// Van đã đóng mà nhật ký tưới vẫn mở (lỡ sự kiện RUN_END khi mất mạng): đóng theo trạng thái thật.
		if msg.Outputs != nil {
			if err := closeRunsByOutputs(ctx, tx, d.id, msg.Outputs, now); err != nil {
				return err
			}
		}
		if err := notify(ctx, tx, *d.farmID, "state"); err != nil {
			return err
		}
		if d.online != msg.Online {
			kind := "OFFLINE"
			if msg.Online {
				kind = "ONLINE"
			}
			if err := deviceEvent(ctx, tx, d, kind, nil); err != nil {
				return err
			}
		}
		return upsertSensors(ctx, tx, *d.farmID, d.id, msg.Sensors)
	})
}

type announcedSensor = struct {
	Channel string `json:"ch"`
	Type    string `json:"type"`
}

// upsertSensors tạo cảm biến cho các kênh thiết bị báo; kênh đổi loại thì cập nhật loại.
func upsertSensors(ctx context.Context, tx pgx.Tx, farmID, deviceID uuid.UUID, list []announcedSensor) error {
	for _, s := range list {
		if !channelRe.MatchString(s.Channel) || !validType(s.Type) {
			continue
		}
		if _, err := tx.Exec(ctx, `INSERT INTO sensors (id, farm_id, device_id, channel, type)
			VALUES ($1,$2,$3,$4,$5)
			ON CONFLICT (device_id, channel) WHERE deleted_at IS NULL
			DO UPDATE SET type=EXCLUDED.type, updated_at=now() WHERE sensors.type <> EXCLUDED.type`,
			uuid.New(), farmID, deviceID, s.Channel, s.Type); err != nil {
			return err
		}
	}
	return nil
}

type sensorRow struct {
	id        uuid.UUID
	typ       string
	cal       *Calibration
	calVer    int
	low, high *decimal.Decimal
	lastAt    *time.Time
}

// HandleTelemetry lưu số đo. Trả số dòng mới được ghi (thông điệp gửi lại không ghi thêm).
func (in *Ingestor) HandleTelemetry(ctx context.Context, serial string, payload []byte) (int, error) {
	var msg TelemetryMessage
	if err := json.Unmarshal(payload, &msg); err != nil {
		return 0, fmt.Errorf("telemetry %s: %w", serial, err)
	}
	if msg.MsgID == "" {
		h := sha256.Sum256(payload)
		msg.MsgID = hex.EncodeToString(h[:16])
	}
	if len(msg.MsgID) > 64 {
		msg.MsgID = msg.MsgID[:64]
	}
	now := in.now()
	var deviceTS *time.Time
	if msg.TS > 0 {
		t := time.Unix(msg.TS, 0).UTC()
		deviceTS = &t
	}
	at := measuredAt(deviceTS, now)
	inserted := 0
	err := database.WithTx(ctx, in.db, func(tx pgx.Tx) error {
		d, err := loadDevice(ctx, tx, serial)
		if err != nil || d == nil || d.farmID == nil {
			return err
		}
		// Có dữ liệu nghĩa là thiết bị đang trực tuyến (kể cả khi thông điệp status bị lỡ).
		if _, err := tx.Exec(ctx, `UPDATE devices SET online=true, last_seen_at=$2, updated_at=now() WHERE id=$1`,
			d.id, now); err != nil {
			return err
		}
		if !d.online {
			if err := deviceEvent(ctx, tx, d, "ONLINE", nil); err != nil {
				return err
			}
		}
		if err := notify(ctx, tx, *d.farmID, "reading"); err != nil {
			return err
		}
		for _, r := range msg.Readings {
			raw := r.Raw
			if raw == nil {
				raw = r.Value
			}
			if raw == nil || !channelRe.MatchString(r.Channel) {
				continue
			}
			s, err := loadSensor(ctx, tx, d.id, r.Channel)
			if err != nil {
				return err
			}
			if s == nil {
				continue
			}
			var value *decimal.Decimal
			switch {
			case s.typ != SoilMoisture:
				v := *raw
				value = &v
			case s.cal != nil:
				v := s.cal.Apply(*raw)
				value = &v
			}
			tag, err := tx.Exec(ctx, `INSERT INTO sensor_readings
				(sensor_id, farm_id, msg_id, measured_at, device_ts, received_at, raw, value, calibration_version)
				VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) ON CONFLICT (sensor_id, msg_id) DO NOTHING`,
				s.id, *d.farmID, msg.MsgID, at, deviceTS, now, *raw, value, s.calVer)
			if err != nil {
				return err
			}
			if tag.RowsAffected() == 0 {
				continue
			}
			inserted++
			if s.lastAt != nil && at.Before(*s.lastAt) {
				continue // số đo đến muộn (gửi bù sau mất mạng): chỉ lưu lịch sử
			}
			if _, err := tx.Exec(ctx, `UPDATE sensors SET last_raw=$2, last_value=$3, last_reading_at=$4 WHERE id=$1`,
				s.id, *raw, value, at); err != nil {
				return err
			}
			if value != nil {
				if err := evaluateAlerts(ctx, tx, *d.farmID, s, *value, at); err != nil {
					return err
				}
			}
		}
		return nil
	})
	return inserted, err
}

func loadSensor(ctx context.Context, tx pgx.Tx, deviceID uuid.UUID, channel string) (*sensorRow, error) {
	var s sensorRow
	var rd, vd, rw, vw *decimal.Decimal
	err := tx.QueryRow(ctx, `SELECT id, type, cal_raw_dry, cal_vwc_dry, cal_raw_wet, cal_vwc_wet, calibration_version,
		threshold_low, threshold_high, last_reading_at
		FROM sensors WHERE device_id=$1 AND channel=$2 AND deleted_at IS NULL`, deviceID, channel).
		Scan(&s.id, &s.typ, &rd, &vd, &rw, &vw, &s.calVer, &s.low, &s.high, &s.lastAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	if rd != nil && vd != nil && rw != nil && vw != nil {
		s.cal = &Calibration{RawDry: *rd, VWCDry: *vd, RawWet: *rw, VWCWet: *vw}
	}
	return &s, nil
}

// evaluateAlerts mở/đóng cảnh báo LOW/HIGH theo ngưỡng của cảm biến (có độ trễ khi đóng).
func evaluateAlerts(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, s *sensorRow, v decimal.Decimal, at time.Time) error {
	check := func(kind string, threshold *decimal.Decimal, breached, recovered bool) error {
		if threshold == nil {
			return nil
		}
		if breached {
			_, err := tx.Exec(ctx, `INSERT INTO iot_alerts (id, farm_id, sensor_id, kind, threshold, open_value, last_value, opened_at)
				VALUES ($1,$2,$3,$4,$5,$6,$6,$7)
				ON CONFLICT (sensor_id, kind) WHERE closed_at IS NULL DO UPDATE SET last_value=EXCLUDED.last_value`,
				uuid.New(), farmID, s.id, kind, *threshold, v, at)
			return err
		}
		if recovered {
			_, err := tx.Exec(ctx, `UPDATE iot_alerts SET closed_at=$3, last_value=$4
				WHERE sensor_id=$1 AND kind=$2 AND closed_at IS NULL`, s.id, kind, at, v)
			return err
		}
		_, err := tx.Exec(ctx, `UPDATE iot_alerts SET last_value=$3 WHERE sensor_id=$1 AND kind=$2 AND closed_at IS NULL`,
			s.id, kind, v)
		return err
	}
	if s.low != nil {
		if err := check("LOW", s.low, v.LessThan(*s.low), v.GreaterThanOrEqual(s.low.Add(alertHysteresis))); err != nil {
			return err
		}
	}
	if s.high != nil {
		if err := check("HIGH", s.high, v.GreaterThan(*s.high), v.LessThanOrEqual(s.high.Sub(alertHysteresis))); err != nil {
			return err
		}
	}
	return nil
}

// Loại đầu ra của bộ điều khiển.
const (
	ActuatorPump  = "PUMP"
	ActuatorValve = "VALVE"
)

func validActuators(list []announcedSensor) []announcedSensor {
	out := []announcedSensor{}
	for _, a := range list {
		if channelRe.MatchString(a.Channel) && (a.Type == ActuatorPump || a.Type == ActuatorValve) {
			out = append(out, a)
		}
	}
	return out
}

// notify báo cho các kết nối WebSocket của trang trại rằng dữ liệu IoT vừa đổi (qua LISTEN/NOTIFY,
// nên mọi instance API đều nhận, kể cả instance không giữ kết nối MQTT). Gửi khi transaction commit.
func notify(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, kind string) error {
	b, _ := json.Marshal(map[string]string{"farm_id": farmID.String(), "kind": kind})
	_, err := tx.Exec(ctx, `SELECT pg_notify('iot_events', $1)`, string(b))
	return err
}
