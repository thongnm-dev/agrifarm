// Package finance quản lý khoản thu/chi thủ công (WF-19), tổng hợp thu chi (WF-10),
// báo cáo tài chính (WF-26) và số liệu Tổng quan (WF-02) theo quy tắc ADR-017.
package finance

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Category là hạng mục thu/chi được ghi tay. Vật tư (phân, thuốc) không có ở đây:
// chi phí vật tư chỉ đi qua kho (ADR-017 quy tắc 1).
type Category struct {
	Code string `json:"code"`
	Kind string `json:"kind"`
	Name string `json:"name"`
}

var Categories = []Category{
	{"ELECTRICITY", "EXPENSE", "Điện"},
	{"FUEL", "EXPENSE", "Xăng dầu"},
	{"WATER", "EXPENSE", "Nước"},
	{"SALARY", "EXPENSE", "Lương"},
	{"HIRED_LABOR", "EXPENSE", "Thuê nhân công"},
	{"REPAIR", "EXPENSE", "Sửa chữa, bảo trì"},
	{"LAND_RENT", "EXPENSE", "Thuê đất"},
	{"TRANSPORT", "EXPENSE", "Vận chuyển"},
	{"OTHER_EXPENSE", "EXPENSE", "Chi khác"},
	{"DURIAN_SALE", "REVENUE", "Bán sầu riêng (ngoài phiếu bán)"},
	{"OTHER_INCOME", "REVENUE", "Thu khác"},
}

// Tên hiển thị của các hạng mục do hệ thống sinh.
var systemCategoryNames = map[string]string{
	"MATERIAL":       "Vật tư",
	"LABOR":          "Công ghi nhật ký",
	"SALE":           "Bán sầu riêng",
	"STOCK_PURCHASE": "Mua vật tư nhập kho",
}

func CategoryName(code string) string {
	if n, ok := systemCategoryNames[code]; ok {
		return n
	}
	for _, c := range Categories {
		if c.Code == code {
			return c.Name
		}
	}
	return code
}

func manualCategory(kind, code string) bool {
	for _, c := range Categories {
		if c.Code == code && c.Kind == kind {
			return true
		}
	}
	return false
}

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

type Transaction struct {
	ID           uuid.UUID       `json:"id"`
	FarmID       uuid.UUID       `json:"farm_id"`
	Kind         string          `json:"kind"`
	Category     string          `json:"category"`
	CategoryName string          `json:"category_name"`
	OrchardID    *uuid.UUID      `json:"orchard_id"`
	OrchardName  *string         `json:"orchard_name"`
	CropCycleID  *uuid.UUID      `json:"crop_cycle_id"`
	OccurredOn   string          `json:"occurred_on"`
	PaidOn       *string         `json:"paid_on"`
	AmountVND    decimal.Decimal `json:"amount_vnd"`
	Status       string          `json:"status"`
	Description  *string         `json:"description"`
	Notes        *string         `json:"notes"`
	SourceType   *string         `json:"source_type"`
	SourceID     *uuid.UUID      `json:"source_id"`
	CancelReason *string         `json:"cancel_reason"`
	Warnings     []string        `json:"warnings,omitempty"`
	Version      int64           `json:"version"`
	CreatedAt    time.Time       `json:"created_at"`
	UpdatedAt    time.Time       `json:"updated_at"`
}

type Input struct {
	ID          *uuid.UUID `json:"id"`
	Kind        string     `json:"kind"`
	Category    string     `json:"category"`
	OrchardID   *uuid.UUID `json:"orchard_id"`
	OccurredOn  string     `json:"occurred_on"`
	PaidOn      *string    `json:"paid_on"`
	AmountVND   string     `json:"amount_vnd"`
	Description *string    `json:"description"`
	Notes       *string    `json:"notes"`
	Confirm     bool       `json:"confirm"`
	Version     int64      `json:"version"`
}

func (in *Input) validate() (decimal.Decimal, map[string]string) {
	d := map[string]string{}
	in.Kind = strings.ToUpper(strings.TrimSpace(in.Kind))
	if in.Kind != "EXPENSE" && in.Kind != "REVENUE" {
		d["kind"] = "invalid"
	} else if !manualCategory(in.Kind, in.Category) {
		d["category"] = "invalid"
	}
	if !dbutil.ValidDate(in.OccurredOn) {
		d["occurred_on"] = "invalid_date"
	}
	if p := dbutil.NZ(in.PaidOn); p != nil && !dbutil.ValidDate(*p) {
		d["paid_on"] = "invalid_date"
	}
	amt, ok := dbutil.ParsePositive(in.AmountVND)
	if !ok {
		d["amount_vnd"] = "invalid_number"
	}
	return dbutil.RoundVND(amt), d
}

const txnSelect = `SELECT f.id, f.farm_id, f.kind, f.category, f.orchard_id, o.name, f.crop_cycle_id, f.occurred_on::text, f.paid_on::text,
	f.amount_vnd, f.status, f.description, f.notes, f.source_type, f.source_id, f.cancel_reason, f.version, f.created_at, f.updated_at
	FROM financial_transactions f LEFT JOIN orchards o ON o.id = f.orchard_id`

func scanTxn(r pgx.Row) (Transaction, error) {
	var t Transaction
	err := r.Scan(&t.ID, &t.FarmID, &t.Kind, &t.Category, &t.OrchardID, &t.OrchardName, &t.CropCycleID, &t.OccurredOn, &t.PaidOn,
		&t.AmountVND, &t.Status, &t.Description, &t.Notes, &t.SourceType, &t.SourceID, &t.CancelReason, &t.Version, &t.CreatedAt, &t.UpdatedAt)
	t.CategoryName = CategoryName(t.Category)
	return t, err
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*Transaction, error) {
	t, err := scanTxn(s.db.QueryRow(ctx, txnSelect+` WHERE f.id=$1 AND f.farm_id=$2 AND f.deleted_at IS NULL`, id, farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	return &t, err
}

// Save tạo khoản thu/chi thủ công (nháp hoặc xác nhận ngay).
func (s *Service) Save(ctx context.Context, farmID, userID uuid.UUID, in Input) (*Transaction, error) {
	amt, d := in.validate()
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin thu chi chưa hợp lệ", d)
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	status := "DRAFT"
	if in.Confirm {
		status = "CONFIRMED"
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "financial_transactions", farmID, id)
		if err != nil || existed {
			return err
		}
		cycle, err := s.resolveCycle(ctx, tx, farmID, in)
		if err != nil {
			return err
		}
		paidOn := dbutil.NZ(in.PaidOn)
		if paidOn == nil {
			paidOn = &in.OccurredOn
		}
		_, err = tx.Exec(ctx, `INSERT INTO financial_transactions (id, farm_id, kind, category, orchard_id, crop_cycle_id, occurred_on,
			paid_on, amount_vnd, status, description, notes, source_type, created_by) VALUES ($1,$2,$3,$4,$5,$6,$7::date,$8::date,$9,$10,$11,$12,'manual',$13)`,
			id, farmID, in.Kind, in.Category, in.OrchardID, cycle, in.OccurredOn, paidOn, amt, status,
			dbutil.NZ(in.Description), dbutil.NZ(in.Notes), userID)
		return err
	})
	if err != nil {
		return nil, err
	}
	t, err := s.Get(ctx, farmID, id)
	if err != nil {
		return nil, err
	}
	t.Warnings, err = s.warnings(ctx, farmID, t)
	return t, err
}

func (s *Service) resolveCycle(ctx context.Context, q dbutil.Queryer, farmID uuid.UUID, in Input) (*uuid.UUID, error) {
	if in.OrchardID == nil {
		return nil, nil
	}
	if err := dbutil.EnsureInFarm(ctx, q, "orchards", farmID, *in.OrchardID, "orchard_id"); err != nil {
		return nil, err
	}
	return dbutil.CycleAt(ctx, q, *in.OrchardID, in.OccurredOn)
}

// warnings: khoản thu "bán sầu riêng" ghi tay có thể trùng với phiếu bán (ADR-017 quy tắc 5).
func (s *Service) warnings(ctx context.Context, farmID uuid.UUID, t *Transaction) ([]string, error) {
	if t.Kind != "REVENUE" || t.Category != "DURIAN_SALE" || t.Status == "CANCELLED" {
		return nil, nil
	}
	var dup bool
	err := s.db.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM sales WHERE farm_id=$1 AND status <> 'CANCELLED' AND deleted_at IS NULL
		AND sold_on BETWEEN $2::date - 7 AND $2::date + 7 AND ($3::uuid IS NULL OR orchard_id IS NULL OR orchard_id=$3))`,
		farmID, t.OccurredOn, t.OrchardID).Scan(&dup)
	if err != nil || !dup {
		return nil, err
	}
	return []string{"POSSIBLE_DUPLICATE_SALE"}, nil
}

// Update sửa khoản thu/chi nháp. Khoản đã xác nhận chỉ hủy được (ADR-014).
func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in Input) (*Transaction, error) {
	amt, d := in.validate()
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin thu chi chưa hợp lệ", d)
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var version int64
		var source *string
		err := tx.QueryRow(ctx, `SELECT status, version, source_type FROM financial_transactions WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status, &version, &source)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if source == nil || *source != "manual" {
			return httpx.Conflict("SYSTEM_GENERATED", "Khoản này được tạo tự động, hãy sửa ở chứng từ gốc")
		}
		if status != "DRAFT" {
			return dbutil.ErrNotDraft
		}
		if version != in.Version {
			return dbutil.ErrVersion
		}
		cycle, err := s.resolveCycle(ctx, tx, farmID, in)
		if err != nil {
			return err
		}
		paidOn := dbutil.NZ(in.PaidOn)
		if paidOn == nil {
			paidOn = &in.OccurredOn
		}
		newStatus := "DRAFT"
		if in.Confirm {
			newStatus = "CONFIRMED"
		}
		_, err = tx.Exec(ctx, `UPDATE financial_transactions SET kind=$3, category=$4, orchard_id=$5, crop_cycle_id=$6, occurred_on=$7::date,
			paid_on=$8::date, amount_vnd=$9, description=$10, notes=$11, status=$12 WHERE id=$1 AND farm_id=$2`,
			id, farmID, in.Kind, in.Category, in.OrchardID, cycle, in.OccurredOn, paidOn, amt, dbutil.NZ(in.Description), dbutil.NZ(in.Notes), newStatus)
		return err
	})
	if err != nil {
		return nil, err
	}
	t, err := s.Get(ctx, farmID, id)
	if err != nil {
		return nil, err
	}
	t.Warnings, err = s.warnings(ctx, farmID, t)
	return t, err
}

// Confirm xác nhận khoản nháp.
func (s *Service) Confirm(ctx context.Context, farmID, id uuid.UUID) (*Transaction, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var orchard *uuid.UUID
		var on string
		err := tx.QueryRow(ctx, `UPDATE financial_transactions SET status='CONFIRMED' WHERE id=$1 AND farm_id=$2 AND status='DRAFT'
			AND source_type='manual' AND deleted_at IS NULL RETURNING orchard_id, occurred_on::text`, id, farmID).Scan(&orchard, &on)
		if errors.Is(err, pgx.ErrNoRows) {
			return dbutil.ErrNotDraft
		}
		if err != nil || orchard == nil {
			return err
		}
		_, err = dbutil.CycleAt(ctx, tx, *orchard, on)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

type CancelInput struct {
	Reason string `json:"reason"`
}

// Cancel hủy khoản thu/chi ghi tay; khoản đã xác nhận cần lý do.
func (s *Service) Cancel(ctx context.Context, farmID, id uuid.UUID, in CancelInput) (*Transaction, error) {
	reason := strings.TrimSpace(in.Reason)
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var source *string
		var orchard *uuid.UUID
		var on string
		err := tx.QueryRow(ctx, `SELECT status, source_type, orchard_id, occurred_on::text FROM financial_transactions
			WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`, id, farmID).Scan(&status, &source, &orchard, &on)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if source == nil || *source != "manual" {
			return httpx.Conflict("SYSTEM_GENERATED", "Khoản này được tạo tự động, hãy hủy ở chứng từ gốc")
		}
		if status == "CANCELLED" {
			return nil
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
		_, err = tx.Exec(ctx, `UPDATE financial_transactions SET status='CANCELLED', cancel_reason=$2 WHERE id=$1`, id, dbutil.NZ(&reason))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

type ListFilter struct {
	OrchardID *uuid.UUID
	Scope     *Scope
	Kind      string // EXPENSE, REVENUE, STOCK_PURCHASE hoặc rỗng
	Status    string
	Cursor    string
	Limit     int
}

type Page struct {
	Items      []Transaction `json:"items"`
	NextCursor *string       `json:"next_cursor"`
}

// List liệt kê giao dịch (mới nhất trước), phân trang theo con trỏ "ngày|id".
func (s *Service) List(ctx context.Context, farmID uuid.UUID, f ListFilter) (*Page, error) {
	if f.Limit <= 0 || f.Limit > 100 {
		f.Limit = 50
	}
	q := txnSelect + ` WHERE f.farm_id=$1 AND f.deleted_at IS NULL`
	args := []any{farmID}
	add := func(cond string, v ...any) {
		for _, x := range v {
			args = append(args, x)
			cond = strings.Replace(cond, "?", "$"+dbutil.Itoa(len(args)), 1)
		}
		q += " AND " + cond
	}
	if f.Scope != nil {
		cond, v := f.Scope.where("f")
		add(cond, v...)
	} else if f.OrchardID != nil {
		add("f.orchard_id = ?", *f.OrchardID)
	}
	switch f.Kind {
	case "EXPENSE", "REVENUE", "STOCK_PURCHASE":
		add("f.kind = ?", f.Kind)
	}
	switch f.Status {
	case "DRAFT", "CONFIRMED", "CANCELLED":
		add("f.status = ?", f.Status)
	default:
		q += " AND f.status <> 'CANCELLED'"
	}
	if f.Cursor != "" {
		parts := strings.SplitN(f.Cursor, "|", 2)
		cid, err := uuid.Parse(parts[len(parts)-1])
		if len(parts) != 2 || !dbutil.ValidDate(parts[0]) || err != nil {
			return nil, httpx.Validation("cursor không hợp lệ", nil)
		}
		add("(f.occurred_on, f.id) < (?::date, ?)", parts[0], cid)
	}
	args = append(args, f.Limit+1)
	q += " ORDER BY f.occurred_on DESC, f.id DESC LIMIT $" + dbutil.Itoa(len(args))
	rows, err := s.db.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Transaction, error) { return scanTxn(r) })
	if err != nil {
		return nil, err
	}
	p := &Page{Items: items}
	if len(items) > f.Limit {
		p.Items = items[:f.Limit]
		last := p.Items[f.Limit-1]
		c := last.OccurredOn + "|" + last.ID.String()
		p.NextCursor = &c
	}
	if p.Items == nil {
		p.Items = []Transaction{}
	}
	return p, nil
}
