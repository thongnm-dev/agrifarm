package inventory

import (
	"context"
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

// Kho (Phase 2). Kho chung tạo sẵn cho mỗi trang trại; biến động có warehouse_id NULL thuộc kho chung.
// Kho có thể gắn với một vườn: vật tư dùng cho vườn đó được xuất từ kho của vườn.

var (
	ErrWarehouseNotEmpty = httpx.Conflict("WAREHOUSE_NOT_EMPTY", "Kho còn hàng. Hãy chuyển hết hàng sang kho khác trước khi ngừng dùng")
	ErrDefaultWarehouse  = httpx.Conflict("DEFAULT_WAREHOUSE", "Không ngừng dùng được kho chung")
	ErrInsufficientStock = httpx.NewError(422, "INSUFFICIENT_STOCK", "Kho xuất không đủ hàng để chuyển")
)

type Warehouse struct {
	ID          uuid.UUID  `json:"id"`
	Name        string     `json:"name"`
	OrchardID   *uuid.UUID `json:"orchard_id"`
	OrchardName *string    `json:"orchard_name"`
	IsDefault   bool       `json:"is_default"`
	Archived    bool       `json:"archived"`
	Version     int64      `json:"version"`
	UpdatedAt   time.Time  `json:"updated_at"`
}

type WarehouseInput struct {
	ID        *uuid.UUID `json:"id"`
	Name      string     `json:"name"`
	OrchardID *uuid.UUID `json:"orchard_id"`
	Archived  bool       `json:"archived"`
	Version   int64      `json:"version"`
}

const warehouseCols = `w.id, w.name, w.orchard_id, o.name, w.is_default, w.archived_at IS NOT NULL, w.version, w.updated_at`

func scanWarehouse(r pgx.Row) (Warehouse, error) {
	var w Warehouse
	err := r.Scan(&w.ID, &w.Name, &w.OrchardID, &w.OrchardName, &w.IsDefault, &w.Archived, &w.Version, &w.UpdatedAt)
	return w, err
}

// defaultWarehouse trả id kho chung, tạo nếu trang trại chưa có (trang trại tạo trước khi có tính năng kho).
func defaultWarehouse(ctx context.Context, tx pgx.Tx, farmID uuid.UUID) (uuid.UUID, error) {
	var id uuid.UUID
	err := tx.QueryRow(ctx, `SELECT id FROM warehouses WHERE farm_id=$1 AND is_default AND deleted_at IS NULL`, farmID).Scan(&id)
	if err == nil || !errors.Is(err, pgx.ErrNoRows) {
		return id, err
	}
	id = uuid.New()
	_, err = tx.Exec(ctx, `INSERT INTO warehouses (id, farm_id, name, is_default) VALUES ($1,$2,'Kho chung',true)
		ON CONFLICT (farm_id) WHERE is_default AND deleted_at IS NULL DO NOTHING`, id, farmID)
	if err != nil {
		return id, err
	}
	err = tx.QueryRow(ctx, `SELECT id FROM warehouses WHERE farm_id=$1 AND is_default AND deleted_at IS NULL`, farmID).Scan(&id)
	return id, err
}

// whFilter: điều kiện "biến động thuộc kho $n", hiểu NULL là kho chung.
func whFilter(n string) string {
	return `COALESCE(it.warehouse_id, (SELECT dw.id FROM warehouses dw WHERE dw.farm_id=it.farm_id AND dw.is_default AND dw.deleted_at IS NULL)) = ` + n
}

// checkWarehouse kiểm tra kho thuộc trang trại và còn dùng; nil = kho chung.
func checkWarehouse(ctx context.Context, q dbutil.Queryer, farmID uuid.UUID, id *uuid.UUID, field string) error {
	if id == nil {
		return nil
	}
	var ok bool
	if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM warehouses WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL AND archived_at IS NULL)`,
		*id, farmID).Scan(&ok); err != nil {
		return err
	}
	if !ok {
		return httpx.Validation("Kho không hợp lệ", map[string]string{field: "not_found"})
	}
	return nil
}

func (s *Service) Warehouses(ctx context.Context, farmID uuid.UUID) ([]Warehouse, error) {
	if err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		_, err := defaultWarehouse(ctx, tx, farmID)
		return err
	}); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT `+warehouseCols+` FROM warehouses w LEFT JOIN orchards o ON o.id=w.orchard_id
		WHERE w.farm_id=$1 AND w.deleted_at IS NULL ORDER BY w.is_default DESC, w.archived_at IS NOT NULL, w.name`, farmID)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Warehouse, error) { return scanWarehouse(r) })
	if out == nil {
		out = []Warehouse{}
	}
	return out, err
}

func (s *Service) GetWarehouse(ctx context.Context, farmID, id uuid.UUID) (*Warehouse, error) {
	w, err := scanWarehouse(s.db.QueryRow(ctx, `SELECT `+warehouseCols+` FROM warehouses w LEFT JOIN orchards o ON o.id=w.orchard_id
		WHERE w.id=$1 AND w.farm_id=$2 AND w.deleted_at IS NULL`, id, farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &w, nil
}

func (in *WarehouseInput) validate(ctx context.Context, q dbutil.Queryer, farmID uuid.UUID, self *uuid.UUID) error {
	in.Name = strings.Join(strings.Fields(in.Name), " ")
	if in.Name == "" {
		return httpx.Validation("Vui lòng nhập tên kho", map[string]string{"name": "required"})
	}
	if in.OrchardID == nil {
		return nil
	}
	if err := dbutil.EnsureInFarm(ctx, q, "orchards", farmID, *in.OrchardID, "orchard_id"); err != nil {
		return err
	}
	var taken bool
	if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM warehouses WHERE orchard_id=$1 AND deleted_at IS NULL AND ($2::uuid IS NULL OR id<>$2))`,
		*in.OrchardID, self).Scan(&taken); err != nil {
		return err
	}
	if taken {
		return httpx.Validation("Vườn này đã có kho", map[string]string{"orchard_id": "taken"})
	}
	return nil
}

func (s *Service) CreateWarehouse(ctx context.Context, farmID uuid.UUID, in WarehouseInput) (*Warehouse, error) {
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "warehouses", farmID, id)
		if err != nil || existed {
			return err
		}
		if err := in.validate(ctx, tx, farmID, nil); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO warehouses (id, farm_id, name, orchard_id) VALUES ($1,$2,$3,$4)`, id, farmID, in.Name, in.OrchardID)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetWarehouse(ctx, farmID, id)
}

// UpdateWarehouse đổi tên, gắn vườn hoặc ngừng dùng kho (chỉ khi kho đã hết hàng).
func (s *Service) UpdateWarehouse(ctx context.Context, farmID, id uuid.UUID, in WarehouseInput) (*Warehouse, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var isDefault, archived bool
		var version int64
		err := tx.QueryRow(ctx, `SELECT is_default, archived_at IS NOT NULL, version FROM warehouses
			WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`, id, farmID).Scan(&isDefault, &archived, &version)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if version != in.Version {
			return dbutil.ErrVersion
		}
		if err := in.validate(ctx, tx, farmID, &id); err != nil {
			return err
		}
		if in.Archived && !archived {
			if isDefault {
				return ErrDefaultWarehouse
			}
			var nonEmpty bool
			if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM inventory_transactions it WHERE it.farm_id=$1 AND it.warehouse_id=$2
				AND it.deleted_at IS NULL GROUP BY it.product_id HAVING sum(it.base_quantity) <> 0)`, farmID, id).Scan(&nonEmpty); err != nil {
				return err
			}
			if nonEmpty {
				return ErrWarehouseNotEmpty
			}
		}
		_, err = tx.Exec(ctx, `UPDATE warehouses SET name=$3, orchard_id=$4,
			archived_at = CASE WHEN $5 THEN COALESCE(archived_at, now()) ELSE NULL END WHERE id=$1 AND farm_id=$2`,
			id, farmID, in.Name, in.OrchardID, in.Archived)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetWarehouse(ctx, farmID, id)
}

// OrchardWarehouse: kho gắn với vườn (nil = kho chung). Dùng khi hoạt động xuất vật tư cho vườn.
func OrchardWarehouse(ctx context.Context, q dbutil.Queryer, orchardID *uuid.UUID) (*uuid.UUID, error) {
	if orchardID == nil {
		return nil, nil
	}
	var id uuid.UUID
	err := q.QueryRow(ctx, `SELECT id FROM warehouses WHERE orchard_id=$1 AND deleted_at IS NULL AND archived_at IS NULL`, *orchardID).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &id, nil
}

// warehouseQty: tồn của một sản phẩm trong một kho, tính tới ngày asOf (nil = hiện tại).
func warehouseQty(ctx context.Context, q dbutil.Queryer, farmID, productID, warehouseID uuid.UUID, asOf *string) (decimal.Decimal, error) {
	var qty decimal.Decimal
	err := q.QueryRow(ctx, `SELECT COALESCE(sum(it.base_quantity), 0) FROM inventory_transactions it
		WHERE it.farm_id=$1 AND it.product_id=$2 AND it.deleted_at IS NULL AND `+whFilter("$3")+`
		AND ($4::date IS NULL OR it.occurred_on <= $4::date)`, farmID, productID, warehouseID, asOf).Scan(&qty)
	return qty, err
}
