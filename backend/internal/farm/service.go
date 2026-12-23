package farm

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Farm struct {
	ID       uuid.UUID `json:"id"`
	Name     string    `json:"name"`
	Currency string    `json:"currency"`
	Timezone string    `json:"timezone"`
	Role     Role      `json:"role"`
	// CanIrrigate: quyền điều khiển bơm/tưới là quyền riêng, chủ cấp cho từng người (ADR mục 5).
	CanIrrigate bool      `json:"can_control_irrigation"`
	Version     int64     `json:"version"`
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
}

type Service struct{ db *pgxpool.Pool }

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db} }

type CreateInput struct {
	ID   *uuid.UUID `json:"id"`
	Name string     `json:"name"`
}

// Create tạo trang trại, gán người tạo làm OWNER và sinh danh mục mặc định.
func (s *Service) Create(ctx context.Context, userID uuid.UUID, in CreateInput) (*Farm, error) {
	name := strings.TrimSpace(in.Name)
	if name == "" {
		return nil, httpx.Validation("Vui lòng nhập tên trang trại", map[string]string{"name": "required"})
	}
	// Access token còn hạn vài phút sau khi xóa tài khoản: không để tạo trang trại mồ côi.
	if _, err := s.userPhone(ctx, userID); errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrUnauthorized
	} else if err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	var f Farm
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var owner uuid.UUID
		err := tx.QueryRow(ctx, `SELECT owner_id FROM farms WHERE id=$1`, id).Scan(&owner)
		switch {
		case err == nil && owner == userID:
			// Yêu cầu tạo được gửi lại: trả trang trại đã có.
			f.Role = RoleOwner
			f.CanIrrigate = true
			return tx.QueryRow(ctx, `SELECT id, name, currency, timezone, version, created_at, updated_at
				FROM farms WHERE id=$1`, id).Scan(&f.ID, &f.Name, &f.Currency, &f.Timezone, &f.Version, &f.CreatedAt, &f.UpdatedAt)
		case err == nil:
			return httpx.Conflict("ID_TAKEN", "Mã định danh đã tồn tại")
		case err != pgx.ErrNoRows:
			return err
		}
		err = tx.QueryRow(ctx, `INSERT INTO farms (id, name, owner_id) VALUES ($1,$2,$3)
			RETURNING id, name, currency, timezone, version, created_at, updated_at`, id, name, userID).
			Scan(&f.ID, &f.Name, &f.Currency, &f.Timezone, &f.Version, &f.CreatedAt, &f.UpdatedAt)
		if err != nil {
			return err
		}
		f.Role = RoleOwner
		f.CanIrrigate = true
		if _, err := tx.Exec(ctx, `INSERT INTO farm_members (id, farm_id, user_id, role, can_control_irrigation)
			VALUES ($1,$2,$3,'OWNER',true)`, uuid.New(), id, userID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO warehouses (id, farm_id, name, is_default) VALUES ($1,$2,'Kho chung',true)`,
			uuid.New(), id); err != nil {
			return err
		}
		return seedDefaults(ctx, tx, id)
	})
	if err != nil {
		return nil, err
	}
	return &f, nil
}

func seedDefaults(ctx context.Context, tx pgx.Tx, farmID uuid.UUID) error {
	batch := &pgx.Batch{}
	for i, st := range defaultGrowthStages {
		batch.Queue(`INSERT INTO growth_stage_templates (id, farm_id, code, name, sort_order) VALUES ($1,$2,$3,$4,$5)`,
			uuid.New(), farmID, st.Code, st.Name, i+1)
	}
	for i, at := range defaultActivityTypes {
		batch.Queue(`INSERT INTO activity_types (id, farm_id, code, name, sort_order, is_system) VALUES ($1,$2,$3,$4,$5,true)`,
			uuid.New(), farmID, at.Code, at.Name, i+1)
	}
	for i, pc := range defaultProductCategories {
		batch.Queue(`INSERT INTO product_categories (id, farm_id, code, name, sort_order) VALUES ($1,$2,$3,$4,$5)`,
			uuid.New(), farmID, pc.Code, pc.Name, i+1)
	}
	for i, g := range defaultHarvestGrades {
		batch.Queue(`INSERT INTO harvest_grades (id, farm_id, name, sort_order) VALUES ($1,$2,$3,$4)`,
			uuid.New(), farmID, g, i+1)
	}
	return tx.SendBatch(ctx, batch).Close()
}

func (s *Service) ListForUser(ctx context.Context, userID uuid.UUID) ([]Farm, error) {
	rows, err := s.db.Query(ctx, `SELECT f.id, f.name, f.currency, f.timezone, fm.role, fm.can_control_irrigation, f.version, f.created_at, f.updated_at
		FROM farms f JOIN farm_members fm ON fm.farm_id = f.id
		WHERE fm.user_id=$1 AND fm.deleted_at IS NULL AND f.deleted_at IS NULL ORDER BY f.created_at`, userID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Farm, error) {
		var f Farm
		err := r.Scan(&f.ID, &f.Name, &f.Currency, &f.Timezone, &f.Role, &f.CanIrrigate, &f.Version, &f.CreatedAt, &f.UpdatedAt)
		return f, err
	})
}

func (s *Service) Get(ctx context.Context, m *Membership) (*Farm, error) {
	f := Farm{Role: m.Role, CanIrrigate: m.CanIrrigate}
	err := s.db.QueryRow(ctx, `SELECT id, name, currency, timezone, version, created_at, updated_at
		FROM farms WHERE id=$1 AND deleted_at IS NULL`, m.FarmID).
		Scan(&f.ID, &f.Name, &f.Currency, &f.Timezone, &f.Version, &f.CreatedAt, &f.UpdatedAt)
	if err == pgx.ErrNoRows {
		return nil, httpx.ErrNotFound
	}
	return &f, err
}

type UpdateInput struct {
	Name    string `json:"name"`
	Version int64  `json:"version"`
}

func (s *Service) Update(ctx context.Context, m *Membership, in UpdateInput) (*Farm, error) {
	name := strings.TrimSpace(in.Name)
	if name == "" {
		return nil, httpx.Validation("Vui lòng nhập tên trang trại", map[string]string{"name": "required"})
	}
	tag, err := s.db.Exec(ctx, `UPDATE farms SET name=$1 WHERE id=$2 AND version=$3 AND deleted_at IS NULL`,
		name, m.FarmID, in.Version)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		return nil, httpx.Conflict("VERSION_CONFLICT", "Dữ liệu đã được thay đổi ở nơi khác, vui lòng tải lại")
	}
	return s.Get(ctx, m)
}

// Catalog là các danh mục cấu hình của trang trại mà app cần khi khởi động.
type Catalog struct {
	GrowthStages      []CatalogItem `json:"growth_stage_templates"`
	ActivityTypes     []CatalogItem `json:"activity_types"`
	ProductCategories []CatalogItem `json:"product_categories"`
	HarvestGrades     []CatalogItem `json:"harvest_grades"`
	Units             []Unit        `json:"units"`
}

type CatalogItem struct {
	ID        uuid.UUID `json:"id"`
	Code      *string   `json:"code,omitempty"`
	Name      string    `json:"name"`
	SortOrder int       `json:"sort_order"`
}

type Unit struct {
	ID          uuid.UUID `json:"id"`
	Code        string    `json:"code"`
	Name        string    `json:"name"`
	Dimension   string    `json:"dimension"`
	ToCanonical *string   `json:"to_canonical"`
	System      bool      `json:"system"`
}

func (s *Service) Catalog(ctx context.Context, farmID uuid.UUID) (*Catalog, error) {
	var c Catalog
	var err error
	load := func(q string) ([]CatalogItem, error) {
		rows, err := s.db.Query(ctx, q, farmID)
		if err != nil {
			return nil, err
		}
		return pgx.CollectRows(rows, func(r pgx.CollectableRow) (CatalogItem, error) {
			var it CatalogItem
			err := r.Scan(&it.ID, &it.Code, &it.Name, &it.SortOrder)
			return it, err
		})
	}
	if c.GrowthStages, err = load(`SELECT id, code, name, sort_order FROM growth_stage_templates
		WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY sort_order`); err != nil {
		return nil, err
	}
	if c.ActivityTypes, err = load(`SELECT id, code, name, sort_order FROM activity_types
		WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY sort_order`); err != nil {
		return nil, err
	}
	if c.ProductCategories, err = load(`SELECT id, code, name, sort_order FROM product_categories
		WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY sort_order`); err != nil {
		return nil, err
	}
	if c.HarvestGrades, err = load(`SELECT id, NULL::text, name, sort_order FROM harvest_grades
		WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY sort_order`); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT id, code, name, dimension, to_canonical::text, farm_id IS NULL
		FROM units WHERE (farm_id IS NULL OR farm_id=$1) AND deleted_at IS NULL ORDER BY dimension, to_canonical NULLS LAST, code`, farmID)
	if err != nil {
		return nil, err
	}
	c.Units, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (Unit, error) {
		var u Unit
		err := r.Scan(&u.ID, &u.Code, &u.Name, &u.Dimension, &u.ToCanonical, &u.System)
		return u, err
	})
	if err != nil {
		return nil, err
	}
	return &c, nil
}
