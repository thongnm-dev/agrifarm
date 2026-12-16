package finance

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"
)

// CashFlow là báo cáo Dòng tiền (Phase 1b, ADR-017 quy tắc 3 và 7): tiền thực thu và
// thực chi theo ngày thanh toán, gồm cả tiền mua vật tư nhập kho. Vật tư xuất dùng không
// phải dòng tiền (tiền đã ra lúc mua). Thu từ bán hàng tính theo các lần thanh toán.
type CashFlow struct {
	Scope         *Scope           `json:"scope"`
	InVND         decimal.Decimal  `json:"in_vnd"`
	OutVND        decimal.Decimal  `json:"out_vnd"`
	NetVND        decimal.Decimal  `json:"net_vnd"`
	In            []CategoryAmount `json:"in"`
	Out           []CategoryAmount `json:"out"`
	Monthly       []CashMonth      `json:"monthly"`
	ReceivableVND decimal.Decimal  `json:"receivable_vnd"` // còn phải thu của các phiếu bán đã xác nhận
	PayableVND    decimal.Decimal  `json:"payable_vnd"`    // còn phải trả nhà cung cấp (phiếu nhập mua chịu)
}

type CashMonth struct {
	Month  string          `json:"month"`
	InVND  decimal.Decimal `json:"in_vnd"`
	OutVND decimal.Decimal `json:"out_vnd"`
}

// cashSQL: mỗi dòng là một khoản tiền thực thu (+) hoặc thực chi (-), có ngày, vườn và nhóm.
const cashSQL = `(
	SELECT f.farm_id, f.orchard_id, COALESCE(f.paid_on, f.occurred_on) AS on_date,
		CASE WHEN f.kind='REVENUE' THEN 'IN' ELSE 'OUT' END AS dir, f.category AS cat, f.amount_vnd AS amount
	FROM financial_transactions f
	WHERE f.status='CONFIRMED' AND f.deleted_at IS NULL
		AND ((f.kind='EXPENSE' AND f.category <> 'MATERIAL') OR f.kind='STOCK_PURCHASE'
			OR (f.kind='REVENUE' AND f.source_type='manual'))
		-- Mua chịu: tiền chưa ra lúc nhập, tính theo từng lần trả nhà cung cấp bên dưới.
		AND NOT (f.source_type='purchase' AND EXISTS (SELECT 1 FROM purchases pu WHERE pu.id=f.source_id AND pu.on_credit))
	UNION ALL
	SELECT sp.farm_id, NULL::uuid, sp.paid_on, 'OUT', 'STOCK_PURCHASE', sp.amount_vnd
	FROM supplier_payments sp JOIN purchases pu ON pu.id=sp.purchase_id
	WHERE sp.deleted_at IS NULL AND pu.deleted_at IS NULL AND pu.status='CONFIRMED'
	UNION ALL
	SELECT p.farm_id, s.orchard_id, p.paid_on, 'IN', 'SALE', p.amount_vnd
	FROM payments p JOIN sales s ON s.id=p.sale_id
	WHERE p.deleted_at IS NULL AND s.deleted_at IS NULL AND s.status <> 'CANCELLED'
)`

func (s *Service) CashFlow(ctx context.Context, farmID uuid.UUID, sc *Scope) (*CashFlow, error) {
	out := &CashFlow{Scope: sc, In: []CategoryAmount{}, Out: []CategoryAmount{}}
	// Dòng tiền luôn theo ngày thanh toán, kể cả khi kỳ là mùa vụ (dùng khoảng ngày của mùa vụ).
	args := []any{farmID, sc.From, sc.To, sc.OrchardID}
	rows, err := s.db.Query(ctx, `SELECT dir, cat, sum(amount) FROM `+cashSQL+` c
		WHERE c.farm_id=$1 AND c.on_date BETWEEN $2::date AND $3::date AND ($4::uuid IS NULL OR c.orchard_id=$4)
		GROUP BY dir, cat HAVING sum(amount) > 0`, args...)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var dir, cat string
		var amt decimal.Decimal
		if err := rows.Scan(&dir, &cat, &amt); err != nil {
			rows.Close()
			return nil, err
		}
		item := CategoryAmount{Key: cat, Name: cashCategoryName(cat), AmountVND: amt}
		if dir == "IN" {
			out.In = append(out.In, item)
			out.InVND = out.InVND.Add(amt)
		} else {
			out.Out = append(out.Out, item)
			out.OutVND = out.OutVND.Add(amt)
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	out.In = withPercent(out.In, out.InVND)
	out.Out = withPercent(out.Out, out.OutVND)
	out.NetVND = out.InVND.Sub(out.OutVND)

	from, _ := time.Parse(time.DateOnly, sc.From)
	to, _ := time.Parse(time.DateOnly, sc.To)
	start := monthStart(to).AddDate(0, -11, 0)
	if monthStart(from).After(start) {
		start = monthStart(from)
	}
	idx := map[string]int{}
	for m := start; !m.After(to); m = m.AddDate(0, 1, 0) {
		idx[m.Format("2006-01")] = len(out.Monthly)
		out.Monthly = append(out.Monthly, CashMonth{Month: m.Format("2006-01")})
	}
	if out.Monthly == nil {
		out.Monthly = []CashMonth{}
	}
	mrows, err := s.db.Query(ctx, `SELECT to_char(on_date, 'YYYY-MM'), dir, sum(amount) FROM `+cashSQL+` c
		WHERE c.farm_id=$1 AND c.on_date BETWEEN $2::date AND $3::date AND ($4::uuid IS NULL OR c.orchard_id=$4)
		GROUP BY 1, 2`, args...)
	if err != nil {
		return nil, err
	}
	for mrows.Next() {
		var month, dir string
		var amt decimal.Decimal
		if err := mrows.Scan(&month, &dir, &amt); err != nil {
			mrows.Close()
			return nil, err
		}
		if i, ok := idx[month]; ok {
			if dir == "IN" {
				out.Monthly[i].InVND = out.Monthly[i].InVND.Add(amt)
			} else {
				out.Monthly[i].OutVND = out.Monthly[i].OutVND.Add(amt)
			}
		}
	}
	mrows.Close()
	if err := mrows.Err(); err != nil {
		return nil, err
	}

	err = s.db.QueryRow(ctx, `SELECT COALESCE(sum(GREATEST(s.total_vnd - COALESCE(p.paid, 0), 0)), 0)
		FROM sales s LEFT JOIN (SELECT sale_id, sum(amount_vnd) AS paid FROM payments WHERE deleted_at IS NULL GROUP BY sale_id) p
			ON p.sale_id = s.id
		WHERE s.farm_id=$1 AND s.status='CONFIRMED' AND s.deleted_at IS NULL AND ($2::uuid IS NULL OR s.orchard_id=$2)`,
		farmID, sc.OrchardID).Scan(&out.ReceivableVND)
	if err != nil || sc.OrchardID != nil {
		return out, err // nợ nhà cung cấp là của cả trang trại, không chia theo vườn
	}
	err = s.db.QueryRow(ctx, `SELECT COALESCE(sum(GREATEST(p.total_vnd - COALESCE(sp.paid, 0), 0)), 0)
		FROM purchases p LEFT JOIN (SELECT purchase_id, sum(amount_vnd) AS paid FROM supplier_payments WHERE deleted_at IS NULL
			GROUP BY purchase_id) sp ON sp.purchase_id = p.id
		WHERE p.farm_id=$1 AND p.status='CONFIRMED' AND p.on_credit AND p.deleted_at IS NULL`, farmID).Scan(&out.PayableVND)
	return out, err
}

func cashCategoryName(cat string) string {
	switch cat {
	case "SALE":
		return "Thu tiền bán sầu riêng"
	case "STOCK_PURCHASE":
		return "Mua vật tư nhập kho"
	}
	return CategoryName(cat)
}

func withPercent(items []CategoryAmount, total decimal.Decimal) []CategoryAmount {
	sortByAmount(items)
	for i := range items {
		if total.IsPositive() {
			items[i].Percent = items[i].AmountVND.Mul(hundred).Div(total).Round(1)
		}
	}
	return items
}
