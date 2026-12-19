package finance

import (
	"context"
	"fmt"
	"sort"
	"time"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Xu hướng và bất thường (Phase 5). Chuỗi theo tháng của chi phí (theo nhóm), doanh thu, sản lượng
// và giá bán bình quân/kg; so 12 tháng gần nhất với 12 tháng trước đó; đánh dấu bất thường bằng
// luật cố định, mỗi cảnh báo kèm con số làm mốc để người dùng tự kiểm tra.
// Sầu riêng có mùa vụ rõ rệt nên mốc ưu tiên là cùng tháng năm trước, không phải tháng liền trước.

const (
	defaultTrendMonths = 24
	minTrendMonths     = 12
	maxTrendMonths     = 36
)

// Ngưỡng luật bất thường [GIẢ ĐỊNH], ghi trong ADR mục Phase 5.
var (
	spikeYoYRatio    = decimal.RequireFromString("1.5")  // chi phí ≥ 150% cùng tháng năm trước
	spikeMedianRatio = decimal.RequireFromString("2")    // hoặc ≥ 200% trung vị 6 tháng trước (khi chưa có năm trước)
	spikeMinDelta    = decimal.NewFromInt(1_000_000)     // và chênh ít nhất 1 triệu đồng
	priceDropRatio   = decimal.RequireFromString("0.85") // giá bán/kg < 85% giá bình quân 12 tháng trước
	medianWindow     = 6
	minMedianSamples = 3
	minPriceMonths   = 2
)

type TrendPoint struct {
	Month       string                     `json:"month"` // YYYY-MM
	ExpenseVND  decimal.Decimal            `json:"expense_vnd"`
	MaterialVND decimal.Decimal            `json:"material_vnd"`
	LaborVND    decimal.Decimal            `json:"labor_vnd"`
	OtherVND    decimal.Decimal            `json:"other_expense_vnd"`
	RevenueVND  decimal.Decimal            `json:"revenue_vnd"`
	YieldKg     decimal.Decimal            `json:"yield_kg"`
	SoldKg      decimal.Decimal            `json:"sold_kg"`
	SoldKgVND   decimal.Decimal            `json:"sold_kg_vnd"`
	AvgPriceKg  *decimal.Decimal           `json:"avg_price_per_kg"`
	ByCategory  map[string]decimal.Decimal `json:"by_category"` // khóa nhóm chi phí → số tiền
}

type YearOverYear struct {
	CurrentFrom  string             `json:"current_from"`
	CurrentTo    string             `json:"current_to"`
	PreviousFrom string             `json:"previous_from"`
	PreviousTo   string             `json:"previous_to"`
	Expense      [2]decimal.Decimal `json:"expense_vnd"` // [12 tháng gần nhất, 12 tháng trước đó]
	Revenue      [2]decimal.Decimal `json:"revenue_vnd"`
	YieldKg      [2]decimal.Decimal `json:"yield_kg"`
	ExpensePct   *decimal.Decimal   `json:"expense_pct"`
	RevenuePct   *decimal.Decimal   `json:"revenue_pct"`
	YieldPct     *decimal.Decimal   `json:"yield_pct"`
	// false khi chuỗi chưa đủ 24 tháng có dữ liệu cho kỳ trước.
	Complete bool `json:"complete"`
}

// Anomaly là một điểm bất thường, có mức so sánh để người dùng tự kiểm tra.
type Anomaly struct {
	Month       string          `json:"month"`
	Kind        string          `json:"kind"` // EXPENSE_SPIKE | PRICE_DROP
	Severity    string          `json:"severity"`
	Key         string          `json:"key"` // nhóm chi phí hoặc "PRICE"
	Name        string          `json:"name"`
	ValueVND    decimal.Decimal `json:"value_vnd"`
	BaselineVND decimal.Decimal `json:"baseline_vnd"`
	Baseline    string          `json:"baseline"` // SAME_MONTH_LAST_YEAR | MEDIAN_6M | AVG_12M
	ChangePct   decimal.Decimal `json:"change_pct"`
	Message     string          `json:"message"`
}

type Trends struct {
	OrchardID  *uuid.UUID        `json:"orchard_id"`
	From       string            `json:"from"`
	To         string            `json:"to"`
	Categories map[string]string `json:"categories"` // khóa nhóm chi phí → tên
	Points     []TrendPoint      `json:"points"`
	YoY        YearOverYear      `json:"yoy"`
	Anomalies  []Anomaly         `json:"anomalies"`
	Rules      []string          `json:"rules"`
}

func (s *Service) Trends(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID, months int) (*Trends, error) {
	if months == 0 {
		months = defaultTrendMonths
	}
	if months < minTrendMonths || months > maxTrendMonths {
		return nil, httpx.Validation("Số tháng từ 12 đến 36", map[string]string{"months": "range_12_36"})
	}
	if orchardID != nil {
		if err := dbutil.EnsureInFarm(ctx, s.db, "orchards", farmID, *orchardID, "orchard_id"); err != nil {
			return nil, err
		}
	}
	if err := s.AllocatePending(ctx, farmID); err != nil {
		return nil, err
	}
	now := s.now().In(dbutil.VNLocation)
	end := monthStart(now)
	start := end.AddDate(0, -(months - 1), 0)
	out := &Trends{OrchardID: orchardID, From: start.Format(time.DateOnly), To: now.Format(time.DateOnly),
		Categories: map[string]string{}, Points: []TrendPoint{}, Anomalies: []Anomaly{}}
	idx := map[string]int{}
	for m := start; !m.After(end); m = m.AddDate(0, 1, 0) {
		idx[m.Format("2006-01")] = len(out.Points)
		out.Points = append(out.Points, TrendPoint{Month: m.Format("2006-01"), ByCategory: map[string]decimal.Decimal{}})
	}

	// Chi phí theo nhóm (vật tư theo nhóm sản phẩm) và doanh thu, theo tháng phát sinh.
	rows, err := s.db.Query(ctx, `SELECT to_char(f.occurred_on, 'YYYY-MM'), f.kind, f.category,
			CASE WHEN f.category='MATERIAL' THEN 'MATERIAL:' || COALESCE(pc.code, pc.id::text, '') ELSE f.category END,
			CASE WHEN f.category='MATERIAL' THEN COALESCE(pc.name, 'Vật tư') ELSE f.category END, sum(f.amount_vnd)
		FROM `+ledgerSQL+` f
		LEFT JOIN inventory_transactions it ON f.source_type='inventory_txn' AND it.id=f.source_id
		LEFT JOIN products p ON p.id=it.product_id
		LEFT JOIN product_categories pc ON pc.id=p.category_id
		WHERE f.farm_id=$1 AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND f.kind IN ('EXPENSE','REVENUE')
			AND f.occurred_on BETWEEN $2::date AND $3::date AND ($4::uuid IS NULL OR f.orchard_id=$4)
		GROUP BY 1, 2, 3, 4, 5`, farmID, out.From, out.To, orchardID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var month, kind, cat, key, name string
		var amt decimal.Decimal
		if err := rows.Scan(&month, &kind, &cat, &key, &name, &amt); err != nil {
			rows.Close()
			return nil, err
		}
		i, ok := idx[month]
		if !ok {
			continue
		}
		p := &out.Points[i]
		if kind == "REVENUE" {
			p.RevenueVND = p.RevenueVND.Add(amt)
			continue
		}
		switch cat {
		case "MATERIAL":
			p.MaterialVND = p.MaterialVND.Add(amt)
		case "LABOR", "HIRED_LABOR":
			p.LaborVND = p.LaborVND.Add(amt)
		default:
			p.OtherVND = p.OtherVND.Add(amt)
		}
		p.ExpenseVND = p.ExpenseVND.Add(amt)
		p.ByCategory[key] = p.ByCategory[key].Add(amt)
		if key == name {
			name = CategoryName(key)
		}
		out.Categories[key] = name
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}

	// Sản lượng thu hoạch đã xác nhận.
	rows, err = s.db.Query(ctx, `SELECT to_char(h.harvested_on, 'YYYY-MM'), sum(hi.weight_kg) FROM harvests h
		JOIN harvest_items hi ON hi.harvest_id=h.id AND hi.deleted_at IS NULL
		WHERE h.farm_id=$1 AND h.status='CONFIRMED' AND h.deleted_at IS NULL
			AND h.harvested_on BETWEEN $2::date AND $3::date AND ($4::uuid IS NULL OR h.orchard_id=$4)
		GROUP BY 1`, farmID, out.From, out.To, orchardID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var month string
		var kg decimal.Decimal
		if err := rows.Scan(&month, &kg); err != nil {
			rows.Close()
			return nil, err
		}
		if i, ok := idx[month]; ok {
			out.Points[i].YieldKg = kg
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}

	// Giá bán bình quân/kg: chỉ phiếu bán theo cân (bán bao vườn không có khối lượng).
	rows, err = s.db.Query(ctx, `SELECT to_char(s.sold_on, 'YYYY-MM'), sum(si.weight_kg), sum(si.amount_vnd)
		FROM sales s JOIN sale_items si ON si.sale_id=s.id AND si.deleted_at IS NULL AND si.weight_kg IS NOT NULL
		WHERE s.farm_id=$1 AND s.status='CONFIRMED' AND s.deleted_at IS NULL AND s.sale_type='BY_WEIGHT'
			AND s.sold_on BETWEEN $2::date AND $3::date AND ($4::uuid IS NULL OR s.orchard_id=$4)
		GROUP BY 1`, farmID, out.From, out.To, orchardID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var month string
		var kg, amt decimal.Decimal
		if err := rows.Scan(&month, &kg, &amt); err != nil {
			rows.Close()
			return nil, err
		}
		if i, ok := idx[month]; ok {
			p := &out.Points[i]
			p.SoldKg, p.SoldKgVND, p.AvgPriceKg = kg, amt, ratio(amt, kg, 0)
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}

	out.YoY = yearOverYear(out.Points)
	out.Anomalies = detectAnomalies(out.Points, out.Categories)
	out.Rules = []string{
		"Chi phí một nhóm tăng vọt: từ 150% cùng tháng năm trước, hoặc từ 200% trung vị 6 tháng trước khi chưa có số năm trước; chênh ít nhất 1 triệu đồng.",
		"Giá bán giảm: giá bình quân/kg của tháng dưới 85% giá bình quân 12 tháng trước (cần ít nhất 2 tháng có bán theo cân).",
		"Chỉ xét 12 tháng gần nhất; chỉ gồm bản ghi đã xác nhận. Bất thường không có nghĩa là sai, chỉ là nên xem lại.",
	}
	return out, nil
}

// yearOverYear: 12 tháng cuối so với 12 tháng trước đó trong chuỗi.
func yearOverYear(pts []TrendPoint) YearOverYear {
	var y YearOverYear
	n := len(pts)
	if n < 12 {
		return y
	}
	sum := func(from, to int) (e, r, k decimal.Decimal) {
		for _, p := range pts[from:to] {
			e, r, k = e.Add(p.ExpenseVND), r.Add(p.RevenueVND), k.Add(p.YieldKg)
		}
		return
	}
	ce, cr, ck := sum(n-12, n)
	y.CurrentFrom, y.CurrentTo = pts[n-12].Month, pts[n-1].Month
	y.Expense[0], y.Revenue[0], y.YieldKg[0] = ce, cr, ck
	if n >= 24 {
		pe, pr, pk := sum(n-24, n-12)
		y.PreviousFrom, y.PreviousTo, y.Complete = pts[n-24].Month, pts[n-13].Month, true
		y.Expense[1], y.Revenue[1], y.YieldKg[1] = pe, pr, pk
		y.ExpensePct, y.RevenuePct, y.YieldPct = pctChange(ce, pe), pctChange(cr, pr), pctChange(ck, pk)
	}
	return y
}

func median(vals []decimal.Decimal) decimal.Decimal {
	s := append([]decimal.Decimal{}, vals...)
	sort.Slice(s, func(i, j int) bool { return s[i].LessThan(s[j]) })
	n := len(s)
	if n%2 == 1 {
		return s[n/2]
	}
	return s[n/2-1].Add(s[n/2]).Div(decimal.NewFromInt(2))
}

func monthLabel(m string) string { return m[5:] + "/" + m[:4] }

func fmtMillion(d decimal.Decimal) string {
	if d.Abs().GreaterThanOrEqual(decimal.NewFromInt(1_000_000)) {
		return d.Div(decimal.NewFromInt(1_000_000)).Round(1).String() + " triệu"
	}
	return d.Round(0).String() + " đ"
}

// detectAnomalies áp dụng các luật cố định trên 12 tháng cuối của chuỗi (các tháng trước làm mốc).
func detectAnomalies(pts []TrendPoint, names map[string]string) []Anomaly {
	out := []Anomaly{}
	first := len(pts) - 12
	if first < 0 {
		first = 0
	}
	keys := make([]string, 0, len(names))
	for k := range names {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	for i := first; i < len(pts); i++ {
		p := pts[i]
		for _, k := range keys {
			cur := p.ByCategory[k]
			if !cur.IsPositive() {
				continue
			}
			var base decimal.Decimal
			var baseKind, baseText string
			if i >= 12 && pts[i-12].ByCategory[k].IsPositive() {
				base, baseKind = pts[i-12].ByCategory[k], "SAME_MONTH_LAST_YEAR"
				baseText = "cùng tháng năm trước"
				if cur.LessThan(base.Mul(spikeYoYRatio)) {
					continue
				}
			} else {
				var hist []decimal.Decimal
				for j := i - medianWindow; j < i; j++ {
					if j >= 0 && pts[j].ByCategory[k].IsPositive() {
						hist = append(hist, pts[j].ByCategory[k])
					}
				}
				if len(hist) < minMedianSamples {
					continue
				}
				base, baseKind = median(hist), "MEDIAN_6M"
				baseText = "mức thường gặp 6 tháng trước"
				if cur.LessThan(base.Mul(spikeMedianRatio)) {
					continue
				}
			}
			if cur.Sub(base).LessThan(spikeMinDelta) {
				continue
			}
			pct := cur.Sub(base).Mul(hundred).Div(base).Round(0)
			sev := "MEDIUM"
			if pct.GreaterThanOrEqual(decimal.NewFromInt(200)) {
				sev = "HIGH"
			}
			out = append(out, Anomaly{Month: p.Month, Kind: "EXPENSE_SPIKE", Severity: sev, Key: k, Name: names[k],
				ValueVND: cur, BaselineVND: base, Baseline: baseKind, ChangePct: pct,
				Message: fmt.Sprintf("Chi %s tháng %s là %s, cao hơn %s%% so với %s (%s).", names[k], monthLabel(p.Month),
					fmtMillion(cur), pct.String(), baseText, fmtMillion(base))})
		}
		// Giá bán bình quân/kg so với 12 tháng trước.
		if p.AvgPriceKg != nil {
			var kg, amt decimal.Decimal
			monthsWithSales := 0
			for j := i - 12; j < i; j++ {
				if j >= 0 && pts[j].SoldKg.IsPositive() {
					kg, amt = kg.Add(pts[j].SoldKg), amt.Add(pts[j].SoldKgVND)
					monthsWithSales++
				}
			}
			if monthsWithSales >= minPriceMonths {
				avg := amt.Div(kg).Round(0)
				if p.AvgPriceKg.LessThan(avg.Mul(priceDropRatio)) {
					pct := p.AvgPriceKg.Sub(avg).Mul(hundred).Div(avg).Round(0)
					out = append(out, Anomaly{Month: p.Month, Kind: "PRICE_DROP", Severity: "MEDIUM", Key: "PRICE",
						Name: "Giá bán/kg", ValueVND: *p.AvgPriceKg, BaselineVND: avg, Baseline: "AVG_12M", ChangePct: pct,
						Message: fmt.Sprintf("Giá bán bình quân tháng %s là %s đ/kg, thấp hơn %s%% so với bình quân 12 tháng trước (%s đ/kg).",
							monthLabel(p.Month), p.AvgPriceKg.String(), pct.Neg().String(), avg.String())})
				}
			}
		}
	}
	// Mới nhất trước.
	sort.SliceStable(out, func(i, j int) bool { return out[i].Month > out[j].Month })
	return out
}
