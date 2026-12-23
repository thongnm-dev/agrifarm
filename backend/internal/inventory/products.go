// Package inventory quản lý sản phẩm, đơn vị quy đổi, phiếu nhập, tồn kho và giá bình quân (ADR-017).
package inventory

import (
	"context"
	"errors"
	"strings"
	"time"
	"unicode"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"
	"golang.org/x/text/runes"
	"golang.org/x/text/transform"
	"golang.org/x/text/unicode/norm"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

// WithClock thay đồng hồ (dùng trong test); nil giữ nguyên.
func (s *Service) WithClock(now func() time.Time) *Service {
	if now != nil {
		s.now = now
	}
	return s
}

type Conversion struct {
	ID           uuid.UUID       `json:"id"`
	UnitID       uuid.UUID       `json:"unit_id"`
	UnitCode     string          `json:"unit_code"`
	UnitName     string          `json:"unit_name"`
	FactorToBase decimal.Decimal `json:"factor_to_base"`
}

type PesticideInfo struct {
	ActiveIngredient *string `json:"active_ingredient"`
	Formulation      *string `json:"formulation"`
	PHIDays          *int    `json:"phi_days"`
	RegistrationNo   *string `json:"registration_no"`
}

type Product struct {
	ID           uuid.UUID      `json:"id"`
	FarmID       uuid.UUID      `json:"farm_id"`
	CategoryID   uuid.UUID      `json:"category_id"`
	CategoryCode string         `json:"category_code"`
	CategoryName string         `json:"category_name"`
	Name         string         `json:"name"`
	BaseUnitID   uuid.UUID      `json:"base_unit_id"`
	BaseUnitCode string         `json:"base_unit_code"`
	Notes        *string        `json:"notes"`
	Archived     bool           `json:"archived"`
	Conversions  []Conversion   `json:"conversions"`
	Pesticide    *PesticideInfo `json:"pesticide"`
	// Tồn kho tính ra từ biến động; giá bình quân hiện tại; giá nhập gần nhất (theo đơn vị gốc).
	StockQty        decimal.Decimal  `json:"stock_qty"`
	AvgCost         decimal.Decimal  `json:"avg_cost"`
	StockValue      decimal.Decimal  `json:"stock_value"`
	LastReceiptCost *decimal.Decimal `json:"last_receipt_cost"`
	Version         int64            `json:"version"`
	UpdatedAt       time.Time        `json:"updated_at"`
}

// NormalizeName dùng để phát hiện sản phẩm trùng: bỏ dấu, chữ thường, gộp khoảng trắng.
func NormalizeName(s string) string {
	t := transform.Chain(norm.NFD, runes.Remove(runes.In(unicode.Mn)), norm.NFC)
	out, _, _ := transform.String(t, strings.ToLower(s))
	out = strings.ReplaceAll(out, "đ", "d")
	return strings.Join(strings.Fields(out), " ")
}

const productSelect = `SELECT p.id, p.farm_id, p.category_id, pc.code, pc.name, p.name, p.base_unit_id, u.code, p.notes,
	p.archived_at IS NOT NULL, pi.active_ingredient, pi.formulation, pi.phi_days, pi.registration_no, pi.product_id IS NOT NULL,
	p.version, p.updated_at
	FROM products p
	JOIN product_categories pc ON pc.id = p.category_id
	JOIN units u ON u.id = p.base_unit_id
	LEFT JOIN pesticide_infos pi ON pi.product_id = p.id AND pi.deleted_at IS NULL`

func scanProduct(r pgx.Row) (Product, error) {
	var p Product
	var pi PesticideInfo
	var hasPI bool
	err := r.Scan(&p.ID, &p.FarmID, &p.CategoryID, &p.CategoryCode, &p.CategoryName, &p.Name, &p.BaseUnitID, &p.BaseUnitCode,
		&p.Notes, &p.Archived, &pi.ActiveIngredient, &pi.Formulation, &pi.PHIDays, &pi.RegistrationNo, &hasPI, &p.Version, &p.UpdatedAt)
	if hasPI {
		p.Pesticide = &pi
	}
	p.Conversions = []Conversion{}
	return p, err
}

func (s *Service) ListProducts(ctx context.Context, farmID uuid.UUID, includeArchived bool) ([]Product, error) {
	q := productSelect + ` WHERE p.farm_id=$1 AND p.deleted_at IS NULL AND p.merged_into_id IS NULL`
	if !includeArchived {
		q += ` AND p.archived_at IS NULL`
	}
	rows, err := s.db.Query(ctx, q+` ORDER BY pc.sort_order, p.name`, farmID)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Product, error) { return scanProduct(r) })
	if err != nil {
		return nil, err
	}
	if err := s.attach(ctx, farmID, items); err != nil {
		return nil, err
	}
	return items, nil
}

func (s *Service) GetProduct(ctx context.Context, farmID, id uuid.UUID) (*Product, error) {
	p, err := scanProduct(s.db.QueryRow(ctx, productSelect+` WHERE p.farm_id=$1 AND p.id=$2 AND p.deleted_at IS NULL`, farmID, id))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	items := []Product{p}
	if err := s.attach(ctx, farmID, items); err != nil {
		return nil, err
	}
	return &items[0], nil
}

// attach nạp quy đổi đơn vị, tồn kho và giá cho danh sách sản phẩm.
func (s *Service) attach(ctx context.Context, farmID uuid.UUID, items []Product) error {
	if len(items) == 0 {
		return nil
	}
	idx := map[uuid.UUID]int{}
	ids := make([]uuid.UUID, len(items))
	for i, p := range items {
		idx[p.ID] = i
		ids[i] = p.ID
	}
	rows, err := s.db.Query(ctx, `SELECT c.product_id, c.id, c.unit_id, u.code, u.name, c.factor_to_base
		FROM unit_conversions c JOIN units u ON u.id = c.unit_id
		WHERE c.farm_id=$1 AND c.product_id = ANY($2) AND c.deleted_at IS NULL ORDER BY c.factor_to_base`, farmID, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var pid uuid.UUID
		var c Conversion
		if err := rows.Scan(&pid, &c.ID, &c.UnitID, &c.UnitCode, &c.UnitName, &c.FactorToBase); err != nil {
			rows.Close()
			return err
		}
		items[idx[pid]].Conversions = append(items[idx[pid]].Conversions, c)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	stock, err := s.stockByProduct(ctx, farmID, ids)
	if err != nil {
		return err
	}
	for pid, r := range stock {
		p := &items[idx[pid]]
		p.StockQty, p.AvgCost, p.StockValue = r.Qty, r.AvgCost, r.Value
	}
	rows, err = s.db.Query(ctx, `SELECT DISTINCT ON (product_id) product_id, unit_cost FROM inventory_transactions
		WHERE farm_id=$1 AND product_id = ANY($2) AND txn_type IN ('RECEIPT','OPENING') AND deleted_at IS NULL
		ORDER BY product_id, occurred_on DESC, created_at DESC`, farmID, ids)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var pid uuid.UUID
		var c *decimal.Decimal
		if err := rows.Scan(&pid, &c); err != nil {
			return err
		}
		items[idx[pid]].LastReceiptCost = c
	}
	return rows.Err()
}

// stockByProduct tính tồn và giá bình quân hiện tại bằng cách phát lại biến động.
func (s *Service) stockByProduct(ctx context.Context, farmID uuid.UUID, ids []uuid.UUID) (map[uuid.UUID]Result, error) {
	rows, err := s.db.Query(ctx, `SELECT it.product_id, it.id, it.txn_type, it.base_quantity, it.unit_cost, it.amount_vnd
		FROM inventory_transactions it
		WHERE it.farm_id=$1 AND it.product_id = ANY($2) AND it.deleted_at IS NULL AND it.txn_type <> 'TRANSFER'
		ORDER BY it.product_id, it.occurred_on,
		CASE it.txn_type WHEN 'OPENING' THEN 0 WHEN 'RECEIPT' THEN 1 WHEN 'ADJUSTMENT' THEN 2 ELSE 3 END, it.created_at, it.id`, farmID, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	byProduct := map[uuid.UUID][]Movement{}
	for rows.Next() {
		var pid uuid.UUID
		var m Movement
		if err := rows.Scan(&pid, &m.ID, &m.Type, &m.Qty, &m.UnitCost, &m.Amount); err != nil {
			return nil, err
		}
		// Giá đã lưu là giá đúng sau lần tính lại gần nhất; khóa để Recost không đổi.
		m.Locked = m.UnitCost != nil
		byProduct[pid] = append(byProduct[pid], m)
	}
	out := map[uuid.UUID]Result{}
	for pid, moves := range byProduct {
		out[pid] = Recost(moves)
	}
	return out, rows.Err()
}

type ConversionInput struct {
	UnitID       uuid.UUID `json:"unit_id"`
	FactorToBase string    `json:"factor_to_base"`
}

type ProductInput struct {
	ID         *uuid.UUID `json:"id"`
	CategoryID uuid.UUID  `json:"category_id"`
	Name       string     `json:"name"`
	BaseUnitID *uuid.UUID `json:"base_unit_id"`
	// Khi sửa: notes, archived, conversions và pesticide.registration_no không gửi lên thì giữ nguyên giá trị cũ
	// (app không hiện các trường này nên không được xóa mất).
	Notes       *string           `json:"notes"`
	Archived    *bool             `json:"archived"`
	Conversions []ConversionInput `json:"conversions"`
	Pesticide   *PesticideInfo    `json:"pesticide"`
	Version     int64             `json:"version"`
}

func (in *ProductInput) validate() error {
	in.Name = strings.TrimSpace(in.Name)
	d := map[string]string{}
	if in.Name == "" {
		d["name"] = "required"
	}
	for i, c := range in.Conversions {
		if _, ok := dbutil.ParsePositive(c.FactorToBase); !ok {
			d["conversions."+itoa(i)+".factor_to_base"] = "invalid_number"
		}
	}
	if in.Pesticide != nil && in.Pesticide.PHIDays != nil && *in.Pesticide.PHIDays < 0 {
		d["pesticide.phi_days"] = "negative"
	}
	if len(d) > 0 {
		return httpx.Validation("Thông tin sản phẩm chưa hợp lệ", d)
	}
	return nil
}

func itoa(i int) string { return decimal.NewFromInt(int64(i)).String() }

// CreateProduct tạo sản phẩm. Có thể tạo khi offline; sản phẩm trùng tên được gộp sau (Phase 1b).
func (s *Service) CreateProduct(ctx context.Context, farmID uuid.UUID, in ProductInput) (*Product, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var catCode string
		if err := tx.QueryRow(ctx, `SELECT code FROM product_categories WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
			in.CategoryID, farmID).Scan(&catCode); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.Validation("Nhóm sản phẩm không hợp lệ", map[string]string{"category_id": "not_found"})
			}
			return err
		}
		existed, err := dbutil.ClaimID(ctx, tx, "products", farmID, id)
		if err != nil || existed {
			return err
		}
		baseUnit, err := s.resolveBaseUnit(ctx, tx, farmID, in, catCode)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO products (id, farm_id, category_id, name, normalized_name, base_unit_id, notes)
			VALUES ($1,$2,$3,$4,$5,$6,$7)`, id, farmID, in.CategoryID, in.Name, NormalizeName(in.Name), baseUnit, dbutil.NZ(in.Notes)); err != nil {
			return err
		}
		return s.saveChildren(ctx, tx, farmID, id, baseUnit, in)
	})
	if err != nil {
		return nil, err
	}
	return s.GetProduct(ctx, farmID, id)
}

func (s *Service) resolveBaseUnit(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, in ProductInput, catCode string) (uuid.UUID, error) {
	if in.BaseUnitID != nil {
		var ok bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM units WHERE id=$1 AND (farm_id IS NULL OR farm_id=$2)
			AND deleted_at IS NULL AND dimension <> 'LABOR')`, *in.BaseUnitID, farmID).Scan(&ok); err != nil {
			return uuid.Nil, err
		}
		if !ok {
			return uuid.Nil, httpx.Validation("Đơn vị gốc không hợp lệ", map[string]string{"base_unit_id": "not_found"})
		}
		return *in.BaseUnitID, nil
	}
	formulation := ""
	if in.Pesticide != nil && in.Pesticide.Formulation != nil {
		formulation = *in.Pesticide.Formulation
	}
	return systemUnitIDs[SuggestBaseUnit(catCode, formulation)], nil
}

func (s *Service) saveChildren(ctx context.Context, tx pgx.Tx, farmID, productID, baseUnit uuid.UUID, in ProductInput) error {
	if in.Conversions != nil {
		if _, err := tx.Exec(ctx, `UPDATE unit_conversions SET deleted_at=now() WHERE product_id=$1 AND deleted_at IS NULL`, productID); err != nil {
			return err
		}
	}
	for i, c := range in.Conversions {
		if c.UnitID == baseUnit {
			return httpx.Validation("Không cần quy đổi đơn vị gốc", map[string]string{"conversions." + itoa(i) + ".unit_id": "is_base_unit"})
		}
		var ok bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM units WHERE id=$1 AND (farm_id IS NULL OR farm_id=$2) AND deleted_at IS NULL)`,
			c.UnitID, farmID).Scan(&ok); err != nil {
			return err
		}
		if !ok {
			return httpx.Validation("Đơn vị quy đổi không hợp lệ", map[string]string{"conversions." + itoa(i) + ".unit_id": "not_found"})
		}
		if _, err := tx.Exec(ctx, `INSERT INTO unit_conversions (id, farm_id, product_id, unit_id, factor_to_base)
			VALUES ($1,$2,$3,$4,$5::numeric)
			ON CONFLICT (product_id, unit_id) DO UPDATE SET factor_to_base=EXCLUDED.factor_to_base, deleted_at=NULL`,
			uuid.New(), farmID, productID, c.UnitID, strings.TrimSpace(c.FactorToBase)); err != nil {
			return err
		}
	}
	if in.Pesticide == nil {
		_, err := tx.Exec(ctx, `UPDATE pesticide_infos SET deleted_at=now() WHERE product_id=$1 AND deleted_at IS NULL`, productID)
		return err
	}
	pi := in.Pesticide
	var formulation *string
	if f := dbutil.NZ(pi.Formulation); f != nil {
		up := strings.ToUpper(*f)
		formulation = &up
	}
	_, err := tx.Exec(ctx, `INSERT INTO pesticide_infos (product_id, farm_id, active_ingredient, formulation, phi_days, registration_no)
		VALUES ($1,$2,$3,$4,$5,$6)
		ON CONFLICT (product_id) DO UPDATE SET active_ingredient=EXCLUDED.active_ingredient, formulation=EXCLUDED.formulation,
		phi_days=EXCLUDED.phi_days, registration_no=CASE WHEN $7 THEN EXCLUDED.registration_no ELSE pesticide_infos.registration_no END, deleted_at=NULL`,
		productID, farmID, dbutil.NZ(pi.ActiveIngredient), formulation, pi.PHIDays, dbutil.NZ(pi.RegistrationNo), pi.RegistrationNo != nil)
	return err
}

// UpdateProduct sửa sản phẩm. Không đổi được đơn vị gốc khi đã có biến động kho.
func (s *Service) UpdateProduct(ctx context.Context, farmID, id uuid.UUID, in ProductInput) (*Product, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var curBase uuid.UUID
		var version int64
		err := tx.QueryRow(ctx, `SELECT base_unit_id, version FROM products WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&curBase, &version)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if version != in.Version {
			return dbutil.ErrVersion
		}
		if err := dbutil.EnsureInFarm(ctx, tx, "product_categories", farmID, in.CategoryID, "category_id"); err != nil {
			return err
		}
		base := curBase
		if in.BaseUnitID != nil && *in.BaseUnitID != curBase {
			var used bool
			if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM inventory_transactions WHERE product_id=$1 AND deleted_at IS NULL)
				OR EXISTS(SELECT 1 FROM activity_products WHERE product_id=$1 AND deleted_at IS NULL)`, id).Scan(&used); err != nil {
				return err
			}
			if used {
				return httpx.Conflict("BASE_UNIT_LOCKED", "Sản phẩm đã có biến động kho, không đổi được đơn vị gốc")
			}
			base = *in.BaseUnitID
		}
		if _, err := tx.Exec(ctx, `UPDATE products SET category_id=$3, name=$4, normalized_name=$5, base_unit_id=$6,
			notes=CASE WHEN $7 THEN $8 ELSE notes END,
			archived_at=CASE WHEN $9::boolean IS NULL THEN archived_at WHEN $9 THEN COALESCE(archived_at, now()) END
			WHERE id=$1 AND farm_id=$2`, id, farmID, in.CategoryID, in.Name, NormalizeName(in.Name), base,
			in.Notes != nil, dbutil.NZ(in.Notes), in.Archived); err != nil {
			return err
		}
		return s.saveChildren(ctx, tx, farmID, id, base, in)
	})
	if err != nil {
		return nil, err
	}
	return s.GetProduct(ctx, farmID, id)
}
