package inventory

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Supplier là nhà cung cấp vật tư (đại lý phân thuốc), dùng cho phiếu nhập và sổ công nợ phải trả.
type Supplier struct {
	ID        uuid.UUID `json:"id"`
	Name      string    `json:"name"`
	Phone     *string   `json:"phone"`
	Address   *string   `json:"address"`
	Notes     *string   `json:"notes"`
	Version   int64     `json:"version"`
	UpdatedAt time.Time `json:"updated_at"`
}

type SupplierInput struct {
	ID      *uuid.UUID `json:"id"`
	Name    string     `json:"name"`
	Phone   *string    `json:"phone"`
	Address *string    `json:"address"`
	Notes   *string    `json:"notes"`
	Version int64      `json:"version"`
}

const supplierCols = `id, name, phone, address, notes, version, updated_at`

func scanSupplier(r pgx.Row) (Supplier, error) {
	var s Supplier
	err := r.Scan(&s.ID, &s.Name, &s.Phone, &s.Address, &s.Notes, &s.Version, &s.UpdatedAt)
	return s, err
}

func (s *Service) Suppliers(ctx context.Context, farmID uuid.UUID) ([]Supplier, error) {
	rows, err := s.db.Query(ctx, `SELECT `+supplierCols+` FROM suppliers WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY name`, farmID)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Supplier, error) { return scanSupplier(r) })
	if out == nil {
		out = []Supplier{}
	}
	return out, err
}

func (s *Service) GetSupplier(ctx context.Context, farmID, id uuid.UUID) (*Supplier, error) {
	sp, err := scanSupplier(s.db.QueryRow(ctx, `SELECT `+supplierCols+` FROM suppliers WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`, id, farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &sp, nil
}

func supplierName(in string) (string, error) {
	name := strings.Join(strings.Fields(in), " ")
	if name == "" {
		return "", httpx.Validation("Vui lòng nhập tên nhà cung cấp", map[string]string{"name": "required"})
	}
	return name, nil
}

// CreateSupplier tạo nhà cung cấp; trùng tên (không dấu, không phân biệt hoa thường) thì trả bản đã có.
func (s *Service) CreateSupplier(ctx context.Context, farmID uuid.UUID, in SupplierInput) (*Supplier, error) {
	name, err := supplierName(in.Name)
	if err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "suppliers", farmID, id)
		if err != nil || existed {
			return err
		}
		var dup uuid.UUID
		err = tx.QueryRow(ctx, `SELECT id FROM suppliers WHERE farm_id=$1 AND normalized_name=$2 AND deleted_at IS NULL`,
			farmID, NormalizeName(name)).Scan(&dup)
		if err == nil {
			id = dup
			return nil
		}
		if !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO suppliers (id, farm_id, name, normalized_name, phone, address, notes) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
			id, farmID, name, NormalizeName(name), dbutil.NZ(in.Phone), dbutil.NZ(in.Address), dbutil.NZ(in.Notes))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetSupplier(ctx, farmID, id)
}

func (s *Service) UpdateSupplier(ctx context.Context, farmID, id uuid.UUID, in SupplierInput) (*Supplier, error) {
	name, err := supplierName(in.Name)
	if err != nil {
		return nil, err
	}
	var taken bool
	if err := s.db.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM suppliers WHERE farm_id=$1 AND normalized_name=$2 AND id<>$3 AND deleted_at IS NULL)`,
		farmID, NormalizeName(name), id).Scan(&taken); err != nil {
		return nil, err
	}
	if taken {
		return nil, httpx.Validation("Đã có nhà cung cấp cùng tên", map[string]string{"name": "duplicate"})
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE suppliers SET name=$3, normalized_name=$4, phone=$5, address=$6, notes=$7
			WHERE id=$1 AND farm_id=$2 AND version=$8 AND deleted_at IS NULL`, id, farmID, name, NormalizeName(name),
			dbutil.NZ(in.Phone), dbutil.NZ(in.Address), dbutil.NZ(in.Notes), in.Version)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			if _, err := s.GetSupplier(ctx, farmID, id); err != nil {
				return err
			}
			return dbutil.ErrVersion
		}
		// Giữ tên trên phiếu nhập khớp với danh mục (phiếu cũ hiển thị tên mới).
		_, err = tx.Exec(ctx, `UPDATE purchases SET supplier_name=$3 WHERE farm_id=$1 AND supplier_id=$2`, farmID, id, name)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetSupplier(ctx, farmID, id)
}
