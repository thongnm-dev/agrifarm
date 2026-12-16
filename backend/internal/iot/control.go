package iot

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Publisher gửi thông điệp MQTT tới thiết bị (cầu nối MQTT; test dùng bản giả).
type Publisher interface {
	Publish(topic string, payload []byte, retained bool) error
}

// commandTTL: lệnh chỉ có hiệu lực trong ngần này giây kể từ lúc thiết bị nhận (ADR-009 quy tắc 5).
const commandTTL = 30

var (
	ErrIoTUnavailable = httpx.NewError(http.StatusServiceUnavailable, "IOT_UNAVAILABLE",
		"Chưa kết nối được máy chủ thiết bị, không gửi được lệnh. Vui lòng thử lại sau")
	ErrDeviceOffline = httpx.Conflict("DEVICE_OFFLINE", "Bộ điều khiển đang mất kết nối")
	ErrStateUnknown  = httpx.Conflict("STATE_UNKNOWN", "Bộ điều khiển chưa báo trạng thái tủ điện")
	ErrPanelNotAuto  = httpx.Conflict("PANEL_NOT_AUTO", "Công tắc tủ điện không ở vị trí Tự động")
	ErrEStop         = httpx.Conflict("ESTOP_ACTIVE", "Nút dừng khẩn cấp ở tủ điện đang được nhấn")
	ErrZoneRunning   = httpx.Conflict("ZONE_RUNNING", "Vùng đang tưới")
	ErrCommandWait   = httpx.Conflict("COMMAND_PENDING", "Đang chờ bộ điều khiển xác nhận lệnh trước")
	ErrDailyStarts   = httpx.Conflict("DAILY_LIMIT", "Đã đủ số lần bật tưới trong ngày của vùng này")
	ErrDailyTime     = httpx.Conflict("DAILY_LIMIT", "Đã hết thời gian tưới trong ngày của vùng này")
)

// startBlocked kiểm tra các điều kiện trước khi bật tưới thủ công (ngoài khóa liên động bơm).
// durationSec = 0: chỉ kiểm tra còn bật được ít nhất 1 phút không (để app hiển thị lý do).
func startBlocked(z *Zone, durationSec int) *httpx.Error {
	switch {
	case !z.DeviceOnline:
		return ErrDeviceOffline
	case z.PanelMode == nil || z.EStop == nil:
		return ErrStateUnknown
	case *z.EStop:
		return ErrEStop
	case *z.PanelMode != "AUTO":
		return ErrPanelNotAuto
	case z.Running != nil || (z.ValveOpen != nil && *z.ValveOpen):
		return ErrZoneRunning
	case z.Pending != nil:
		return ErrCommandWait
	case z.StartsToday >= z.DailyMaxStarts:
		return ErrDailyStarts
	}
	need := durationSec
	if need == 0 {
		need = 60
	}
	if z.UsedTodaySec+need > z.DailyMaxSec {
		remaining := max(z.DailyMaxSec-z.UsedTodaySec, 0)
		e := *ErrDailyTime
		e.Details = map[string]int{"remaining_sec": remaining}
		if remaining >= 60 {
			e.Message = fmt.Sprintf("Vùng này chỉ còn %d phút tưới trong ngày", remaining/60)
		}
		return &e
	}
	return nil
}

type StartInput struct {
	DurationMin int `json:"duration_min"` // 0 = tối đa mỗi lần của vùng
}

func (s *Service) SetPublisher(p Publisher) { s.pub = p }

// StartZone gửi lệnh bật tưới thủ công sau khi kiểm tra quyền, trạng thái tủ điện, giới hạn ngày và khóa liên động.
// Bộ điều khiển kiểm tra lại toàn bộ tại chỗ (ADR-009); app chỉ hiện "đang tưới" khi thiết bị xác nhận.
func (s *Service) StartZone(ctx context.Context, farmID, userID, zoneID uuid.UUID, in StartInput) (*Command, error) {
	if s.pub == nil {
		return nil, ErrIoTUnavailable
	}
	z, err := s.GetZone(ctx, farmID, zoneID)
	if err != nil {
		return nil, err
	}
	dur := in.DurationMin * 60
	if dur == 0 {
		dur = z.MaxRunSec
	}
	if dur < 60 || dur > z.MaxRunSec {
		return nil, httpx.Validation(fmt.Sprintf("Thời lượng từ 1 đến %d phút", z.MaxRunSec/60),
			map[string]string{"duration_min": "out_of_range"})
	}
	if e := startBlocked(z, dur); e != nil {
		return nil, e
	}
	var serial, pumpCh string
	var maxOpen int
	cmdID := uuid.New()
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		// Khóa theo bơm: hai người bấm cùng lúc không vượt được giới hạn số vùng mở.
		if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtext($1::text))`, z.PumpID); err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `SELECT d.serial, p.channel, p.max_open_zones FROM pumps p JOIN devices d ON d.id=p.device_id
			WHERE p.id=$1`, z.PumpID).Scan(&serial, &pumpCh, &maxOpen); err != nil {
			return err
		}
		var busy, open int
		if err := tx.QueryRow(ctx, `SELECT
			(SELECT count(*) FROM irrigation_commands c WHERE c.zone_id=$2 AND c.status='PENDING'
				AND c.created_at > now() - make_interval(secs => c.ttl_sec + 5))
			+ (SELECT count(*) FROM irrigation_runs r WHERE r.zone_id=$2 AND r.ended_at IS NULL),
			(SELECT count(*) FROM irrigation_runs r JOIN irrigation_zones z ON z.id=r.zone_id
				WHERE z.pump_id=$1 AND r.ended_at IS NULL)
			+ (SELECT count(*) FROM irrigation_commands c JOIN irrigation_zones z ON z.id=c.zone_id
				WHERE z.pump_id=$1 AND c.action='START' AND c.status='PENDING'
				AND c.created_at > now() - make_interval(secs => c.ttl_sec + 5))`, z.PumpID, z.ID).Scan(&busy, &open); err != nil {
			return err
		}
		if busy > 0 {
			return ErrZoneRunning
		}
		if open >= maxOpen {
			e := httpx.Conflict("INTERLOCK", fmt.Sprintf("%s đang cấp nước cho %d vùng (tối đa %d vùng cùng lúc)", z.PumpName, open, maxOpen))
			return e
		}
		if _, err := tx.Exec(ctx, `INSERT INTO irrigation_commands (id, farm_id, zone_id, device_id, action, duration_sec, ttl_sec,
			source, requested_by) VALUES ($1,$2,$3,$4,'START',$5,$6,'MANUAL',$7)`,
			cmdID, farmID, z.ID, z.DeviceID, dur, commandTTL, userID); err != nil {
			return err
		}
		if err := notify(ctx, tx, farmID, "command"); err != nil {
			return err
		}
		return auditTx(ctx, tx, farmID, userID, "irrigation.start", "irrigation_zone", z.ID, map[string]any{"command_id": cmdID, "duration_sec": dur})
	})
	if err != nil {
		return nil, err
	}
	msg := map[string]any{"cmd_id": cmdID, "action": "START", "valve": z.ValveChannel, "pump": pumpCh,
		"duration_sec": dur, "ttl_sec": commandTTL}
	if z.MaxLiters != nil {
		msg["max_liters"] = z.MaxLiters
	}
	return s.send(ctx, farmID, cmdID, serial, msg)
}

// StopZone gửi lệnh "Dừng tưới" cho một vùng. Không phải dừng khẩn cấp (ADR-009 quy tắc 9):
// lệnh phụ thuộc mạng và broker; dừng khẩn cấp là công tắc vật lý ở tủ điện.
func (s *Service) StopZone(ctx context.Context, farmID, userID, zoneID uuid.UUID) (*Command, error) {
	if s.pub == nil {
		return nil, ErrIoTUnavailable
	}
	var serial, valve string
	var deviceID uuid.UUID
	err := s.db.QueryRow(ctx, `SELECT d.serial, z.valve_channel, z.device_id FROM irrigation_zones z JOIN devices d ON d.id=z.device_id
		WHERE z.id=$1 AND z.farm_id=$2 AND z.deleted_at IS NULL`, zoneID, farmID).Scan(&serial, &valve, &deviceID)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	cmdID := uuid.New()
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `INSERT INTO irrigation_commands (id, farm_id, zone_id, device_id, action, ttl_sec, source, requested_by)
			VALUES ($1,$2,$3,$4,'STOP',$5,'MANUAL',$6)`, cmdID, farmID, zoneID, deviceID, commandTTL, userID); err != nil {
			return err
		}
		return auditTx(ctx, tx, farmID, userID, "irrigation.stop", "irrigation_zone", zoneID, map[string]any{"command_id": cmdID})
	})
	if err != nil {
		return nil, err
	}
	return s.send(ctx, farmID, cmdID, serial, map[string]any{"cmd_id": cmdID, "action": "STOP", "valve": valve, "ttl_sec": commandTTL})
}

// StopAll gửi "Dừng tưới" tất cả cho mọi bộ điều khiển có vùng tưới của trang trại.
func (s *Service) StopAll(ctx context.Context, farmID, userID uuid.UUID) ([]Command, error) {
	if s.pub == nil {
		return nil, ErrIoTUnavailable
	}
	rows, err := s.db.Query(ctx, `SELECT DISTINCT d.id, d.serial FROM irrigation_zones z JOIN devices d ON d.id=z.device_id
		WHERE z.farm_id=$1 AND z.deleted_at IS NULL AND d.farm_id=$1`, farmID)
	if err != nil {
		return nil, err
	}
	type dev struct {
		id     uuid.UUID
		serial string
	}
	devs, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (dev, error) {
		var d dev
		return d, r.Scan(&d.id, &d.serial)
	})
	if err != nil {
		return nil, err
	}
	out := []Command{}
	var firstErr error
	for _, d := range devs {
		cmdID := uuid.New()
		if _, err := s.db.Exec(ctx, `INSERT INTO irrigation_commands (id, farm_id, device_id, action, ttl_sec, source, requested_by)
			VALUES ($1,$2,$3,'STOP_ALL',$4,'MANUAL',$5)`, cmdID, farmID, d.id, commandTTL, userID); err != nil {
			return nil, err
		}
		c, err := s.send(ctx, farmID, cmdID, d.serial, map[string]any{"cmd_id": cmdID, "action": "STOP_ALL", "ttl_sec": commandTTL})
		if err != nil && firstErr == nil {
			firstErr = err
		}
		if c != nil {
			out = append(out, *c)
		}
	}
	_, _ = s.db.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type) VALUES ($1,$2,'irrigation.stop_all','farm')`,
		farmID, userID)
	return out, firstErr
}

// send phát lệnh qua MQTT. Lỗi phát thì lệnh bị đánh dấu REJECTED ngay, không bao giờ để chờ gửi lại.
func (s *Service) send(ctx context.Context, farmID, cmdID uuid.UUID, serial string, msg map[string]any) (*Command, error) {
	b, _ := json.Marshal(msg)
	if err := s.pub.Publish(TopicPrefix+serial+"/cmd", b, false); err != nil {
		_, _ = s.db.Exec(ctx, `UPDATE irrigation_commands SET status='REJECTED', reason='PUBLISH_FAILED', resolved_at=now() WHERE id=$1`, cmdID)
		return nil, ErrIoTUnavailable
	}
	return s.GetCommand(ctx, farmID, cmdID)
}

func (s *Service) GetCommand(ctx context.Context, farmID, id uuid.UUID) (*Command, error) {
	if _, err := s.db.Exec(ctx, `UPDATE irrigation_commands SET status='EXPIRED', resolved_at=now(), reason='NO_ACK'
		WHERE id=$1 AND status='PENDING' AND created_at < now() - make_interval(secs => ttl_sec + 5)`, id); err != nil {
		return nil, err
	}
	var c Command
	err := s.db.QueryRow(ctx, `SELECT id, zone_id, action, duration_sec, status, reason, created_at, resolved_at
		FROM irrigation_commands WHERE id=$1 AND farm_id=$2`, id, farmID).
		Scan(&c.ID, &c.ZoneID, &c.Action, &c.DurationSec, &c.Status, &c.Reason, &c.CreatedAt, &c.ResolvedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	return &c, err
}

// ---------- Thông điệp từ thiết bị: ack và sự kiện tưới ----------

// AckMessage: topic af/v1/{serial}/ack.
type AckMessage struct {
	CmdID  uuid.UUID `json:"cmd_id"`
	Result string    `json:"result"` // ACCEPTED | REJECTED
	Reason string    `json:"reason"`
}

// EventMessage: topic af/v1/{serial}/event. RUN_START/RUN_END do bộ điều khiển báo khi van mở/đóng thực tế.
type EventMessage struct {
	Type        string           `json:"type"`
	Valve       string           `json:"valve"`
	CmdID       *uuid.UUID       `json:"cmd_id"`
	DurationSec *int             `json:"duration_sec"`
	Liters      *decimal.Decimal `json:"liters"`
	Reason      string           `json:"reason"`
	// Luật tự động: RUN_START do luật bật (auto=true, rule_id); RULE_FAULT khi bộ điều khiển phát hiện bất thường.
	Auto   bool       `json:"auto"`
	RuleID *uuid.UUID `json:"rule_id"`
	Detail string     `json:"detail"`
}

func (in *Ingestor) HandleAck(ctx context.Context, serial string, payload []byte) error {
	var msg AckMessage
	if err := json.Unmarshal(payload, &msg); err != nil {
		return fmt.Errorf("ack %s: %w", serial, err)
	}
	status := "REJECTED"
	if msg.Result == "ACCEPTED" {
		status = "ACCEPTED"
	}
	now := in.now()
	return database.WithTx(ctx, in.db, func(tx pgx.Tx) error {
		d, err := loadDevice(ctx, tx, serial)
		if err != nil || d == nil || d.farmID == nil {
			return err
		}
		var action string
		var zoneID *uuid.UUID
		var dur *int
		var by *uuid.UUID
		var source string
		// Lệnh đã bị đánh dấu hết hạn phía server mà thiết bị vẫn nhận: thiết bị là nguồn sự thật.
		err = tx.QueryRow(ctx, `UPDATE irrigation_commands SET status=$3, reason=NULLIF($4,''), resolved_at=$5
			WHERE id=$1 AND device_id=$2 AND status IN ('PENDING','EXPIRED')
			RETURNING action, zone_id, duration_sec, requested_by, source`,
			msg.CmdID, d.id, status, msg.Reason, now).Scan(&action, &zoneID, &dur, &by, &source)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil
		}
		if err != nil {
			return err
		}
		if status == "ACCEPTED" && action == "START" && zoneID != nil {
			if _, err := tx.Exec(ctx, `INSERT INTO irrigation_runs (id, farm_id, zone_id, command_id, source, started_by, started_at, planned_sec)
				VALUES ($1,$2,$3,$4,$5,$6,$7,$8) ON CONFLICT (zone_id) WHERE ended_at IS NULL DO NOTHING`,
				uuid.New(), *d.farmID, *zoneID, msg.CmdID, source, by, now, dur); err != nil {
				return err
			}
		}
		return notify(ctx, tx, *d.farmID, "command")
	})
}

func (in *Ingestor) HandleEvent(ctx context.Context, serial string, payload []byte) error {
	var msg EventMessage
	if err := json.Unmarshal(payload, &msg); err != nil {
		return fmt.Errorf("event %s: %w", serial, err)
	}
	if msg.Type != "RUN_START" && msg.Type != "RUN_END" && msg.Type != "RULE_FAULT" {
		return nil
	}
	now := in.now()
	return database.WithTx(ctx, in.db, func(tx pgx.Tx) error {
		d, err := loadDevice(ctx, tx, serial)
		if err != nil || d == nil || d.farmID == nil {
			return err
		}
		var zoneID uuid.UUID
		err = tx.QueryRow(ctx, `SELECT id FROM irrigation_zones WHERE device_id=$1 AND valve_channel=$2 AND deleted_at IS NULL`,
			d.id, msg.Valve).Scan(&zoneID)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil
		}
		if err != nil {
			return err
		}
		switch msg.Type {
		case "RUN_START":
			// Tưới bật tại tủ (công tắc Tay) hoặc ack bị lỡ: vẫn ghi vào nhật ký tưới.
			source := "LOCAL"
			var by *uuid.UUID
			var planned *int
			var ruleID *uuid.UUID
			if msg.CmdID != nil {
				_ = tx.QueryRow(ctx, `SELECT source, requested_by, duration_sec FROM irrigation_commands WHERE id=$1 AND device_id=$2`,
					*msg.CmdID, d.id).Scan(&source, &by, &planned)
			} else if msg.Auto {
				source = "AUTO"
				planned = msg.DurationSec
				if r, err := ruleForZone(ctx, tx, *d.farmID, zoneID); err != nil {
					return err
				} else if r != nil {
					ruleID = &r.ID
				}
			}
			if _, err := tx.Exec(ctx, `INSERT INTO irrigation_runs (id, farm_id, zone_id, command_id, source, started_by, started_at,
				planned_sec, rule_id) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) ON CONFLICT (zone_id) WHERE ended_at IS NULL DO NOTHING`,
				uuid.New(), *d.farmID, zoneID, msg.CmdID, source, by, now, planned, ruleID); err != nil {
				return err
			}
		case "RULE_FAULT":
			// ADR-009 quy tắc 3: tưới mà độ ẩm không tăng → dừng và báo lỗi cảm biến; bật lại phải chủ động.
			r, err := ruleForZone(ctx, tx, *d.farmID, zoneID)
			if err != nil || r == nil {
				return err
			}
			detail := msg.Detail
			if detail == "" {
				detail = ruleFaultText(msg.Reason, r.NoRiseSec)
			}
			return pauseRuleTx(ctx, tx, r, PauseSensorFault, nil, detail)
		case "RUN_END":
			reason := msg.Reason
			if reason == "" {
				reason = "DONE"
			}
			if _, err := tx.Exec(ctx, `UPDATE irrigation_runs SET ended_at=$2,
				actual_sec=COALESCE($3, GREATEST(0, extract(epoch FROM $2 - started_at))::int), liters=$4, end_reason=$5
				WHERE zone_id=$1 AND ended_at IS NULL`, zoneID, now, msg.DurationSec, msg.Liters, reason); err != nil {
				return err
			}
		}
		return notify(ctx, tx, *d.farmID, "run")
	})
}

// closeRunsByOutputs đóng nhật ký tưới của van mà bộ điều khiển báo đã đóng.
func closeRunsByOutputs(ctx context.Context, tx pgx.Tx, deviceID uuid.UUID, outputs map[string]bool, now time.Time) error {
	for ch, on := range outputs {
		if on {
			continue
		}
		if _, err := tx.Exec(ctx, `UPDATE irrigation_runs r SET ended_at=$3,
			actual_sec=GREATEST(0, extract(epoch FROM $3 - r.started_at))::int, end_reason='STATE_SYNC'
			FROM irrigation_zones z WHERE z.id=r.zone_id AND z.device_id=$1 AND z.valve_channel=$2 AND r.ended_at IS NULL`,
			deviceID, ch, now); err != nil {
			return err
		}
	}
	return nil
}
