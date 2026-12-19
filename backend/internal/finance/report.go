package finance

import (
	"context"
	"sort"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"
)

// Summary là ba con số chính của WF-10/WF-02 (ADR-017 quy tắc 3, 6):
// Tổng chi = vật tư đã dùng + nhân công + chi phí khác; chỉ bản ghi đã xác nhận.
// Tiền mua vật tư nhập kho hiển thị riêng, không cộng vào Tổng chi.
type Summary struct {
	Scope           *Scope           `json:"scope"`
	RevenueVND      decimal.Decimal  `json:"revenue_vnd"`
	ExpenseVND      decimal.Decimal  `json:"expense_vnd"`
	MaterialVND     decimal.Decimal  `json:"material_vnd"`
	LaborVND        decimal.Decimal  `json:"labor_vnd"`
	OtherExpenseVND decimal.Decimal  `json:"other_expense_vnd"`
	ProfitVND       decimal.Decimal  `json:"profit_vnd"`
	StockPurchase   *decimal.Decimal `json:"stock_purchase_vnd"`
	DraftCount      int              `json:"draft_count"`
	// Khi xem một vườn: phần chi phí chung được phân bổ (đã nằm trong OtherExpense) và cơ sở phân bổ.
	AllocatedVND    *decimal.Decimal `json:"allocated_vnd,omitempty"`
	AllocationBasis []string         `json:"allocation_basis,omitempty"`
}

func (s *Service) Summary(ctx context.Context, farmID uuid.UUID, sc *Scope) (*Summary, error) {
	out := &Summary{Scope: sc}
	w, wa := sc.where("f")
	cond, args := bind(w, wa, []any{farmID})
	rows, err := s.db.Query(ctx, `SELECT f.kind, f.category, sum(f.amount_vnd) FROM `+ledgerSQL+` f
		WHERE f.farm_id=$1 AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND f.kind <> 'STOCK_PURCHASE' AND `+cond+`
		GROUP BY f.kind, f.category`, args...)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var kind, cat string
		var amt decimal.Decimal
		if err := rows.Scan(&kind, &cat, &amt); err != nil {
			rows.Close()
			return nil, err
		}
		if kind == "REVENUE" {
			out.RevenueVND = out.RevenueVND.Add(amt)
			continue
		}
		switch cat {
		case "MATERIAL":
			out.MaterialVND = out.MaterialVND.Add(amt)
		// Thuê nhân công ghi ở Thu chi cũng là tiền công, gộp với công ghi trong nhật ký.
		case "LABOR", "HIRED_LABOR":
			out.LaborVND = out.LaborVND.Add(amt)
		default:
			out.OtherExpenseVND = out.OtherExpenseVND.Add(amt)
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	out.ExpenseVND = out.MaterialVND.Add(out.LaborVND).Add(out.OtherExpenseVND)
	out.ProfitVND = out.RevenueVND.Sub(out.ExpenseVND)
	if sc.OrchardID != nil {
		amt, bases, err := s.allocatedFor(ctx, farmID, *sc.OrchardID, sc)
		if err != nil {
			return nil, err
		}
		out.AllocatedVND = &amt
		for _, b := range bases {
			out.AllocationBasis = append(out.AllocationBasis, basisLabel(b))
		}
	}
	// Mua nhập kho là cấp trang trại: chỉ hiển thị khi xem tất cả vườn.
	if sc.OrchardID == nil {
		var sp decimal.Decimal
		if err := s.db.QueryRow(ctx, `SELECT COALESCE(sum(amount_vnd),0) FROM financial_transactions WHERE farm_id=$1
			AND kind='STOCK_PURCHASE' AND status='CONFIRMED' AND deleted_at IS NULL AND occurred_on BETWEEN $2::date AND $3::date`,
			farmID, sc.From, sc.To).Scan(&sp); err != nil {
			return nil, err
		}
		out.StockPurchase = &sp
	}
	out.DraftCount, err = s.DraftCount(ctx, farmID, sc.OrchardID)
	return out, err
}

// DraftCount đếm bản nháp chưa xác nhận (ADR-017 quy tắc 6), không theo kỳ.
func (s *Service) DraftCount(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID) (int, error) {
	var n int
	err := s.db.QueryRow(ctx, `SELECT
		(SELECT count(*) FROM farm_activities a WHERE a.farm_id=$1 AND a.status='DRAFT' AND a.deleted_at IS NULL
			AND ($2::uuid IS NULL OR EXISTS(SELECT 1 FROM activity_targets t WHERE t.activity_id=a.id AND t.orchard_id=$2 AND t.deleted_at IS NULL)))
		+ (SELECT count(*) FROM financial_transactions WHERE farm_id=$1 AND status='DRAFT' AND source_type='manual' AND deleted_at IS NULL
			AND ($2::uuid IS NULL OR orchard_id=$2))
		+ (SELECT count(*) FROM harvests WHERE farm_id=$1 AND status='DRAFT' AND deleted_at IS NULL AND ($2::uuid IS NULL OR orchard_id=$2))
		+ (SELECT count(*) FROM sales WHERE farm_id=$1 AND status='DRAFT' AND deleted_at IS NULL AND ($2::uuid IS NULL OR orchard_id=$2))
		+ (SELECT count(*) FROM purchases WHERE farm_id=$1 AND status='DRAFT' AND deleted_at IS NULL AND $2::uuid IS NULL)`,
		farmID, orchardID).Scan(&n)
	return n, err
}

type CategoryAmount struct {
	Key       string          `json:"key"`
	Name      string          `json:"name"`
	AmountVND decimal.Decimal `json:"amount_vnd"`
	Percent   decimal.Decimal `json:"percent"`
}

type OrchardAmount struct {
	OrchardID  *uuid.UUID      `json:"orchard_id"`
	Name       string          `json:"name"`
	ExpenseVND decimal.Decimal `json:"expense_vnd"`
	RevenueVND decimal.Decimal `json:"revenue_vnd"`
}

type MonthPoint struct {
	Month      string          `json:"month"` // YYYY-MM
	ExpenseVND decimal.Decimal `json:"expense_vnd"`
	RevenueVND decimal.Decimal `json:"revenue_vnd"`
}

type Report struct {
	Summary
	ByCategory []CategoryAmount `json:"by_category"`
	ByOrchard  []OrchardAmount  `json:"by_orchard"`
	Monthly    []MonthPoint     `json:"monthly"`
}

const maxCategories = 5

// Report là WF-26: tổng, chi tiết theo danh mục (vật tư theo nhóm sản phẩm), theo vườn và theo tháng.
func (s *Service) Report(ctx context.Context, farmID uuid.UUID, sc *Scope) (*Report, error) {
	sum, err := s.Summary(ctx, farmID, sc)
	if err != nil {
		return nil, err
	}
	r := &Report{Summary: *sum}
	cond, args := sc.where("f")
	base := []any{farmID}

	// Chi phí theo danh mục.
	c, a := bind(cond, args, base)
	rows, err := s.db.Query(ctx, `SELECT CASE WHEN f.category='MATERIAL' THEN 'MATERIAL:' || COALESCE(pc.code, pc.id::text) ELSE f.category END,
		CASE WHEN f.category='MATERIAL' THEN COALESCE(pc.name, 'Vật tư') ELSE f.category END, sum(f.amount_vnd)
		FROM `+ledgerSQL+` f
		LEFT JOIN inventory_transactions it ON f.source_type='inventory_txn' AND it.id=f.source_id
		LEFT JOIN products p ON p.id=it.product_id
		LEFT JOIN product_categories pc ON pc.id=p.category_id
		WHERE f.farm_id=$1 AND f.kind='EXPENSE' AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND `+c+`
		GROUP BY 1, 2 HAVING sum(f.amount_vnd) > 0`, a...)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var ca CategoryAmount
		if err := rows.Scan(&ca.Key, &ca.Name, &ca.AmountVND); err != nil {
			rows.Close()
			return nil, err
		}
		if ca.Key == ca.Name {
			ca.Name = CategoryName(ca.Key)
		}
		r.ByCategory = append(r.ByCategory, ca)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	r.ByCategory = topCategories(r.ByCategory, r.ExpenseVND)

	// Theo vườn (chỉ khi xem tất cả vườn). Khoản chung đã phân bổ nằm trong từng vườn; còn lại là "Chi phí chung chưa phân bổ".
	if sc.OrchardID == nil {
		c, a := bind(cond, args, base)
		rows, err := s.db.Query(ctx, `SELECT f.orchard_id, COALESCE(o.name, 'Chi phí chung chưa phân bổ'),
			COALESCE(sum(f.amount_vnd) FILTER (WHERE f.kind='EXPENSE'), 0), COALESCE(sum(f.amount_vnd) FILTER (WHERE f.kind='REVENUE'), 0)
			FROM `+ledgerSQL+` f LEFT JOIN orchards o ON o.id=f.orchard_id
			WHERE f.farm_id=$1 AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND f.kind <> 'STOCK_PURCHASE' AND `+c+`
			GROUP BY f.orchard_id, o.name ORDER BY f.orchard_id IS NULL, o.name`, a...)
		if err != nil {
			return nil, err
		}
		r.ByOrchard, err = pgx.CollectRows(rows, func(row pgx.CollectableRow) (OrchardAmount, error) {
			var oa OrchardAmount
			err := row.Scan(&oa.OrchardID, &oa.Name, &oa.ExpenseVND, &oa.RevenueVND)
			return oa, err
		})
		if err != nil {
			return nil, err
		}
	}
	if r.ByOrchard == nil {
		r.ByOrchard = []OrchardAmount{}
	}
	r.Monthly, err = s.Monthly(ctx, farmID, sc)
	return r, err
}

// topCategories giữ 5 nhóm lớn nhất, gộp phần còn lại vào "Khác", và tính phần trăm.
func topCategories(items []CategoryAmount, total decimal.Decimal) []CategoryAmount {
	sortByAmount(items)
	if len(items) > maxCategories {
		rest := CategoryAmount{Key: "REST", Name: "Khác"}
		for _, it := range items[maxCategories-1:] {
			rest.AmountVND = rest.AmountVND.Add(it.AmountVND)
		}
		items = append(items[:maxCategories-1:maxCategories-1], rest)
	}
	for i := range items {
		if total.IsPositive() {
			items[i].Percent = items[i].AmountVND.Mul(decimal.NewFromInt(100)).Div(total).Round(1)
		}
	}
	if items == nil {
		items = []CategoryAmount{}
	}
	return items
}

// Monthly gom chi phí đã ghi nhận và doanh thu theo tháng phát sinh, tối đa 12 tháng cuối của kỳ.
func (s *Service) Monthly(ctx context.Context, farmID uuid.UUID, sc *Scope) ([]MonthPoint, error) {
	from, _ := time.Parse(time.DateOnly, sc.From)
	to, _ := time.Parse(time.DateOnly, sc.To)
	start := monthStart(to).AddDate(0, -11, 0)
	if monthStart(from).After(start) {
		start = monthStart(from)
	}
	var points []MonthPoint
	idx := map[string]int{}
	for m := start; !m.After(to); m = m.AddDate(0, 1, 0) {
		idx[m.Format("2006-01")] = len(points)
		points = append(points, MonthPoint{Month: m.Format("2006-01")})
	}
	cond, args := sc.where("f")
	c, a := bind(cond, args, []any{farmID})
	rows, err := s.db.Query(ctx, `SELECT to_char(f.occurred_on, 'YYYY-MM'), f.kind, sum(f.amount_vnd) FROM `+ledgerSQL+` f
		WHERE f.farm_id=$1 AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND f.kind IN ('EXPENSE','REVENUE') AND `+c+`
		GROUP BY 1, 2`, a...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var month, kind string
		var amt decimal.Decimal
		if err := rows.Scan(&month, &kind, &amt); err != nil {
			return nil, err
		}
		i, ok := idx[month]
		if !ok {
			continue
		}
		if kind == "REVENUE" {
			points[i].RevenueVND = points[i].RevenueVND.Add(amt)
		} else {
			points[i].ExpenseVND = points[i].ExpenseVND.Add(amt)
		}
	}
	if points == nil {
		points = []MonthPoint{}
	}
	return points, rows.Err()
}

func sortByAmount(items []CategoryAmount) {
	sort.SliceStable(items, func(i, j int) bool { return items[i].AmountVND.GreaterThan(items[j].AmountVND) })
}
