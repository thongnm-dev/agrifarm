// Package cropcycle quản lý mùa vụ của vườn và sự kiện chuyển giai đoạn sinh trưởng (WF-06).
package cropcycle

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrOpenCycleExists = httpx.Conflict("OPEN_CYCLE_EXISTS", "Vườn đang có mùa vụ chưa chốt. Hãy chốt mùa vụ cũ trước khi tạo mùa vụ mới")
	ErrCycleClosed     = httpx.NewError(http.StatusConflict, "CYCLE_CLOSED", "Mùa vụ đã chốt, không thể thay đổi")
)

type CropCycle struct {
	ID                 uuid.UUID `json:"id"`
	FarmID             uuid.UUID `json:"farm_id"`
	OrchardID          uuid.UUID `json:"orchard_id"`
	Name               string    `json:"name"`
	StartDate          string    `json:"start_date"`
	EndDate            *string   `json:"end_date"`
	Status             string    `json:"status"`
	ExpectedYieldMinKg *string   `json:"expected_yield_min_kg"`
	ExpectedYieldMaxKg *string   `json:"expected_yield_max_kg"`
	// Giai đoạn hiện tại của cả vườn (sự kiện gần nhất không gắn khu vực).
	CurrentStage *Stage    `json:"current_stage"`
	Stages       []Stage   `json:"stages,omitempty"`
	Version      int64     `json:"version"`
	CreatedAt    time.Time `json:"created_at"`
	UpdatedAt    time.Time `json:"updated_at"`
}

type Stage struct {
	ID              uuid.UUID  `json:"id"`
	CropCycleID     uuid.UUID  `json:"crop_cycle_id"`
	BlockID         *uuid.UUID `json:"block_id"`
	TemplateID      uuid.UUID  `json:"template_id"`
	Code            string     `json:"code"`
	Name            string     `json:"name"`
	SortOrder       int        `json:"sort_order"`
	StartedOn       string     `json:"started_on"`
	ExpectedEndDate *string    `json:"expected_end_date"`
	Notes           *string    `json:"notes"`
	Version         int64      `json:"version"`
	CreatedAt       time.Time  `json:"created_at"`
}

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

const cycleCols = `id, farm_id, orchard_id, name, start_date::text, end_date::text, status,
	expected_yield_min_kg::text, expected_yield_max_kg::text, version, created_at, updated_at`

func scanCycle(r pgx.Row) (CropCycle, error) {
	var c CropCycle
	err := r.Scan(&c.ID, &c.FarmID, &c.OrchardID, &c.Name, &c.StartDate, &c.EndDate, &c.Status,
		&c.ExpectedYieldMinKg, &c.ExpectedYieldMaxKg, &c.Version, &c.CreatedAt, &c.UpdatedAt)
	return c, err
}

const stageSelect = `SELECT gs.id, gs.crop_cycle_id, gs.block_id, gs.template_id, t.code, t.name, t.sort_order,
	gs.started_on::text, gs.expected_end_date::text, gs.notes, gs.version, gs.created_at
	FROM growth_stages gs JOIN growth_stage_templates t ON t.id = gs.template_id`

func scanStage(r pgx.Row) (Stage, error) {
	var s Stage
	err := r.Scan(&s.ID, &s.CropCycleID, &s.BlockID, &s.TemplateID, &s.Code, &s.Name, &s.SortOrder,
		&s.StartedOn, &s.ExpectedEndDate, &s.Notes, &s.Version, &s.CreatedAt)
	return s, err
}

func (s *Service) ListForOrchard(ctx context.Context, farmID, orchardID uuid.UUID) ([]CropCycle, error) {
	if err := dbutil.EnsureInFarm(ctx, s.db, "orchards", farmID, orchardID, "orchard_id"); err != nil {
		return nil, httpx.ErrNotFound
	}
	rows, err := s.db.Query(ctx, `SELECT `+cycleCols+` FROM crop_cycles
		WHERE farm_id=$1 AND orchard_id=$2 AND deleted_at IS NULL ORDER BY start_date DESC`, farmID, orchardID)
	if err != nil {
		return nil, err
	}
	cycles, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (CropCycle, error) { return scanCycle(r) })
	if err != nil {
		return nil, err
	}
	for i := range cycles {
		if cycles[i].CurrentStage, err = s.currentStage(ctx, cycles[i].ID); err != nil {
			return nil, err
		}
	}
	return cycles, nil
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*CropCycle, error) {
	c, err := scanCycle(s.db.QueryRow(ctx, `SELECT `+cycleCols+` FROM crop_cycles
		WHERE farm_id=$1 AND id=$2 AND deleted_at IS NULL`, farmID, id))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, stageSelect+` WHERE gs.crop_cycle_id=$1 AND gs.deleted_at IS NULL
		ORDER BY gs.started_on, t.sort_order, gs.created_at`, id)
	if err != nil {
		return nil, err
	}
	c.Stages, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (Stage, error) { return scanStage(r) })
	if err != nil {
		return nil, err
	}
	if c.CurrentStage, err = s.currentStage(ctx, id); err != nil {
		return nil, err
	}
	return &c, nil
}

func (s *Service) currentStage(ctx context.Context, cycleID uuid.UUID) (*Stage, error) {
	st, err := scanStage(s.db.QueryRow(ctx, stageSelect+` WHERE gs.crop_cycle_id=$1 AND gs.block_id IS NULL
		AND gs.deleted_at IS NULL ORDER BY gs.started_on DESC, t.sort_order DESC, gs.created_at DESC LIMIT 1`, cycleID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &st, nil
}

type CycleInput struct {
	ID                 *uuid.UUID `json:"id"`
	Name               string     `json:"name"`
	StartDate          string     `json:"start_date"`
	ExpectedYieldMinKg *string    `json:"expected_yield_min_kg"`
	ExpectedYieldMaxKg *string    `json:"expected_yield_max_kg"`
	// Giai đoạn ban đầu (tùy chọn, dùng ở bước 3 onboarding).
	InitialStageTemplateID *uuid.UUID `json:"initial_stage_template_id"`
	Version                int64      `json:"version"`
}

func (in *CycleInput) validate(create bool) error {
	in.Name = strings.TrimSpace(in.Name)
	d := map[string]string{}
	if in.Name == "" {
		d["name"] = "required"
	}
	if create && !dbutil.ValidDate(in.StartDate) {
		d["start_date"] = "invalid_date"
	}
	if !dbutil.ValidDecimal(in.ExpectedYieldMinKg, false) {
		d["expected_yield_min_kg"] = "invalid_number"
	}
	if !dbutil.ValidDecimal(in.ExpectedYieldMaxKg, false) {
		d["expected_yield_max_kg"] = "invalid_number"
	}
	if len(d) > 0 {
		return httpx.Validation("Thông tin mùa vụ chưa hợp lệ", d)
	}
	return nil
}

// Create mở mùa vụ mới cho vườn. Mỗi vườn chỉ có một mùa vụ OPEN.
func (s *Service) Create(ctx context.Context, farmID, orchardID uuid.UUID, in CycleInput) (*CropCycle, error) {
	if err := in.validate(true); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if err := dbutil.EnsureInFarm(ctx, tx, "orchards", farmID, orchardID, "orchard_id"); err != nil {
			return httpx.ErrNotFound
		}
		existed, err := dbutil.ClaimID(ctx, tx, "crop_cycles", farmID, id)
		if err != nil || existed {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO crop_cycles (id, farm_id, orchard_id, name, start_date,
			expected_yield_min_kg, expected_yield_max_kg) VALUES ($1,$2,$3,$4,$5::date,$6::numeric,$7::numeric)`,
			id, farmID, orchardID, in.Name, in.StartDate, dbutil.NZ(in.ExpectedYieldMinKg), dbutil.NZ(in.ExpectedYieldMaxKg))
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && pgErr.Code == "23505" {
			return ErrOpenCycleExists
		}
		if err != nil {
			return err
		}
		if in.InitialStageTemplateID != nil {
			if err := dbutil.EnsureInFarm(ctx, tx, "growth_stage_templates", farmID, *in.InitialStageTemplateID, "initial_stage_template_id"); err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, `INSERT INTO growth_stages (id, farm_id, crop_cycle_id, template_id, started_on)
				VALUES ($1,$2,$3,$4,$5::date)`, uuid.New(), farmID, id, *in.InitialStageTemplateID, in.StartDate); err != nil {
				return err
			}
		}
		// Hoạt động ghi khi vườn đang "Chuẩn bị" được gắn vào mùa vụ mới (ADR mục 3, [GIẢ ĐỊNH]).
		_, err = tx.Exec(ctx, `UPDATE activity_targets SET crop_cycle_id=$1
			WHERE farm_id=$2 AND orchard_id=$3 AND crop_cycle_id IS NULL AND deleted_at IS NULL`, id, farmID, orchardID)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in CycleInput) (*CropCycle, error) {
	if err := in.validate(false); err != nil {
		return nil, err
	}
	tag, err := s.db.Exec(ctx, `UPDATE crop_cycles SET name=$4, expected_yield_min_kg=$5::numeric, expected_yield_max_kg=$6::numeric
		WHERE farm_id=$1 AND id=$2 AND version=$3 AND status='OPEN' AND deleted_at IS NULL`,
		farmID, id, in.Version, in.Name, dbutil.NZ(in.ExpectedYieldMinKg), dbutil.NZ(in.ExpectedYieldMaxKg))
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		c, err := s.Get(ctx, farmID, id)
		if err != nil {
			return nil, err
		}
		if c.Status != "OPEN" {
			return nil, ErrCycleClosed
		}
		return nil, dbutil.ErrVersion
	}
	return s.Get(ctx, farmID, id)
}

type CloseInput struct {
	EndDate string `json:"end_date"`
}

// Close chốt mùa vụ: khóa sổ, bản ghi sau đó chỉ điều chỉnh bằng bút toán mới (ADR-017 quy tắc 9).
func (s *Service) Close(ctx context.Context, farmID, id uuid.UUID, in CloseInput) (*CropCycle, error) {
	if !dbutil.ValidDate(in.EndDate) {
		return nil, httpx.Validation("Ngày kết thúc không hợp lệ", map[string]string{"end_date": "invalid_date"})
	}
	tag, err := s.db.Exec(ctx, `UPDATE crop_cycles SET status='CLOSED', end_date=$3::date
		WHERE farm_id=$1 AND id=$2 AND status='OPEN' AND deleted_at IS NULL AND start_date <= $3::date`, farmID, id, in.EndDate)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		c, err := s.Get(ctx, farmID, id)
		if err != nil {
			return nil, err
		}
		if c.Status != "OPEN" {
			return nil, ErrCycleClosed
		}
		return nil, httpx.Validation("Ngày kết thúc phải sau ngày bắt đầu", map[string]string{"end_date": "before_start"})
	}
	return s.Get(ctx, farmID, id)
}

type StageInput struct {
	ID              *uuid.UUID `json:"id"`
	TemplateID      uuid.UUID  `json:"template_id"`
	BlockID         *uuid.UUID `json:"block_id"`
	StartedOn       string     `json:"started_on"`
	ExpectedEndDate *string    `json:"expected_end_date"`
	Notes           *string    `json:"notes"`
}

// AddStage ghi một sự kiện chuyển giai đoạn. Không ghi đè sự kiện cũ (ADR-016).
func (s *Service) AddStage(ctx context.Context, farmID, cycleID uuid.UUID, in StageInput) (*Stage, error) {
	d := map[string]string{}
	if !dbutil.ValidDate(in.StartedOn) {
		d["started_on"] = "invalid_date"
	}
	if e := dbutil.NZ(in.ExpectedEndDate); e != nil && (!dbutil.ValidDate(*e) || *e < in.StartedOn) {
		d["expected_end_date"] = "invalid_date"
	}
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin giai đoạn chưa hợp lệ", d)
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var orchardID uuid.UUID
		var status string
		err := tx.QueryRow(ctx, `SELECT orchard_id, status FROM crop_cycles WHERE farm_id=$1 AND id=$2 AND deleted_at IS NULL`,
			farmID, cycleID).Scan(&orchardID, &status)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status != "OPEN" {
			return ErrCycleClosed
		}
		if err := dbutil.EnsureInFarm(ctx, tx, "growth_stage_templates", farmID, in.TemplateID, "template_id"); err != nil {
			return err
		}
		if in.BlockID != nil {
			var ok bool
			if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM orchard_blocks WHERE id=$1 AND farm_id=$2 AND orchard_id=$3
				AND deleted_at IS NULL)`, *in.BlockID, farmID, orchardID).Scan(&ok); err != nil {
				return err
			}
			if !ok {
				return httpx.Validation("Khu vực không thuộc vườn này", map[string]string{"block_id": "not_found"})
			}
		}
		existed, err := dbutil.ClaimID(ctx, tx, "growth_stages", farmID, id)
		if err != nil || existed {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO growth_stages (id, farm_id, crop_cycle_id, block_id, template_id, started_on,
			expected_end_date, notes) VALUES ($1,$2,$3,$4,$5,$6::date,$7::date,$8)`,
			id, farmID, cycleID, in.BlockID, in.TemplateID, in.StartedOn, dbutil.NZ(in.ExpectedEndDate), dbutil.NZ(in.Notes))
		return err
	})
	if err != nil {
		return nil, err
	}
	st, err := scanStage(s.db.QueryRow(ctx, stageSelect+` WHERE gs.id=$1`, id))
	if err != nil {
		return nil, err
	}
	return &st, nil
}
