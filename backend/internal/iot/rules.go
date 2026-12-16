package iot

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"slices"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Luật tưới tự động (ADR-009). Luật CHẠY trên bộ điều khiển tại vườn để vẫn an toàn khi mất mạng;
// cloud lưu luật, tạm dừng theo giai đoạn sinh trưởng và gửi cấu hình có số phiên bản qua topic config.

// Trạng thái luật hiển thị cho app.
const (
	RuleNone     = "NONE"      // vùng chưa có luật
	RuleOff      = "OFF"       // người dùng tắt
	RulePaused   = "PAUSED"    // hệ thống tạm dừng (giai đoạn, cảm biến bất thường); bật lại phải chủ động
	RuleNoSensor = "NO_SENSOR" // chưa có cảm biến độ ẩm đã hiệu chuẩn trên cùng bộ điều khiển
	RulePending  = "PENDING"   // bộ điều khiển chưa xác nhận phiên bản cấu hình chứa luật này
	RuleActive   = "ACTIVE"    // đang áp dụng
)

const (
	PauseStage       = "STAGE"
	PauseSensorFault = "SENSOR_FAULT"
)

// Giai đoạn nhà vườn thường chủ động xiết nước: mặc định không cho tưới tự động (ADR-009 quy tắc 1).
var waterStressStages = map[string]bool{"FLOWERING_PREPARATION": true, "FLOWER_INDUCTION": true}

var (
	ErrNoUsableSensor = httpx.Validation("Vùng cần ít nhất một cảm biến độ ẩm đất đã hiệu chuẩn, nối vào cùng bộ điều khiển với van",
		map[string]string{"sensor_ids": "no_calibrated_sensor"})
	ErrRuleNotFound = httpx.NewError(http.StatusNotFound, "RULE_NOT_FOUND", "Vùng này chưa có luật tưới tự động")
)

type RuleWindow struct {
	From string `json:"from"` // "HH:MM" giờ Việt Nam
	To   string `json:"to"`   // To < From nghĩa là qua đêm
}

type StageOption struct {
	Code string `json:"code"`
	Name string `json:"name"`
}

type Rule struct {
	ID              uuid.UUID       `json:"id"`
	ZoneID          uuid.UUID       `json:"zone_id"`
	Enabled         bool            `json:"enabled"`
	StartBelow      decimal.Decimal `json:"start_below"`
	StopAbove       decimal.Decimal `json:"stop_above"`
	RunSec          int             `json:"run_sec"`
	MinGapSec       int             `json:"min_gap_sec"`
	NoRiseSec       int             `json:"no_rise_sec"`
	Windows         []RuleWindow    `json:"windows"`
	AllowedStages   []string        `json:"allowed_stages"`
	PausedReason    *string         `json:"paused_reason"`
	PausedStage     *string         `json:"paused_stage"`
	PausedStageName *string         `json:"paused_stage_name"`
	PausedDetail    *string         `json:"paused_detail"`
	PausedAt        *time.Time      `json:"paused_at"`
	ConfigVersion   int             `json:"config_version"`
	UpdatedAt       time.Time       `json:"updated_at"`

	deviceID uuid.UUID
}

// RuleSummary đi kèm mỗi vùng tưới trong danh sách.
type RuleSummary struct {
	ID              uuid.UUID       `json:"id"`
	State           string          `json:"state"`
	Enabled         bool            `json:"enabled"`
	StartBelow      decimal.Decimal `json:"start_below"`
	StopAbove       decimal.Decimal `json:"stop_above"`
	PausedReason    *string         `json:"paused_reason"`
	PausedStageName *string         `json:"paused_stage_name"`
	PausedDetail    *string         `json:"paused_detail"`
}

// RuleView là phản hồi GET /iot/zones/:id/rule: luật, trạng thái và các lựa chọn giai đoạn.
type RuleView struct {
	Rule          *Rule         `json:"rule"`
	State         string        `json:"state"`
	Stages        []StageOption `json:"stages"`
	DefaultStages []string      `json:"default_stages"`
	CurrentStages []StageOption `json:"current_stages"`
	UsableSensors int           `json:"usable_sensors"`
	MaxRunSec     int           `json:"max_run_sec"`
}

type RuleInput struct {
	Enabled       bool         `json:"enabled"`
	StartBelow    string       `json:"start_below"`
	StopAbove     string       `json:"stop_above"`
	RunMin        int          `json:"run_min"`
	MinGapMin     *int         `json:"min_gap_min"`
	NoRiseMin     int          `json:"no_rise_min"`
	Windows       []RuleWindow `json:"windows"`
	AllowedStages []string     `json:"allowed_stages"` // nil = mặc định (mọi giai đoạn trừ giai đoạn xiết nước)
}

type querier interface {
	Query(context.Context, string, ...any) (pgx.Rows, error)
	QueryRow(context.Context, string, ...any) pgx.Row
}

// ---------- Đọc ----------

const ruleSelect = `SELECT r.id, r.zone_id, r.enabled, r.start_below, r.stop_above, r.run_sec, r.min_gap_sec, r.no_rise_sec,
	r.windows, r.allowed_stages, r.paused_reason, r.paused_stage,
	(SELECT t.name FROM growth_stage_templates t WHERE t.farm_id=r.farm_id AND t.code=r.paused_stage AND t.deleted_at IS NULL),
	r.paused_detail, r.paused_at, r.config_version, r.updated_at, z.device_id
	FROM irrigation_rules r JOIN irrigation_zones z ON z.id=r.zone_id `

func scanRule(row pgx.Row) (*Rule, error) {
	var r Rule
	var windows []byte
	err := row.Scan(&r.ID, &r.ZoneID, &r.Enabled, &r.StartBelow, &r.StopAbove, &r.RunSec, &r.MinGapSec, &r.NoRiseSec,
		&windows, &r.AllowedStages, &r.PausedReason, &r.PausedStage, &r.PausedStageName, &r.PausedDetail, &r.PausedAt,
		&r.ConfigVersion, &r.UpdatedAt, &r.deviceID)
	if err != nil {
		return nil, err
	}
	r.Windows = []RuleWindow{}
	_ = json.Unmarshal(windows, &r.Windows)
	if r.AllowedStages == nil {
		r.AllowedStages = []string{}
	}
	return &r, nil
}

func ruleForZone(ctx context.Context, q dbutil.Queryer, farmID, zoneID uuid.UUID) (*Rule, error) {
	r, err := scanRule(q.QueryRow(ctx, ruleSelect+`WHERE r.farm_id=$1 AND r.zone_id=$2 AND r.deleted_at IS NULL`, farmID, zoneID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return r, err
}

func (s *Service) GetRule(ctx context.Context, farmID, zoneID uuid.UUID) (*RuleView, error) {
	var deviceID uuid.UUID
	var maxRun int
	err := s.db.QueryRow(ctx, `SELECT device_id, max_run_sec FROM irrigation_zones WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
		zoneID, farmID).Scan(&deviceID, &maxRun)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	v := &RuleView{MaxRunSec: maxRun}
	if v.Rule, err = ruleForZone(ctx, s.db, farmID, zoneID); err != nil {
		return nil, err
	}
	if v.Stages, err = stageOptions(ctx, s.db, farmID); err != nil {
		return nil, err
	}
	v.DefaultStages = defaultStages(v.Stages)
	if v.CurrentStages, err = zoneStages(ctx, s.db, zoneID, vnDayStart(s.now())); err != nil {
		return nil, err
	}
	sensors, _, err := usableSensors(ctx, s.db, zoneID, deviceID)
	if err != nil {
		return nil, err
	}
	v.UsableSensors = len(sensors)
	var applied *int
	if err := s.db.QueryRow(ctx, `SELECT config_applied_version FROM devices WHERE id=$1`, deviceID).Scan(&applied); err != nil {
		return nil, err
	}
	v.State = ruleState(v.Rule, v.UsableSensors, applied)
	return v, nil
}

func ruleState(r *Rule, usable int, applied *int) string {
	switch {
	case r == nil:
		return RuleNone
	case !r.Enabled:
		return RuleOff
	case r.PausedReason != nil:
		return RulePaused
	case usable == 0:
		return RuleNoSensor
	case applied == nil || *applied < r.ConfigVersion:
		return RulePending
	default:
		return RuleActive
	}
}

// ruleSummaries gắn tóm tắt luật vào danh sách vùng.
func (s *Service) ruleSummaries(ctx context.Context, farmID uuid.UUID, zones []Zone) error {
	if len(zones) == 0 {
		return nil
	}
	rows, err := s.db.Query(ctx, ruleSelect+`WHERE r.farm_id=$1 AND r.deleted_at IS NULL`, farmID)
	if err != nil {
		return err
	}
	rules := map[uuid.UUID]*Rule{}
	for rows.Next() {
		r, err := scanRule(rows)
		if err != nil {
			rows.Close()
			return err
		}
		rules[r.ZoneID] = r
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	for i := range zones {
		z := &zones[i]
		r := rules[z.ID]
		if r == nil {
			continue
		}
		sensors, _, err := usableSensors(ctx, s.db, z.ID, z.DeviceID)
		if err != nil {
			return err
		}
		var applied *int
		if err := s.db.QueryRow(ctx, `SELECT config_applied_version FROM devices WHERE id=$1`, z.DeviceID).Scan(&applied); err != nil {
			return err
		}
		z.Rule = &RuleSummary{ID: r.ID, State: ruleState(r, len(sensors), applied), Enabled: r.Enabled,
			StartBelow: r.StartBelow, StopAbove: r.StopAbove, PausedReason: r.PausedReason,
			PausedStageName: r.PausedStageName, PausedDetail: r.PausedDetail}
	}
	return nil
}

// ---------- Giai đoạn sinh trưởng ----------

func stageOptions(ctx context.Context, q querier, farmID uuid.UUID) ([]StageOption, error) {
	rows, err := q.Query(ctx, `SELECT code, name FROM growth_stage_templates WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY sort_order`, farmID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := []StageOption{}
	for rows.Next() {
		var o StageOption
		if err := rows.Scan(&o.Code, &o.Name); err != nil {
			return nil, err
		}
		out = append(out, o)
	}
	return out, rows.Err()
}

func defaultStages(all []StageOption) []string {
	out := []string{}
	for _, o := range all {
		if !waterStressStages[o.Code] {
			out = append(out, o.Code)
		}
	}
	return out
}

// zoneStages trả các giai đoạn hiện tại của những khu vực vùng tưới cấp nước, trong vụ đang mở.
// Giai đoạn ghi cho cả vườn áp dụng cho mọi khu vực, trừ khi khu vực có giai đoạn riêng mới hơn.
// Vùng không gán khu vực thì xét cả vườn và mọi khu vực có giai đoạn riêng (thận trọng).
// Không có vụ đang mở hoặc chưa ghi giai đoạn: trả rỗng, luật không bị chặn theo giai đoạn.
func zoneStages(ctx context.Context, q querier, zoneID uuid.UUID, today time.Time) ([]StageOption, error) {
	var orchardID uuid.UUID
	if err := q.QueryRow(ctx, `SELECT orchard_id FROM irrigation_zones WHERE id=$1`, zoneID).Scan(&orchardID); err != nil {
		return nil, err
	}
	var zoneBlocks []uuid.UUID
	if err := q.QueryRow(ctx, `SELECT COALESCE(array_agg(block_id), '{}') FROM irrigation_zone_blocks WHERE zone_id=$1`, zoneID).
		Scan(&zoneBlocks); err != nil {
		return nil, err
	}
	rows, err := q.Query(ctx, `SELECT gs.block_id, t.code, t.name FROM growth_stages gs
		JOIN crop_cycles c ON c.id=gs.crop_cycle_id JOIN growth_stage_templates t ON t.id=gs.template_id
		WHERE c.orchard_id=$1 AND c.status='OPEN' AND c.deleted_at IS NULL AND gs.deleted_at IS NULL AND gs.started_on <= $2::date
		ORDER BY gs.started_on DESC, gs.created_at DESC`, orchardID, today.Format("2006-01-02"))
	if err != nil {
		return nil, err
	}
	type entry struct {
		stage StageOption
		order int // nhỏ hơn = mới hơn
	}
	var orchardWide *entry
	perBlock := map[uuid.UUID]*entry{}
	n := 0
	for rows.Next() {
		var block *uuid.UUID
		var o StageOption
		if err := rows.Scan(&block, &o.Code, &o.Name); err != nil {
			rows.Close()
			return nil, err
		}
		e := &entry{o, n}
		n++
		if block == nil {
			if orchardWide == nil {
				orchardWide = e
			}
		} else if perBlock[*block] == nil {
			perBlock[*block] = e
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	effective := func(b uuid.UUID) *entry {
		e := perBlock[b]
		if e == nil || (orchardWide != nil && orchardWide.order < e.order) {
			return orchardWide
		}
		return e
	}
	var picked []*entry
	if len(zoneBlocks) > 0 {
		for _, b := range zoneBlocks {
			picked = append(picked, effective(b))
		}
	} else {
		picked = append(picked, orchardWide)
		for b := range perBlock {
			picked = append(picked, effective(b))
		}
	}
	out := []StageOption{}
	for _, e := range picked {
		if e != nil && !slices.Contains(out, e.stage) {
			out = append(out, e.stage)
		}
	}
	slices.SortFunc(out, func(a, b StageOption) int { return strings.Compare(a.Code, b.Code) })
	return out, nil
}

func disallowedStage(r *Rule, current []StageOption) *StageOption {
	for _, st := range current {
		if !slices.Contains(r.AllowedStages, st.Code) {
			return &st
		}
	}
	return nil
}

// ---------- Ghi ----------

func parseHHMM(v string) (int, bool) {
	t, err := time.Parse("15:04", strings.TrimSpace(v))
	if err != nil {
		return 0, false
	}
	return t.Hour()*60 + t.Minute(), true
}

func (s *Service) validateRule(ctx context.Context, farmID uuid.UUID, maxRunSec int, in *RuleInput) (start, stop decimal.Decimal, err error) {
	start, err1 := decimal.NewFromString(strings.TrimSpace(in.StartBelow))
	stop, err2 := decimal.NewFromString(strings.TrimSpace(in.StopAbove))
	hundred := decimal.NewFromInt(100)
	switch {
	case err1 != nil || start.IsNegative() || start.GreaterThan(hundred):
		return start, stop, httpx.Validation("Ngưỡng bắt đầu tưới phải từ 0 đến 100%", map[string]string{"start_below": "invalid"})
	case err2 != nil || stop.IsNegative() || stop.GreaterThan(hundred):
		return start, stop, httpx.Validation("Ngưỡng dừng tưới phải từ 0 đến 100%", map[string]string{"stop_above": "invalid"})
	case !start.LessThan(stop):
		// ADR-009 quy tắc 4: ngưỡng bắt đầu < ngưỡng dừng.
		return start, stop, httpx.Validation("Ngưỡng bắt đầu tưới phải nhỏ hơn ngưỡng dừng", map[string]string{"stop_above": "not_above_start"})
	}
	if in.RunMin < 1 || in.RunMin*60 > maxRunSec {
		return start, stop, httpx.Validation(fmt.Sprintf("Mỗi lần tưới từ 1 đến %d phút (giới hạn của vùng)", maxRunSec/60),
			map[string]string{"run_min": "out_of_range"})
	}
	if in.MinGapMin == nil {
		v := 60
		in.MinGapMin = &v
	}
	if *in.MinGapMin < 0 || *in.MinGapMin > 1440 {
		return start, stop, httpx.Validation("Khoảng nghỉ giữa hai lần tưới từ 0 đến 1440 phút", map[string]string{"min_gap_min": "out_of_range"})
	}
	if in.NoRiseMin == 0 {
		in.NoRiseMin = 20
	}
	if in.NoRiseMin < 5 || in.NoRiseMin > 120 {
		return start, stop, httpx.Validation("Thời gian kiểm tra độ ẩm không tăng từ 5 đến 120 phút", map[string]string{"no_rise_min": "out_of_range"})
	}
	if len(in.Windows) > 4 {
		return start, stop, httpx.Validation("Tối đa 4 khung giờ", map[string]string{"windows": "too_many"})
	}
	for i, w := range in.Windows {
		f, ok1 := parseHHMM(w.From)
		t, ok2 := parseHHMM(w.To)
		if !ok1 || !ok2 || f == t {
			return start, stop, httpx.Validation("Khung giờ không hợp lệ (dạng 05:00–09:00)", map[string]string{"windows": "invalid"})
		}
		in.Windows[i] = RuleWindow{From: fmt.Sprintf("%02d:%02d", f/60, f%60), To: fmt.Sprintf("%02d:%02d", t/60, t%60)}
	}
	if in.Windows == nil {
		in.Windows = []RuleWindow{}
	}
	all, err := stageOptions(ctx, s.db, farmID)
	if err != nil {
		return start, stop, err
	}
	if in.AllowedStages == nil {
		in.AllowedStages = defaultStages(all)
	}
	for _, code := range in.AllowedStages {
		if !slices.ContainsFunc(all, func(o StageOption) bool { return o.Code == code }) {
			return start, stop, httpx.Validation("Giai đoạn không có trong danh mục của trang trại", map[string]string{"allowed_stages": "unknown"})
		}
	}
	return start, stop, nil
}

// SaveRule tạo hoặc sửa luật của vùng. Tắt luật thì xóa trạng thái tạm dừng; bật lại sau khi tắt
// được coi là hành động chủ động của người dùng và được kiểm tra giai đoạn ngay.
func (s *Service) SaveRule(ctx context.Context, farmID, userID, zoneID uuid.UUID, in RuleInput) (*RuleView, error) {
	var deviceID uuid.UUID
	var maxRun int
	err := s.db.QueryRow(ctx, `SELECT device_id, max_run_sec FROM irrigation_zones WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
		zoneID, farmID).Scan(&deviceID, &maxRun)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	start, stop, err := s.validateRule(ctx, farmID, maxRun, &in)
	if err != nil {
		return nil, err
	}
	if in.Enabled {
		sensors, _, err := usableSensors(ctx, s.db, zoneID, deviceID)
		if err != nil {
			return nil, err
		}
		if len(sensors) == 0 {
			return nil, ErrNoUsableSensor
		}
	}
	windows, _ := json.Marshal(in.Windows)
	today := vnDayStart(s.now())
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `SELECT 1 FROM irrigation_zones WHERE id=$1 FOR UPDATE`, zoneID); err != nil {
			return err
		}
		old, err := ruleForZone(ctx, tx, farmID, zoneID)
		if err != nil {
			return err
		}
		id := uuid.New()
		keepPause := false
		if old != nil {
			id = old.ID
			keepPause = old.Enabled && in.Enabled
		}
		if _, err := tx.Exec(ctx, `INSERT INTO irrigation_rules (id, farm_id, zone_id, enabled, start_below, stop_above, run_sec,
			min_gap_sec, no_rise_sec, windows, allowed_stages, updated_by) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
			ON CONFLICT (id) DO UPDATE SET enabled=EXCLUDED.enabled, start_below=EXCLUDED.start_below, stop_above=EXCLUDED.stop_above,
			run_sec=EXCLUDED.run_sec, min_gap_sec=EXCLUDED.min_gap_sec, no_rise_sec=EXCLUDED.no_rise_sec, windows=EXCLUDED.windows,
			allowed_stages=EXCLUDED.allowed_stages, updated_by=EXCLUDED.updated_by, updated_at=now()`,
			id, farmID, zoneID, in.Enabled, start, stop, in.RunMin*60, *in.MinGapMin*60, in.NoRiseMin*60, windows,
			in.AllowedStages, userID); err != nil {
			return err
		}
		if !keepPause {
			if _, err := tx.Exec(ctx, `UPDATE irrigation_rules SET paused_reason=NULL, paused_stage=NULL, paused_detail=NULL,
				paused_at=NULL WHERE id=$1`, id); err != nil {
				return err
			}
		}
		if in.Enabled && !keepPause {
			r, err := ruleForZone(ctx, tx, farmID, zoneID)
			if err != nil {
				return err
			}
			if err := s.pauseIfStageBlocked(ctx, tx, r, today); err != nil {
				return err
			}
		}
		if err := touchRuleConfig(ctx, tx, id, deviceID); err != nil {
			return err
		}
		if err := auditTx(ctx, tx, farmID, userID, "irrigation_rule.save", "irrigation_rule", id, in); err != nil {
			return err
		}
		return notify(ctx, tx, farmID, "rule")
	})
	if err != nil {
		return nil, err
	}
	s.kickConfig()
	return s.GetRule(ctx, farmID, zoneID)
}

// ResumeRule bật lại luật đã bị hệ thống tạm dừng. Nếu vùng vẫn ở giai đoạn không cho phép thì từ chối:
// người dùng phải thêm giai đoạn đó vào luật (quyết định chủ động), ứng dụng không tự quyết.
func (s *Service) ResumeRule(ctx context.Context, farmID, userID, zoneID uuid.UUID) (*RuleView, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		r, err := ruleForZone(ctx, tx, farmID, zoneID)
		if err != nil {
			return err
		}
		if r == nil {
			return ErrRuleNotFound
		}
		if _, err := tx.Exec(ctx, `SELECT 1 FROM irrigation_rules WHERE id=$1 FOR UPDATE`, r.ID); err != nil {
			return err
		}
		if !r.Enabled {
			return httpx.Conflict("RULE_OFF", "Luật đang tắt, hãy bật luật trong phần cài đặt")
		}
		if r.PausedReason == nil {
			return nil
		}
		current, err := zoneStages(ctx, tx, zoneID, vnDayStart(s.now()))
		if err != nil {
			return err
		}
		if st := disallowedStage(r, current); st != nil {
			return httpx.Conflict("STAGE_NOT_ALLOWED", fmt.Sprintf(
				"Vùng đang ở giai đoạn %s. Thêm giai đoạn này vào luật nếu vẫn muốn tưới tự động.", st.Name))
		}
		if _, err := tx.Exec(ctx, `UPDATE irrigation_rules SET paused_reason=NULL, paused_stage=NULL, paused_detail=NULL,
			paused_at=NULL, updated_by=$2, updated_at=now() WHERE id=$1`, r.ID, userID); err != nil {
			return err
		}
		if err := touchRuleConfig(ctx, tx, r.ID, r.deviceID); err != nil {
			return err
		}
		if err := auditTx(ctx, tx, farmID, userID, "irrigation_rule.resume", "irrigation_rule", r.ID, nil); err != nil {
			return err
		}
		return notify(ctx, tx, farmID, "rule")
	})
	if err != nil {
		return nil, err
	}
	s.kickConfig()
	return s.GetRule(ctx, farmID, zoneID)
}

// touchRuleConfig tăng phiên bản cấu hình của bộ điều khiển và ghi phiên bản đó vào luật,
// để app chỉ báo "đang áp dụng" khi thiết bị xác nhận đúng phiên bản (ADR-009 quy tắc 4).
func touchRuleConfig(ctx context.Context, tx pgx.Tx, ruleID, deviceID uuid.UUID) error {
	if err := bumpConfig(ctx, tx, deviceID); err != nil {
		return err
	}
	_, err := tx.Exec(ctx, `UPDATE irrigation_rules SET config_version=(SELECT config_version FROM devices WHERE id=$2) WHERE id=$1`,
		ruleID, deviceID)
	return err
}

func (s *Service) pauseIfStageBlocked(ctx context.Context, tx pgx.Tx, r *Rule, today time.Time) error {
	current, err := zoneStages(ctx, tx, r.ZoneID, today)
	if err != nil {
		return err
	}
	st := disallowedStage(r, current)
	if st == nil {
		return nil
	}
	detail := fmt.Sprintf("Vườn chuyển sang giai đoạn %s, tưới tự động tạm dừng. Bật lại khi cần.", st.Name)
	return pauseRuleTx(ctx, tx, r, PauseStage, &st.Code, detail)
}

func pauseRuleTx(ctx context.Context, tx pgx.Tx, r *Rule, reason string, stage *string, detail string) error {
	tag, err := tx.Exec(ctx, `UPDATE irrigation_rules SET paused_reason=$2, paused_stage=$3, paused_detail=$4, paused_at=now()
		WHERE id=$1 AND paused_reason IS NULL AND deleted_at IS NULL`, r.ID, reason, stage, detail)
	if err != nil || tag.RowsAffected() == 0 {
		return err
	}
	if err := touchRuleConfig(ctx, tx, r.ID, r.deviceID); err != nil {
		return err
	}
	var farmID uuid.UUID
	if err := tx.QueryRow(ctx, `SELECT farm_id FROM irrigation_rules WHERE id=$1`, r.ID).Scan(&farmID); err != nil {
		return err
	}
	if _, err := tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
		VALUES ($1, NULL, 'irrigation_rule.pause', 'irrigation_rule', $2, $3)`, farmID, r.ID,
		mustJSON(map[string]any{"reason": reason, "stage": stage, "detail": detail})); err != nil {
		return err
	}
	return notify(ctx, tx, farmID, "rule")
}

func ruleFaultText(reason string, noRiseSec int) string {
	switch reason {
	case "NO_RISE":
		return fmt.Sprintf("Đã tưới %d phút mà độ ẩm đất không tăng. Kiểm tra cảm biến, van và đường ống rồi bật lại.", noRiseSec/60)
	case "STUCK":
		return "Số đo độ ẩm đứng yên bất thường. Kiểm tra cảm biến rồi bật lại."
	default:
		return "Bộ điều khiển báo bất thường khi tưới tự động. Kiểm tra tại vườn rồi bật lại."
	}
}

// ---------- Cấu hình gửi xuống bộ điều khiển ----------

type DeviceConfig struct {
	Version     int          `json:"version"`
	TZOffsetMin int          `json:"tz_offset_min"`
	Pumps       []PumpConfig `json:"pumps"`
	Zones       []ZoneConfig `json:"zones"`
}

type PumpConfig struct {
	Channel   string `json:"ch"`
	MaxOpen   int    `json:"max_open"`
	MaxRunSec int    `json:"max_run_sec"`
}

type ZoneConfig struct {
	Valve          string           `json:"valve"`
	Pump           string           `json:"pump"`
	MaxRunSec      int              `json:"max_run_sec"`
	DailyMaxSec    int              `json:"daily_max_sec"`
	DailyMaxStarts int              `json:"daily_max_starts"`
	MaxLiters      *decimal.Decimal `json:"max_liters"`
	Auto           *AutoConfig      `json:"auto"` // nil: không tưới tự động
}

type AutoConfig struct {
	RuleID     uuid.UUID       `json:"rule_id"`
	StartBelow decimal.Decimal `json:"start_below"`
	StopAbove  decimal.Decimal `json:"stop_above"`
	RunSec     int             `json:"run_sec"`
	MinGapSec  int             `json:"min_gap_sec"`
	NoRiseSec  int             `json:"no_rise_sec"`
	StaleSec   int             `json:"stale_sec"`
	Windows    []RuleWindow    `json:"windows"`
	Sensors    []SensorConfig  `json:"sensors"`
}

type SensorConfig struct {
	Channel string `json:"ch"`
	Calibration
}

// usableSensors: cảm biến độ ẩm của vùng, nối vào cùng bộ điều khiển và đã hiệu chuẩn,
// vì bộ điều khiển phải tự tính VWC khi mất mạng. Trả kèm thời gian coi số đo là cũ.
func usableSensors(ctx context.Context, q querier, zoneID, deviceID uuid.UUID) ([]SensorConfig, int, error) {
	rows, err := q.Query(ctx, `SELECT s.channel, s.cal_raw_dry, s.cal_vwc_dry, s.cal_raw_wet, s.cal_vwc_wet, s.stale_after_sec,
		COALESCE(d.sample_sec, 0) FROM sensors s JOIN devices d ON d.id=s.device_id
		WHERE s.zone_id=$1 AND s.device_id=$2 AND s.type=$3 AND s.deleted_at IS NULL AND s.cal_raw_dry IS NOT NULL
		ORDER BY s.channel`, zoneID, deviceID, SoilMoisture)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()
	out := []SensorConfig{}
	stale := 0
	for rows.Next() {
		var c SensorConfig
		var staleSec *int
		var sample int
		if err := rows.Scan(&c.Channel, &c.RawDry, &c.VWCDry, &c.RawWet, &c.VWCWet, &staleSec, &sample); err != nil {
			return nil, 0, err
		}
		if d := int(staleAfter(staleSec, sample).Seconds()); stale == 0 || d < stale {
			stale = d
		}
		out = append(out, c)
	}
	return out, stale, rows.Err()
}

func buildConfig(ctx context.Context, q querier, deviceID uuid.UUID) (*DeviceConfig, error) {
	cfg := &DeviceConfig{TZOffsetMin: 7 * 60, Pumps: []PumpConfig{}, Zones: []ZoneConfig{}}
	if err := q.QueryRow(ctx, `SELECT config_version FROM devices WHERE id=$1`, deviceID).Scan(&cfg.Version); err != nil {
		return nil, err
	}
	rows, err := q.Query(ctx, `SELECT channel, max_open_zones, max_run_sec FROM pumps WHERE device_id=$1 AND deleted_at IS NULL
		ORDER BY channel`, deviceID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var p PumpConfig
		if err := rows.Scan(&p.Channel, &p.MaxOpen, &p.MaxRunSec); err != nil {
			rows.Close()
			return nil, err
		}
		cfg.Pumps = append(cfg.Pumps, p)
	}
	rows.Close()
	type zoneRow struct {
		id uuid.UUID
		ZoneConfig
	}
	var zones []zoneRow
	rows, err = q.Query(ctx, `SELECT z.id, z.valve_channel, p.channel, z.max_run_sec, z.daily_max_sec, z.daily_max_starts, z.max_liters
		FROM irrigation_zones z JOIN pumps p ON p.id=z.pump_id WHERE z.device_id=$1 AND z.deleted_at IS NULL ORDER BY z.valve_channel`, deviceID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var z zoneRow
		if err := rows.Scan(&z.id, &z.Valve, &z.Pump, &z.MaxRunSec, &z.DailyMaxSec, &z.DailyMaxStarts, &z.MaxLiters); err != nil {
			rows.Close()
			return nil, err
		}
		zones = append(zones, z)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	for _, z := range zones {
		zc := z.ZoneConfig
		r, err := scanRule(q.QueryRow(ctx, ruleSelect+`WHERE r.zone_id=$1 AND r.deleted_at IS NULL`, z.id))
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return nil, err
		}
		if r != nil && r.Enabled && r.PausedReason == nil {
			sensors, stale, err := usableSensors(ctx, q, z.id, deviceID)
			if err != nil {
				return nil, err
			}
			if len(sensors) > 0 {
				zc.Auto = &AutoConfig{RuleID: r.ID, StartBelow: r.StartBelow, StopAbove: r.StopAbove, RunSec: r.RunSec,
					MinGapSec: r.MinGapSec, NoRiseSec: r.NoRiseSec, StaleSec: stale, Windows: r.Windows, Sensors: sensors}
			}
		}
		cfg.Zones = append(cfg.Zones, zc)
	}
	return cfg, nil
}

// ---------- Vòng đối soát ----------

// kickConfig đánh thức vòng đối soát để gửi cấu hình ngay sau khi người dùng sửa.
func (s *Service) kickConfig() {
	if s.kick == nil {
		return
	}
	select {
	case s.kick <- struct{}{}:
	default:
	}
}

// RunRuleLoop chạy đối soát định kỳ: tạm dừng luật khi vườn chuyển sang giai đoạn không cho phép,
// và gửi cấu hình chưa gửi tới bộ điều khiển. Mọi bước đều lặp lại được (nhiều tiến trình API cùng chạy không sao).
func (s *Service) RunRuleLoop(ctx context.Context, log *slog.Logger, every time.Duration) {
	t := time.NewTicker(every)
	defer t.Stop()
	for {
		if err := s.ReconcileRules(ctx); err != nil && ctx.Err() == nil {
			log.Warn("reconcile irrigation rules", "err", err)
		}
		select {
		case <-ctx.Done():
			return
		case <-t.C:
		case <-s.kick:
		}
	}
}

func (s *Service) ReconcileRules(ctx context.Context) error {
	today := vnDayStart(s.now())
	rows, err := s.db.Query(ctx, ruleSelect+`WHERE r.enabled AND r.paused_reason IS NULL AND r.deleted_at IS NULL AND z.deleted_at IS NULL`)
	if err != nil {
		return err
	}
	var rules []*Rule
	for rows.Next() {
		r, err := scanRule(rows)
		if err != nil {
			rows.Close()
			return err
		}
		rules = append(rules, r)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	for _, r := range rules {
		if err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
			return s.pauseIfStageBlocked(ctx, tx, r, today)
		}); err != nil {
			return err
		}
	}
	return s.publishConfigs(ctx)
}

func (s *Service) publishConfigs(ctx context.Context) error {
	if s.pub == nil {
		return nil
	}
	rows, err := s.db.Query(ctx, `SELECT id, serial FROM devices WHERE farm_id IS NOT NULL AND config_version > config_sent_version`)
	if err != nil {
		return err
	}
	type dev struct {
		id     uuid.UUID
		serial string
	}
	var devs []dev
	for rows.Next() {
		var d dev
		if err := rows.Scan(&d.id, &d.serial); err != nil {
			rows.Close()
			return err
		}
		devs = append(devs, d)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	for _, d := range devs {
		cfg, err := buildConfig(ctx, s.db, d.id)
		if err != nil {
			return err
		}
		b, _ := json.Marshal(cfg)
		// Retained: bộ điều khiển kết nối lại sẽ nhận ngay cấu hình mới nhất.
		if err := s.pub.Publish(TopicPrefix+d.serial+"/config", b, true); err != nil {
			return fmt.Errorf("publish config %s: %w", d.serial, err)
		}
		if _, err := s.db.Exec(ctx, `UPDATE devices SET config_sent_version=GREATEST(config_sent_version, $2) WHERE id=$1`,
			d.id, cfg.Version); err != nil {
			return err
		}
	}
	return nil
}
