// Package sales quản lý người mua, phiếu bán và thanh toán (WF-23). Phiếu bán đã xác nhận là
// nguồn doanh thu duy nhất cho lần bán đó (ADR-017 quy tắc 5).
package sales

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/inventory"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrAmountMismatch = httpx.NewError(422, "AMOUNT_MISMATCH", "Thành tiền không khớp với số lượng × đơn giá")
	ErrHasPayments    = httpx.Conflict("HAS_PAYMENTS", "Phiếu bán đã có thanh toán. Hãy xóa các khoản thanh toán trước khi hủy")
	ErrSaleCancelled  = httpx.Conflict("SALE_CANCELLED", "Phiếu bán đã hủy")
	ErrOverpaid       = httpx.NewError(422, "OVERPAID", "Tổng thanh toán vượt quá giá trị phiếu bán")
)

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

// ---------------------------------------------------------------------------
// Người mua
// ---------------------------------------------------------------------------

type Buyer struct {
	ID        uuid.UUID `json:"id"`
	Name      string    `json:"name"`
	Phone     *string   `json:"phone"`
	Notes     *string   `json:"notes"`
	Version   int64     `json:"version"`
	UpdatedAt time.Time `json:"updated_at"`
}

type BuyerInput struct {
	ID      *uuid.UUID `json:"id"`
	Name    string     `json:"name"`
	Phone   *string    `json:"phone"`
	Notes   *string    `json:"notes"`
	Version int64      `json:"version"`
}

func (s *Service) Buyers(ctx context.Context, farmID uuid.UUID) ([]Buyer, error) {
	rows, err := s.db.Query(ctx, `SELECT id, name, phone, notes, version, updated_at FROM buyers
		WHERE farm_id=$1 AND deleted_at IS NULL AND merged_into_id IS NULL ORDER BY name`, farmID)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Buyer, error) {
		var b Buyer
		err := r.Scan(&b.ID, &b.Name, &b.Phone, &b.Notes, &b.Version, &b.UpdatedAt)
		return b, err
	})
	if out == nil {
		out = []Buyer{}
	}
	return out, err
}

func (s *Service) getBuyer(ctx context.Context, farmID, id uuid.UUID) (*Buyer, error) {
	var b Buyer
	err := s.db.QueryRow(ctx, `SELECT id, name, phone, notes, version, updated_at FROM buyers WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
		id, farmID).Scan(&b.ID, &b.Name, &b.Phone, &b.Notes, &b.Version, &b.UpdatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	return &b, err
}

// CreateBuyer tạo người mua; trùng tên (không dấu, không phân biệt hoa thường) thì trả người mua đã có.
func (s *Service) CreateBuyer(ctx context.Context, farmID uuid.UUID, in BuyerInput) (*Buyer, error) {
	name := strings.Join(strings.Fields(in.Name), " ")
	if name == "" {
		return nil, httpx.Validation("Vui lòng nhập tên người mua", map[string]string{"name": "required"})
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "buyers", farmID, id)
		if err != nil || existed {
			return err
		}
		var dup uuid.UUID
		err = tx.QueryRow(ctx, `SELECT id FROM buyers WHERE farm_id=$1 AND normalized_name=$2 AND deleted_at IS NULL`,
			farmID, inventory.NormalizeName(name)).Scan(&dup)
		if err == nil {
			id = dup
			return nil
		}
		if !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO buyers (id, farm_id, name, normalized_name, phone, notes) VALUES ($1,$2,$3,$4,$5,$6)`,
			id, farmID, name, inventory.NormalizeName(name), dbutil.NZ(in.Phone), dbutil.NZ(in.Notes))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.getBuyer(ctx, farmID, id)
}

func (s *Service) UpdateBuyer(ctx context.Context, farmID, id uuid.UUID, in BuyerInput) (*Buyer, error) {
	name := strings.Join(strings.Fields(in.Name), " ")
	if name == "" {
		return nil, httpx.Validation("Vui lòng nhập tên người mua", map[string]string{"name": "required"})
	}
	var taken bool
	if err := s.db.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM buyers WHERE farm_id=$1 AND normalized_name=$2 AND id<>$3 AND deleted_at IS NULL)`,
		farmID, inventory.NormalizeName(name), id).Scan(&taken); err != nil {
		return nil, err
	}
	if taken {
		return nil, httpx.Validation("Đã có người mua cùng tên", map[string]string{"name": "duplicate"})
	}
	tag, err := s.db.Exec(ctx, `UPDATE buyers SET name=$3, normalized_name=$4, phone=$5, notes=$6 WHERE id=$1 AND farm_id=$2
		AND version=$7 AND deleted_at IS NULL`, id, farmID, name, inventory.NormalizeName(name), dbutil.NZ(in.Phone), dbutil.NZ(in.Notes), in.Version)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		if _, err := s.getBuyer(ctx, farmID, id); err != nil {
			return nil, err
		}
		return nil, dbutil.ErrVersion
	}
	return s.getBuyer(ctx, farmID, id)
}

// ---------------------------------------------------------------------------
// Phiếu bán
// ---------------------------------------------------------------------------

type Item struct {
	ID           uuid.UUID        `json:"id"`
	GradeID      *uuid.UUID       `json:"grade_id"`
	GradeName    *string          `json:"grade_name"`
	WeightKg     *decimal.Decimal `json:"weight_kg"`
	UnitPriceVND *decimal.Decimal `json:"unit_price_vnd"`
	AmountVND    decimal.Decimal  `json:"amount_vnd"`
}

type Payment struct {
	ID        uuid.UUID       `json:"id"`
	PaidOn    string          `json:"paid_on"`
	AmountVND decimal.Decimal `json:"amount_vnd"`
	IsDeposit bool            `json:"is_deposit"`
	Method    *string         `json:"method"`
	Notes     *string         `json:"notes"`
}

type HarvestRef struct {
	ID          uuid.UUID       `json:"id"`
	HarvestedOn string          `json:"harvested_on"`
	OrchardName string          `json:"orchard_name"`
	TotalKg     decimal.Decimal `json:"total_kg"`
	Status      string          `json:"status"`
}

type Sale struct {
	ID           uuid.UUID       `json:"id"`
	FarmID       uuid.UUID       `json:"farm_id"`
	BuyerID      *uuid.UUID      `json:"buyer_id"`
	BuyerName    *string         `json:"buyer_name"`
	OrchardID    *uuid.UUID      `json:"orchard_id"`
	OrchardName  *string         `json:"orchard_name"`
	CropCycleID  *uuid.UUID      `json:"crop_cycle_id"`
	SoldOn       string          `json:"sold_on"`
	SaleType     string          `json:"sale_type"`
	Status       string          `json:"status"`
	TotalVND     decimal.Decimal `json:"total_vnd"`
	PaidVND      decimal.Decimal `json:"paid_vnd"`
	RemainingVND decimal.Decimal `json:"remaining_vnd"`
	TotalKg      decimal.Decimal `json:"total_kg"`
	Notes        *string         `json:"notes"`
	CancelReason *string         `json:"cancel_reason"`
	Items        []Item          `json:"items"`
	Payments     []Payment       `json:"payments"`
	Harvests     []HarvestRef    `json:"harvests"`
	Version      int64           `json:"version"`
	CreatedAt    time.Time       `json:"created_at"`
	UpdatedAt    time.Time       `json:"updated_at"`
}

type ItemInput struct {
	GradeID      *uuid.UUID `json:"grade_id"`
	WeightKg     string     `json:"weight_kg"`
	UnitPriceVND string     `json:"unit_price_vnd"`
	AmountVND    *string    `json:"amount_vnd"` // thành tiền app đã hiển thị; server kiểm tra lại (ADR-014)
}

type Input struct {
	ID         *uuid.UUID     `json:"id"`
	BuyerID    *uuid.UUID     `json:"buyer_id"`
	OrchardID  *uuid.UUID     `json:"orchard_id"`
	SoldOn     string         `json:"sold_on"`
	SaleType   string         `json:"sale_type"`
	Items      []ItemInput    `json:"items"`
	TotalVND   *string        `json:"total_vnd"` // bao vườn: tổng giá trị trọn gói
	HarvestIDs []uuid.UUID    `json:"harvest_ids"`
	Notes      *string        `json:"notes"`
	Confirm    bool           `json:"confirm"`
	Version    int64          `json:"version"`
	Payments   []PaymentInput `json:"payments"` // tiền cọc ghi cùng lúc tạo phiếu (tùy chọn)
}

type parsedItem struct {
	grade  *uuid.UUID
	weight *decimal.Decimal
	price  *decimal.Decimal
	amount decimal.Decimal
}

func (in *Input) validate() ([]parsedItem, decimal.Decimal, error) {
	d := map[string]string{}
	in.SaleType = strings.ToUpper(strings.TrimSpace(in.SaleType))
	if in.SaleType == "" {
		in.SaleType = "BY_WEIGHT"
	}
	if in.SaleType != "BY_WEIGHT" && in.SaleType != "LUMP_SUM" {
		d["sale_type"] = "invalid"
	}
	if !dbutil.ValidDate(in.SoldOn) {
		d["sold_on"] = "invalid_date"
	}
	var items []parsedItem
	total := decimal.Zero
	mismatch := false
	for i, it := range in.Items {
		k := "items." + dbutil.Itoa(i)
		var p parsedItem
		p.grade = it.GradeID
		if strings.TrimSpace(it.WeightKg) != "" {
			w, ok := dbutil.ParsePositive(it.WeightKg)
			if !ok {
				d[k+".weight_kg"] = "invalid_number"
			}
			w = w.Round(3)
			p.weight = &w
		}
		if in.SaleType == "BY_WEIGHT" {
			if p.weight == nil {
				d[k+".weight_kg"] = "required"
			}
			price, ok := dbutil.ParsePositive(it.UnitPriceVND)
			if !ok {
				d[k+".unit_price_vnd"] = "invalid_number"
			}
			price = price.Round(4)
			p.price = &price
			if p.weight != nil {
				p.amount = dbutil.RoundVND(p.weight.Mul(price))
			}
			if it.AmountVND != nil {
				if v, err := decimal.NewFromString(strings.TrimSpace(*it.AmountVND)); err != nil || !v.Equal(p.amount) {
					mismatch = true
				}
			}
			total = total.Add(p.amount)
		}
		items = append(items, p)
	}
	if in.SaleType == "BY_WEIGHT" && len(in.Items) == 0 && in.Confirm {
		d["items"] = "required"
	}
	if in.SaleType == "LUMP_SUM" {
		if in.TotalVND == nil {
			if in.Confirm {
				d["total_vnd"] = "required"
			}
		} else if v, ok := dbutil.ParsePositive(*in.TotalVND); !ok {
			d["total_vnd"] = "invalid_number"
		} else {
			total = dbutil.RoundVND(v)
		}
	}
	for i, p := range in.Payments {
		if msg := p.validate(); msg != nil {
			for k, v := range msg {
				d["payments."+dbutil.Itoa(i)+"."+k] = v
			}
		}
	}
	if len(d) > 0 {
		return nil, total, httpx.Validation("Thông tin phiếu bán chưa hợp lệ", d)
	}
	if mismatch {
		return nil, total, ErrAmountMismatch
	}
	return items, total, nil
}

func (s *Service) checkRefs(ctx context.Context, tx pgx.Tx, farmID, saleID uuid.UUID, in Input) error {
	if in.BuyerID != nil {
		if err := dbutil.EnsureInFarm(ctx, tx, "buyers", farmID, *in.BuyerID, "buyer_id"); err != nil {
			return err
		}
	}
	if in.OrchardID != nil {
		if err := dbutil.EnsureInFarm(ctx, tx, "orchards", farmID, *in.OrchardID, "orchard_id"); err != nil {
			return err
		}
	}
	for i, it := range in.Items {
		if it.GradeID != nil {
			if err := dbutil.EnsureInFarm(ctx, tx, "harvest_grades", farmID, *it.GradeID, "items."+dbutil.Itoa(i)+".grade_id"); err != nil {
				return err
			}
		}
	}
	for i, h := range in.HarvestIDs {
		var sale *uuid.UUID
		var status string
		err := tx.QueryRow(ctx, `SELECT sale_id, status FROM harvests WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			h, farmID).Scan(&sale, &status)
		if errors.Is(err, pgx.ErrNoRows) || status == "CANCELLED" {
			return httpx.Validation("Phiếu thu hoạch không hợp lệ", map[string]string{"harvest_ids." + dbutil.Itoa(i): "not_found"})
		}
		if err != nil {
			return err
		}
		if sale != nil && *sale != saleID {
			return httpx.Validation("Phiếu thu hoạch đã thuộc phiếu bán khác", map[string]string{"harvest_ids." + dbutil.Itoa(i): "already_sold"})
		}
	}
	return nil
}

func (s *Service) writeChildren(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID, in Input, items []parsedItem) error {
	if _, err := tx.Exec(ctx, `UPDATE sale_items SET deleted_at=now() WHERE sale_id=$1 AND deleted_at IS NULL`, id); err != nil {
		return err
	}
	for i, it := range items {
		if _, err := tx.Exec(ctx, `INSERT INTO sale_items (id, farm_id, sale_id, grade_id, weight_kg, unit_price_vnd, amount_vnd, position)
			VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`, uuid.New(), farmID, id, it.grade, it.weight, it.price, it.amount, i); err != nil {
			return err
		}
	}
	if _, err := tx.Exec(ctx, `UPDATE harvests SET sale_id=NULL WHERE sale_id=$1 AND NOT (id = ANY($2))`, id, in.HarvestIDs); err != nil {
		return err
	}
	if len(in.HarvestIDs) > 0 {
		if _, err := tx.Exec(ctx, `UPDATE harvests SET sale_id=$1 WHERE id = ANY($2) AND farm_id=$3 AND sale_id IS DISTINCT FROM $1`,
			id, in.HarvestIDs, farmID); err != nil {
			return err
		}
	}
	return nil
}

// Save tạo phiếu bán (nháp hoặc xác nhận ngay), kèm tiền cọc nếu có.
func (s *Service) Save(ctx context.Context, farmID, userID uuid.UUID, in Input) (*Sale, error) {
	items, total, err := in.validate()
	if err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "sales", farmID, id)
		if err != nil || existed {
			return err
		}
		if err := s.checkRefs(ctx, tx, farmID, id, in); err != nil {
			return err
		}
		cycle, err := s.cycle(ctx, tx, in)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO sales (id, farm_id, buyer_id, orchard_id, crop_cycle_id, sold_on, sale_type, total_vnd, notes, created_by)
			VALUES ($1,$2,$3,$4,$5,$6::date,$7,$8,$9,$10)`, id, farmID, in.BuyerID, in.OrchardID, cycle, in.SoldOn, in.SaleType, total,
			dbutil.NZ(in.Notes), userID); err != nil {
			return err
		}
		if err := s.writeChildren(ctx, tx, farmID, id, in, items); err != nil {
			return err
		}
		for _, p := range in.Payments {
			if err := s.addPayment(ctx, tx, farmID, id, p); err != nil {
				return err
			}
		}
		if in.Confirm {
			return s.confirm(ctx, tx, farmID, id)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

func (s *Service) cycle(ctx context.Context, tx pgx.Tx, in Input) (*uuid.UUID, error) {
	if in.OrchardID == nil {
		return nil, nil
	}
	return dbutil.CycleAt(ctx, tx, *in.OrchardID, in.SoldOn)
}

// Update sửa phiếu bán nháp.
func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in Input) (*Sale, error) {
	in.Payments = nil // thanh toán ghi qua endpoint riêng khi sửa
	items, total, err := in.validate()
	if err != nil {
		return nil, err
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var version int64
		err := tx.QueryRow(ctx, `SELECT status, version FROM sales WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status, &version)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status != "DRAFT" {
			return dbutil.ErrNotDraft
		}
		if version != in.Version {
			return dbutil.ErrVersion
		}
		if err := s.checkRefs(ctx, tx, farmID, id, in); err != nil {
			return err
		}
		cycle, err := s.cycle(ctx, tx, in)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE sales SET buyer_id=$3, orchard_id=$4, crop_cycle_id=$5, sold_on=$6::date, sale_type=$7, total_vnd=$8,
			notes=$9 WHERE id=$1 AND farm_id=$2`, id, farmID, in.BuyerID, in.OrchardID, cycle, in.SoldOn, in.SaleType, total, dbutil.NZ(in.Notes)); err != nil {
			return err
		}
		if err := s.writeChildren(ctx, tx, farmID, id, in, items); err != nil {
			return err
		}
		if in.Confirm {
			return s.confirm(ctx, tx, farmID, id)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

func (s *Service) Confirm(ctx context.Context, farmID, id uuid.UUID) (*Sale, error) {
	if err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error { return s.confirm(ctx, tx, farmID, id) }); err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// confirm chốt phiếu bán và ghi một khoản doanh thu (ADR-017 quy tắc 5).
func (s *Service) confirm(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID) error {
	var orchard, cycle *uuid.UUID
	var on, saleType string
	var total decimal.Decimal
	err := tx.QueryRow(ctx, `UPDATE sales SET status='CONFIRMED', confirmed_at=now() WHERE id=$1 AND farm_id=$2 AND status='DRAFT'
		AND deleted_at IS NULL RETURNING orchard_id, crop_cycle_id, sold_on::text, sale_type, total_vnd`, id, farmID).
		Scan(&orchard, &cycle, &on, &saleType, &total)
	if errors.Is(err, pgx.ErrNoRows) {
		return dbutil.ErrNotDraft
	}
	if err != nil {
		return err
	}
	if !total.IsPositive() {
		return httpx.Validation("Phiếu bán chưa có giá trị", map[string]string{"total_vnd": "required"})
	}
	if orchard != nil {
		if _, err := dbutil.CycleAt(ctx, tx, *orchard, on); err != nil {
			return err
		}
	}
	var paid decimal.Decimal
	if err := tx.QueryRow(ctx, `SELECT COALESCE(sum(amount_vnd),0) FROM payments WHERE sale_id=$1 AND deleted_at IS NULL`, id).Scan(&paid); err != nil {
		return err
	}
	if paid.GreaterThan(total) {
		return ErrOverpaid
	}
	desc := "Bán sầu riêng"
	if saleType == "LUMP_SUM" {
		desc = "Bán sầu riêng (bao vườn)"
	}
	_, err = tx.Exec(ctx, `INSERT INTO financial_transactions (id, farm_id, kind, category, orchard_id, crop_cycle_id, occurred_on,
		amount_vnd, status, description, source_type, source_id) VALUES ($1,$2,'REVENUE','SALE',$3,$4,$5::date,$6,'CONFIRMED',$7,'sale',$8)`,
		uuid.New(), farmID, orchard, cycle, on, total, desc, id)
	return err
}

type CancelInput struct {
	Reason string `json:"reason"`
}

// Cancel hủy phiếu bán: hủy khoản doanh thu và trả các lần thu hoạch về trạng thái chưa bán.
func (s *Service) Cancel(ctx context.Context, farmID, id uuid.UUID, in CancelInput) (*Sale, error) {
	reason := strings.TrimSpace(in.Reason)
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status, on string
		var orchard *uuid.UUID
		err := tx.QueryRow(ctx, `SELECT status, orchard_id, sold_on::text FROM sales WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status, &orchard, &on)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status == "CANCELLED" {
			return nil
		}
		var hasPay bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM payments WHERE sale_id=$1 AND deleted_at IS NULL)`, id).Scan(&hasPay); err != nil {
			return err
		}
		if hasPay {
			return ErrHasPayments
		}
		if status == "CONFIRMED" {
			if reason == "" {
				return httpx.Validation("Vui lòng nhập lý do hủy", map[string]string{"reason": "required"})
			}
			if orchard != nil {
				if _, err := dbutil.CycleAt(ctx, tx, *orchard, on); err != nil {
					return err
				}
			}
		}
		if _, err := tx.Exec(ctx, `UPDATE sales SET status='CANCELLED', cancel_reason=$2 WHERE id=$1`, id, dbutil.NZ(&reason)); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE harvests SET sale_id=NULL WHERE sale_id=$1`, id); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `UPDATE financial_transactions SET status='CANCELLED', cancel_reason=$2 WHERE source_type='sale' AND source_id=$1`,
			id, dbutil.NZ(&reason))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// ---------------------------------------------------------------------------
// Thanh toán
// ---------------------------------------------------------------------------

type PaymentInput struct {
	ID        *uuid.UUID `json:"id"`
	PaidOn    string     `json:"paid_on"`
	AmountVND string     `json:"amount_vnd"`
	IsDeposit bool       `json:"is_deposit"`
	Method    *string    `json:"method"`
	Notes     *string    `json:"notes"`
}

func (p *PaymentInput) validate() map[string]string {
	d := map[string]string{}
	if !dbutil.ValidDate(p.PaidOn) {
		d["paid_on"] = "invalid_date"
	}
	if _, ok := dbutil.ParsePositive(p.AmountVND); !ok {
		d["amount_vnd"] = "invalid_number"
	}
	if len(d) == 0 {
		return nil
	}
	return d
}

func (s *Service) addPayment(ctx context.Context, tx pgx.Tx, farmID, saleID uuid.UUID, p PaymentInput) error {
	id := uuid.New()
	if p.ID != nil {
		id = *p.ID
	}
	existed, err := dbutil.ClaimID(ctx, tx, "payments", farmID, id)
	if err != nil || existed {
		return err
	}
	amt, _ := dbutil.ParsePositive(p.AmountVND)
	_, err = tx.Exec(ctx, `INSERT INTO payments (id, farm_id, sale_id, paid_on, amount_vnd, is_deposit, method, notes)
		VALUES ($1,$2,$3,$4::date,$5,$6,$7,$8)`, id, farmID, saleID, p.PaidOn, dbutil.RoundVND(amt), p.IsDeposit, dbutil.NZ(p.Method), dbutil.NZ(p.Notes))
	return err
}

// AddPayment ghi tiền cọc hoặc thanh toán. Phiếu đã xác nhận không được thu vượt giá trị.
func (s *Service) AddPayment(ctx context.Context, farmID, saleID uuid.UUID, p PaymentInput) (*Sale, error) {
	if d := p.validate(); d != nil {
		return nil, httpx.Validation("Thông tin thanh toán chưa hợp lệ", d)
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var total decimal.Decimal
		err := tx.QueryRow(ctx, `SELECT status, total_vnd FROM sales WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			saleID, farmID).Scan(&status, &total)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status == "CANCELLED" {
			return ErrSaleCancelled
		}
		if err := s.addPayment(ctx, tx, farmID, saleID, p); err != nil {
			return err
		}
		if status != "CONFIRMED" {
			return nil
		}
		var paid decimal.Decimal
		if err := tx.QueryRow(ctx, `SELECT COALESCE(sum(amount_vnd),0) FROM payments WHERE sale_id=$1 AND deleted_at IS NULL`, saleID).Scan(&paid); err != nil {
			return err
		}
		if paid.GreaterThan(total) {
			return ErrOverpaid
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, saleID)
}

func (s *Service) DeletePayment(ctx context.Context, farmID, saleID, paymentID uuid.UUID) (*Sale, error) {
	tag, err := s.db.Exec(ctx, `UPDATE payments SET deleted_at=now() WHERE id=$1 AND sale_id=$2 AND farm_id=$3 AND deleted_at IS NULL`,
		paymentID, saleID, farmID)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		return nil, httpx.ErrNotFound
	}
	return s.Get(ctx, farmID, saleID)
}
