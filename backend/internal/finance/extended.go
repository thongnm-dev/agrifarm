package finance

import (
	"context"
	"sort"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Báo cáo mở rộng (Phase 2): so sánh các vườn, vật tư đã dùng, nhân công, bán hàng.
// Cùng quy tắc với báo cáo tài chính: chỉ bản ghi đã xác nhận, cùng cách chọn kỳ (Scope).

// ---------------------------------------------------------------------------
// So sánh các vườn
// ---------------------------------------------------------------------------

type OrchardRow struct {
	OrchardID    uuid.UUID        `json:"orchard_id"`
	Name         string           `json:"name"`
	PeriodLabel  string           `json:"period_label"`
	AreaHa       *decimal.Decimal `json:"area_ha"`
	BearingTrees int              `json:"bearing_trees"`
	RevenueVND   decimal.Decimal  `json:"revenue_vnd"`
	ExpenseVND   decimal.Decimal  `json:"expense_vnd"`
	ProfitVND    decimal.Decimal  `json:"profit_vnd"`
	YieldKg      decimal.Decimal  `json:"yield_kg"`
	ProfitPerHa  *decimal.Decimal `json:"profit_per_ha"`
	KgPerTree    *decimal.Decimal `json:"kg_per_tree"`
	CostPerKg    *decimal.Decimal `json:"cost_per_kg"`
	RevenuePerKg *decimal.Decimal `json:"revenue_per_kg"`
}

type OrchardComparison struct {
	Period string       `json:"period"`
	Items  []OrchardRow `json:"items"`
	Total  OrchardRow   `json:"total"`
}

func ratio(a, b decimal.Decimal, places int32) *decimal.Decimal {
	if !b.IsPositive() {
		return nil
	}
	v := a.Div(b).Round(places)
	return &v
}

// yieldInScope: sản lượng thu hoạch đã xác nhận của một vườn trong kỳ.
func (s *Service) yieldInScope(ctx context.Context, farmID, orchardID uuid.UUID, sc *Scope) (decimal.Decimal, error) {
	var kg decimal.Decimal
	err := s.db.QueryRow(ctx, `SELECT COALESCE(sum(hi.weight_kg), 0) FROM harvests h
		JOIN harvest_items hi ON hi.harvest_id=h.id AND hi.deleted_at IS NULL
		WHERE h.farm_id=$1 AND h.orchard_id=$2 AND h.status='CONFIRMED' AND h.deleted_at IS NULL
		AND (h.crop_cycle_id = ANY($3) OR h.harvested_on BETWEEN $4::date AND $5::date)`,
		farmID, orchardID, sc.CycleIDs, sc.From, sc.To).Scan(&kg)
	return kg, err
}

// CompareOrchards: mỗi vườn một dòng theo cùng kiểu kỳ (kỳ "mùa vụ" là mùa vụ gần nhất của từng vườn).
// Chi phí đã gồm phần chi phí chung được phân bổ.
func (s *Service) CompareOrchards(ctx context.Context, farmID uuid.UUID, period, from, to string) (*OrchardComparison, error) {
	if period != "" && !periods[period] {
		return nil, httpx.Validation("Kỳ không hợp lệ", map[string]string{"period": "invalid"})
	}
	rows, err := s.db.Query(ctx, `SELECT o.id, o.name, o.area_ha, COALESCE((SELECT sum(tc.bearing_count) FROM orchard_blocks ob
			LEFT JOIN LATERAL (SELECT bearing_count FROM block_tree_counts t WHERE t.block_id=ob.id AND t.deleted_at IS NULL
				ORDER BY effective_date DESC, created_at DESC LIMIT 1) tc ON true
			WHERE ob.orchard_id=o.id AND ob.deleted_at IS NULL AND ob.status='ACTIVE'), 0)
		FROM orchards o WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND o.status <> 'ARCHIVED' ORDER BY o.name`, farmID)
	if err != nil {
		return nil, err
	}
	type orch struct {
		id    uuid.UUID
		name  string
		area  *decimal.Decimal
		trees int
	}
	list, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (orch, error) {
		var o orch
		err := r.Scan(&o.id, &o.name, &o.area, &o.trees)
		return o, err
	})
	if err != nil {
		return nil, err
	}
	out := &OrchardComparison{Period: period, Items: []OrchardRow{}, Total: OrchardRow{Name: "Tổng cộng"}}
	totalArea := decimal.Zero
	for _, o := range list {
		id := o.id
		sc, err := s.ResolveScope(ctx, farmID, &id, period, from, to)
		if err != nil {
			return nil, err
		}
		out.Period = sc.Period
		sum, err := s.Summary(ctx, farmID, sc)
		if err != nil {
			return nil, err
		}
		kg, err := s.yieldInScope(ctx, farmID, o.id, sc)
		if err != nil {
			return nil, err
		}
		row := OrchardRow{OrchardID: o.id, Name: o.name, PeriodLabel: sc.Label, AreaHa: o.area, BearingTrees: o.trees,
			RevenueVND: sum.RevenueVND, ExpenseVND: sum.ExpenseVND, ProfitVND: sum.ProfitVND, YieldKg: kg}
		fillRatios(&row)
		out.Items = append(out.Items, row)
		t := &out.Total
		t.RevenueVND, t.ExpenseVND, t.ProfitVND = t.RevenueVND.Add(row.RevenueVND), t.ExpenseVND.Add(row.ExpenseVND), t.ProfitVND.Add(row.ProfitVND)
		t.YieldKg, t.BearingTrees = t.YieldKg.Add(kg), t.BearingTrees+o.trees
		if o.area != nil {
			totalArea = totalArea.Add(*o.area)
		}
	}
	if totalArea.IsPositive() {
		out.Total.AreaHa = &totalArea
	}
	fillRatios(&out.Total)
	// Lãi trên mỗi ha cao trước; vườn chưa có diện tích xếp sau.
	sort.SliceStable(out.Items, func(i, j int) bool {
		a, b := out.Items[i].ProfitPerHa, out.Items[j].ProfitPerHa
		if a == nil || b == nil {
			return a != nil
		}
		return a.GreaterThan(*b)
	})
	return out, nil
}

func fillRatios(r *OrchardRow) {
	if r.AreaHa != nil {
		r.ProfitPerHa = ratio(r.ProfitVND, *r.AreaHa, 0)
	}
	r.KgPerTree = ratio(r.YieldKg, decimal.NewFromInt(int64(r.BearingTrees)), 1)
	r.CostPerKg = ratio(r.ExpenseVND, r.YieldKg, 0)
	r.RevenuePerKg = ratio(r.RevenueVND, r.YieldKg, 0)
}

// ---------------------------------------------------------------------------
// Vật tư đã dùng
// ---------------------------------------------------------------------------

type MaterialOrchard struct {
	OrchardID *uuid.UUID      `json:"orchard_id"`
	Name      string          `json:"name"`
	Quantity  decimal.Decimal `json:"base_quantity"`
	AmountVND decimal.Decimal `json:"amount_vnd"`
}

type MaterialRow struct {
	ProductID    uuid.UUID         `json:"product_id"`
	Name         string            `json:"name"`
	CategoryName string            `json:"category_name"`
	BaseUnitCode string            `json:"base_unit_code"`
	Quantity     decimal.Decimal   `json:"base_quantity"`
	AmountVND    decimal.Decimal   `json:"amount_vnd"`
	Percent      decimal.Decimal   `json:"percent"`
	ByOrchard    []MaterialOrchard `json:"by_orchard"`
}

type MaterialsReport struct {
	Scope      *Scope           `json:"scope"`
	TotalVND   decimal.Decimal  `json:"total_vnd"`
	Items      []MaterialRow    `json:"items"`
	ByCategory []CategoryAmount `json:"by_category"`
}

// Materials: vật tư xuất dùng trong kỳ theo sản phẩm (số lượng theo đơn vị gốc, giá trị theo giá bình quân lúc xuất).
func (s *Service) Materials(ctx context.Context, farmID uuid.UUID, sc *Scope) (*MaterialsReport, error) {
	w, wa := sc.where("it")
	cond, args := bind(w, wa, []any{farmID})
	rows, err := s.db.Query(ctx, `SELECT p.id, p.name, pc.name, u.code, it.orchard_id, COALESCE(o.name, 'Chung trang trại'),
			-sum(it.base_quantity), COALESCE(sum(it.amount_vnd), 0)
		FROM inventory_transactions it JOIN products p ON p.id=it.product_id JOIN product_categories pc ON pc.id=p.category_id
		JOIN units u ON u.id=p.base_unit_id LEFT JOIN orchards o ON o.id=it.orchard_id
		WHERE it.farm_id=$1 AND it.txn_type='ISSUE' AND it.deleted_at IS NULL AND `+cond+`
		GROUP BY p.id, p.name, pc.name, u.code, it.orchard_id, o.name ORDER BY p.name, o.name`, args...)
	if err != nil {
		return nil, err
	}
	out := &MaterialsReport{Scope: sc, Items: []MaterialRow{}, ByCategory: []CategoryAmount{}}
	idx := map[uuid.UUID]int{}
	cats := map[string]decimal.Decimal{}
	for rows.Next() {
		var pid uuid.UUID
		var name, cat, unit, oname string
		var oid *uuid.UUID
		var qty, amt decimal.Decimal
		if err := rows.Scan(&pid, &name, &cat, &unit, &oid, &oname, &qty, &amt); err != nil {
			rows.Close()
			return nil, err
		}
		i, ok := idx[pid]
		if !ok {
			i = len(out.Items)
			idx[pid] = i
			out.Items = append(out.Items, MaterialRow{ProductID: pid, Name: name, CategoryName: cat, BaseUnitCode: unit})
		}
		r := &out.Items[i]
		r.Quantity, r.AmountVND = r.Quantity.Add(qty), r.AmountVND.Add(amt)
		r.ByOrchard = append(r.ByOrchard, MaterialOrchard{OrchardID: oid, Name: oname, Quantity: qty, AmountVND: amt})
		out.TotalVND = out.TotalVND.Add(amt)
		cats[cat] = cats[cat].Add(amt)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	for i := range out.Items {
		if out.TotalVND.IsPositive() {
			out.Items[i].Percent = out.Items[i].AmountVND.Mul(hundred).Div(out.TotalVND).Round(1)
		}
	}
	sort.SliceStable(out.Items, func(i, j int) bool { return out.Items[i].AmountVND.GreaterThan(out.Items[j].AmountVND) })
	for k, v := range cats {
		out.ByCategory = append(out.ByCategory, CategoryAmount{Key: k, Name: k, AmountVND: v})
	}
	out.ByCategory = withPercent(out.ByCategory, out.TotalVND)
	return out, nil
}

// ---------------------------------------------------------------------------
// Nhân công
// ---------------------------------------------------------------------------

type LaborGroup struct {
	Key       string          `json:"key"`
	Name      string          `json:"name"`
	Workdays  decimal.Decimal `json:"workdays"`
	AmountVND decimal.Decimal `json:"amount_vnd"`
}

type LaborReport struct {
	Scope          *Scope           `json:"scope"`
	Workdays       decimal.Decimal  `json:"workdays"`
	AmountVND      decimal.Decimal  `json:"amount_vnd"`
	AvgRateVND     *decimal.Decimal `json:"avg_rate_vnd"` // tiền công bình quân một ngày công
	ByOrchard      []LaborGroup     `json:"by_orchard"`
	ByActivityType []LaborGroup     `json:"by_activity_type"`
	Monthly        []LaborGroup     `json:"monthly"`
}

// Labor: ngày công và tiền công trong kỳ. Ngày công của một hoạt động nhiều vườn được chia theo
// đúng tỷ lệ tiền công đã chia cho từng vườn khi xác nhận.
func (s *Service) Labor(ctx context.Context, farmID uuid.UUID, sc *Scope) (*LaborReport, error) {
	w, wa := sc.where("f")
	cond, args := bind(w, wa, []any{farmID})
	rows, err := s.db.Query(ctx, `SELECT COALESCE(f.orchard_id::text, ''), COALESCE(o.name, 'Chung trang trại'), at.code, at.name,
			to_char(f.occurred_on, 'YYYY-MM'), f.amount_vnd,
			CASE WHEN tot.amt > 0 THEN tot.days * f.amount_vnd / tot.amt ELSE tot.days END
		FROM financial_transactions f
		JOIN farm_activities a ON a.id=f.source_id
		JOIN activity_types at ON at.id=a.activity_type_id
		JOIN (SELECT activity_id, sum(workdays) AS days, sum(amount_vnd) AS amt FROM activity_labors WHERE deleted_at IS NULL
			GROUP BY activity_id) tot ON tot.activity_id=a.id
		LEFT JOIN orchards o ON o.id=f.orchard_id
		WHERE f.farm_id=$1 AND f.source_type='activity' AND f.category='LABOR' AND f.status='CONFIRMED' AND f.deleted_at IS NULL
			AND `+cond, args...)
	if err != nil {
		return nil, err
	}
	out := &LaborReport{Scope: sc, ByOrchard: []LaborGroup{}, ByActivityType: []LaborGroup{}, Monthly: []LaborGroup{}}
	add := func(list *[]LaborGroup, key, name string, days, amt decimal.Decimal) {
		for i := range *list {
			if (*list)[i].Key == key {
				(*list)[i].Workdays = (*list)[i].Workdays.Add(days)
				(*list)[i].AmountVND = (*list)[i].AmountVND.Add(amt)
				return
			}
		}
		*list = append(*list, LaborGroup{Key: key, Name: name, Workdays: days, AmountVND: amt})
	}
	for rows.Next() {
		var oid, oname, tcode, tname, month string
		var amt, days decimal.Decimal
		if err := rows.Scan(&oid, &oname, &tcode, &tname, &month, &amt, &days); err != nil {
			rows.Close()
			return nil, err
		}
		add(&out.ByOrchard, oid, oname, days, amt)
		add(&out.ByActivityType, tcode, tname, days, amt)
		add(&out.Monthly, month, month[5:]+"/"+month[:4], days, amt)
		out.Workdays, out.AmountVND = out.Workdays.Add(days), out.AmountVND.Add(amt)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	for _, l := range [][]LaborGroup{out.ByOrchard, out.ByActivityType, out.Monthly} {
		for i := range l {
			l[i].Workdays = l[i].Workdays.Round(2)
		}
	}
	out.Workdays = out.Workdays.Round(2)
	out.AvgRateVND = ratio(out.AmountVND, out.Workdays, 0)
	byAmount := func(l []LaborGroup) {
		sort.SliceStable(l, func(i, j int) bool { return l[i].AmountVND.GreaterThan(l[j].AmountVND) })
	}
	byAmount(out.ByOrchard)
	byAmount(out.ByActivityType)
	sort.Slice(out.Monthly, func(i, j int) bool { return out.Monthly[i].Key < out.Monthly[j].Key })
	return out, nil
}

// ---------------------------------------------------------------------------
// Bán hàng
// ---------------------------------------------------------------------------

type SalesGroup struct {
	Key        string           `json:"key"`
	Name       string           `json:"name"`
	SaleCount  int              `json:"sale_count"`
	WeightKg   decimal.Decimal  `json:"weight_kg"`
	AmountVND  decimal.Decimal  `json:"amount_vnd"`
	AvgPriceKg *decimal.Decimal `json:"avg_price_per_kg"` // chỉ tính phần bán theo kg
}

type SalesReport struct {
	Scope        *Scope          `json:"scope"`
	SaleCount    int             `json:"sale_count"`
	AmountVND    decimal.Decimal `json:"amount_vnd"`
	WeightKg     decimal.Decimal `json:"weight_kg"`
	LumpSumCount int             `json:"lump_sum_count"`
	LumpSumVND   decimal.Decimal `json:"lump_sum_vnd"`
	ByBuyer      []SalesGroup    `json:"by_buyer"`
	ByGrade      []SalesGroup    `json:"by_grade"`
	Monthly      []SalesGroup    `json:"monthly"`
}

// Sales: phiếu bán đã xác nhận trong kỳ theo người mua, loại hàng và tháng; giá bình quân/kg.
func (s *Service) Sales(ctx context.Context, farmID uuid.UUID, sc *Scope) (*SalesReport, error) {
	cond := `s.sold_on BETWEEN $2::date AND $3::date`
	if sc.Period == "season" && len(sc.CycleIDs) > 0 {
		cond = `(s.crop_cycle_id = ANY($5) OR (s.crop_cycle_id IS NULL AND s.sold_on BETWEEN $2::date AND $3::date))`
	}
	base := `FROM sales s WHERE s.farm_id=$1 AND s.status='CONFIRMED' AND s.deleted_at IS NULL
		AND ($4::uuid IS NULL OR s.orchard_id=$4) AND ` + cond
	args := []any{farmID, sc.From, sc.To, sc.OrchardID, sc.CycleIDs}
	if !(sc.Period == "season" && len(sc.CycleIDs) > 0) {
		base += ` AND ($5::uuid[] IS NULL OR true)` // $5 phải xuất hiện để pgx biết kiểu
	}
	out := &SalesReport{Scope: sc, ByBuyer: []SalesGroup{}, ByGrade: []SalesGroup{}, Monthly: []SalesGroup{}}
	if err := s.db.QueryRow(ctx, `SELECT count(*), COALESCE(sum(s.total_vnd), 0),
			count(*) FILTER (WHERE s.sale_type='LUMP_SUM'), COALESCE(sum(s.total_vnd) FILTER (WHERE s.sale_type='LUMP_SUM'), 0) `+base, args...).
		Scan(&out.SaleCount, &out.AmountVND, &out.LumpSumCount, &out.LumpSumVND); err != nil {
		return nil, err
	}
	scan := func(q string) ([]SalesGroup, error) {
		rows, err := s.db.Query(ctx, q, args...)
		if err != nil {
			return nil, err
		}
		list, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (SalesGroup, error) {
			var g SalesGroup
			var kgAmount decimal.Decimal
			err := r.Scan(&g.Key, &g.Name, &g.SaleCount, &g.WeightKg, &g.AmountVND, &kgAmount)
			g.AvgPriceKg = ratio(kgAmount, g.WeightKg, 0)
			return g, err
		})
		if list == nil {
			list = []SalesGroup{}
		}
		return list, err
	}
	var err error
	// Người mua: gộp người mua đã gộp vào bản chính; phiếu không ghi người mua thành một nhóm.
	out.ByBuyer, err = scan(`SELECT COALESCE(COALESCE(b.merged_into_id, s.buyer_id)::text, ''), COALESCE(pb.name, 'Chưa ghi tên'),
			count(DISTINCT s.id), COALESCE(sum(si.kg), 0), sum(s.total_vnd), COALESCE(sum(si.amt), 0)
		FROM (SELECT s.* ` + base + `) s
		LEFT JOIN buyers b ON b.id=s.buyer_id LEFT JOIN buyers pb ON pb.id=COALESCE(b.merged_into_id, s.buyer_id)
		LEFT JOIN LATERAL (SELECT sum(weight_kg) AS kg, sum(amount_vnd) AS amt FROM sale_items
			WHERE sale_id=s.id AND deleted_at IS NULL AND weight_kg IS NOT NULL AND s.sale_type='BY_WEIGHT') si ON true
		GROUP BY 1, 2 ORDER BY 5 DESC`)
	if err != nil {
		return nil, err
	}
	out.ByGrade, err = scan(`SELECT COALESCE(si.grade_id::text, ''), COALESCE(g.name, 'Không phân loại'), count(DISTINCT s.id),
			COALESCE(sum(si.weight_kg), 0), sum(si.amount_vnd), COALESCE(sum(si.amount_vnd) FILTER (WHERE si.weight_kg IS NOT NULL), 0)
		FROM (SELECT s.* ` + base + `) s JOIN sale_items si ON si.sale_id=s.id AND si.deleted_at IS NULL
		LEFT JOIN harvest_grades g ON g.id=si.grade_id
		WHERE s.sale_type='BY_WEIGHT'
		GROUP BY 1, 2 ORDER BY 5 DESC`)
	if err != nil {
		return nil, err
	}
	out.Monthly, err = scan(`SELECT to_char(s.sold_on, 'YYYY-MM'), to_char(s.sold_on, 'MM/YYYY'), count(*),
			COALESCE(sum(si.kg), 0), sum(s.total_vnd), COALESCE(sum(si.amt), 0)
		FROM (SELECT s.* ` + base + `) s
		LEFT JOIN LATERAL (SELECT sum(weight_kg) AS kg, sum(amount_vnd) AS amt FROM sale_items
			WHERE sale_id=s.id AND deleted_at IS NULL AND weight_kg IS NOT NULL AND s.sale_type='BY_WEIGHT') si ON true
		GROUP BY 1, 2 ORDER BY 1`)
	if err != nil {
		return nil, err
	}
	for _, g := range out.ByBuyer {
		out.WeightKg = out.WeightKg.Add(g.WeightKg)
	}
	return out, nil
}
