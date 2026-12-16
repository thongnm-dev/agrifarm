package finance

import (
	"context"
	"errors"
	"sort"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Phân tích mùa vụ (Phase 5): so sánh nhiều mùa vụ theo chi phí, năng suất và hiệu quả.
// Cùng quy tắc với báo cáo mùa vụ (Phase 1b): chỉ bản ghi đã xác nhận, chi phí đã gồm phần chi phí
// chung được phân bổ, giá thành/kg chỉ có khi mùa vụ đã có sản lượng.

const (
	defaultSeasonLimit = 12
	maxSeasonLimit     = 30
	maxDrivers         = 3
)

type SeasonMetrics struct {
	SeasonBrief
	AreaHa       *decimal.Decimal `json:"area_ha"`
	BearingTrees int              `json:"bearing_trees"` // số cây cho trái ghi gần nhất tính đến cuối mùa vụ (chưa có thì lấy lần ghi đầu tiên)
	DurationDays int              `json:"duration_days"`
	MaterialVND  decimal.Decimal  `json:"material_vnd"`
	LaborVND     decimal.Decimal  `json:"labor_vnd"`
	OtherVND     decimal.Decimal  `json:"other_expense_vnd"`
	KgPerTree    *decimal.Decimal `json:"kg_per_tree"`
	KgPerHa      *decimal.Decimal `json:"kg_per_ha"`
	ProfitPerHa  *decimal.Decimal `json:"profit_per_ha"`
	CostPerTree  *decimal.Decimal `json:"cost_per_tree"`
	CostPerHa    *decimal.Decimal `json:"cost_per_ha"`
	RevenuePerKg *decimal.Decimal `json:"revenue_per_kg"`
	// Lợi nhuận trên chi phí (%): mỗi 100 đồng chi phí thu về bao nhiêu đồng lãi.
	ReturnPct  *decimal.Decimal  `json:"return_pct"`
	ByCategory []CategoryAmount  `json:"by_category"`
	Change     *SeasonChange     `json:"change"` // so với mùa vụ liền trước của cùng vườn
	categories map[string]string // key → tên, để tính yếu tố thay đổi
	catAmounts map[string]decimal.Decimal
}

// SeasonChange: chênh lệch so với mùa vụ liền trước của cùng vườn (ADR-017 quy tắc 10).
type SeasonChange struct {
	PrevCycleID   uuid.UUID        `json:"prev_crop_cycle_id"`
	PrevCycleName string           `json:"prev_crop_cycle_name"`
	ExpensePct    *decimal.Decimal `json:"expense_pct"`
	RevenuePct    *decimal.Decimal `json:"revenue_pct"`
	ProfitPct     *decimal.Decimal `json:"profit_pct"`
	YieldPct      *decimal.Decimal `json:"yield_pct"`
	CostPerKgPct  *decimal.Decimal `json:"cost_per_kg_pct"`
	KgPerTreePct  *decimal.Decimal `json:"kg_per_tree_pct"`
	// Các nhóm chi phí thay đổi nhiều nhất (theo giá trị tuyệt đối).
	Drivers []CostDriver `json:"drivers"`
}

type CostDriver struct {
	Key         string          `json:"key"`
	Name        string          `json:"name"`
	CurrentVND  decimal.Decimal `json:"current_vnd"`
	PreviousVND decimal.Decimal `json:"previous_vnd"`
	DeltaVND    decimal.Decimal `json:"delta_vnd"`
}

// Benchmark: mức trung bình của các mùa vụ đã kết thúc trong danh sách, để đặt từng vụ vào bối cảnh.
type Benchmark struct {
	ClosedSeasons int              `json:"closed_seasons"`
	CostPerKg     *decimal.Decimal `json:"cost_per_kg"`
	KgPerTree     *decimal.Decimal `json:"kg_per_tree"`
	ProfitPerHa   *decimal.Decimal `json:"profit_per_ha"`
	RevenuePerKg  *decimal.Decimal `json:"revenue_per_kg"`
}

type SeasonAnalytics struct {
	Items     []SeasonMetrics `json:"items"`
	Benchmark Benchmark       `json:"benchmark"`
	Notes     []string        `json:"notes"`
}

// pctChange: (cur - prev) / |prev| × 100, làm tròn 1 chữ số; trống khi kỳ trước bằng 0.
func pctChange(cur, prev decimal.Decimal) *decimal.Decimal {
	if prev.IsZero() {
		return nil
	}
	v := cur.Sub(prev).Mul(hundred).Div(prev.Abs()).Round(1)
	return &v
}

func pctChangeOpt(cur, prev *decimal.Decimal) *decimal.Decimal {
	if cur == nil || prev == nil {
		return nil
	}
	return pctChange(*cur, *prev)
}

// SeasonAnalytics: tối đa limit mùa vụ gần nhất (một vườn hoặc cả trang trại), mới nhất trước.
// Mùa vụ liền trước của cùng vườn luôn được tính để so sánh, kể cả khi nằm ngoài giới hạn.
func (s *Service) SeasonAnalytics(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID, limit int) (*SeasonAnalytics, error) {
	if limit <= 0 {
		limit = defaultSeasonLimit
	}
	if limit > maxSeasonLimit {
		return nil, httpx.Validation("Tối đa 30 mùa vụ", map[string]string{"limit": "max_30"})
	}
	if orchardID != nil {
		if err := dbutil.EnsureInFarm(ctx, s.db, "orchards", farmID, *orchardID, "orchard_id"); err != nil {
			return nil, err
		}
	}
	if err := s.AllocatePending(ctx, farmID); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT c.id, c.orchard_id, c.name, c.status, o.name, c.start_date::text, c.end_date::text
		FROM crop_cycles c JOIN orchards o ON o.id=c.orchard_id AND o.deleted_at IS NULL
		WHERE c.farm_id=$1 AND c.deleted_at IS NULL AND ($2::uuid IS NULL OR c.orchard_id=$2)
		ORDER BY c.start_date DESC, o.name LIMIT $3`, farmID, orchardID, limit)
	if err != nil {
		return nil, err
	}
	cycles, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (cycleRow, error) {
		var c cycleRow
		err := r.Scan(&c.id, &c.orchardID, &c.name, &c.status, &c.orchName, &c.start, &c.end)
		return c, err
	})
	if err != nil {
		return nil, err
	}
	out := &SeasonAnalytics{Items: []SeasonMetrics{}, Notes: []string{
		"Chỉ gồm bản ghi đã xác nhận. Chi phí đã gồm phần chi phí chung được phân bổ.",
		"Số cây cho trái lấy theo lần ghi gần nhất tính đến cuối mùa vụ; diện tích lấy theo diện tích hiện tại của vườn.",
	}}
	cache := map[uuid.UUID]*SeasonMetrics{}
	for i := range cycles {
		m, err := s.seasonMetrics(ctx, farmID, &cycles[i], cache)
		if err != nil {
			return nil, err
		}
		prev, err := s.previousCycle(ctx, farmID, &cycles[i])
		if err != nil {
			return nil, err
		}
		if prev != nil {
			pm, err := s.seasonMetrics(ctx, farmID, prev, cache)
			if err != nil {
				return nil, err
			}
			m.Change = compareSeasons(m, pm)
		}
		out.Items = append(out.Items, *m)
	}
	out.Benchmark = benchmark(out.Items)
	return out, nil
}

func (s *Service) previousCycle(ctx context.Context, farmID uuid.UUID, c *cycleRow) (*cycleRow, error) {
	var p cycleRow
	err := s.db.QueryRow(ctx, `SELECT c.id, c.orchard_id, c.name, c.status, o.name, c.start_date::text, c.end_date::text
		FROM crop_cycles c JOIN orchards o ON o.id=c.orchard_id
		WHERE c.orchard_id=$1 AND c.farm_id=$2 AND c.deleted_at IS NULL AND c.start_date < $3::date
		ORDER BY c.start_date DESC LIMIT 1`, c.orchardID, farmID, c.start).
		Scan(&p.id, &p.orchardID, &p.name, &p.status, &p.orchName, &p.start, &p.end)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &p, nil
}

func (s *Service) seasonMetrics(ctx context.Context, farmID uuid.UUID, c *cycleRow, cache map[uuid.UUID]*SeasonMetrics) (*SeasonMetrics, error) {
	if m, ok := cache[c.id]; ok {
		cp := *m
		return &cp, nil
	}
	sc := s.cycleScope(c)
	rep, err := s.Report(ctx, farmID, sc)
	if err != nil {
		return nil, err
	}
	cats, err := s.expenseCategories(ctx, farmID, sc)
	if err != nil {
		return nil, err
	}
	kg, err := s.yieldKg(ctx, c.id)
	if err != nil {
		return nil, err
	}
	var area *decimal.Decimal
	var trees int
	if err := s.db.QueryRow(ctx, `SELECT o.area_ha, COALESCE((SELECT sum(tc.bearing_count) FROM orchard_blocks ob
			LEFT JOIN LATERAL (SELECT bearing_count FROM block_tree_counts t WHERE t.block_id=ob.id AND t.deleted_at IS NULL
				ORDER BY (t.effective_date <= $2::date) DESC, CASE WHEN t.effective_date <= $2::date THEN t.effective_date END DESC,
					t.effective_date, t.created_at DESC LIMIT 1) tc ON true
			WHERE ob.orchard_id=o.id AND ob.deleted_at IS NULL AND ob.status='ACTIVE'), 0)
		FROM orchards o WHERE o.id=$1`, c.orchardID, sc.To).Scan(&area, &trees); err != nil {
		return nil, err
	}
	from, _ := time.Parse(time.DateOnly, sc.From)
	to, _ := time.Parse(time.DateOnly, sc.To)
	m := &SeasonMetrics{
		SeasonBrief: SeasonBrief{
			CycleID: c.id, CycleName: c.name, Status: c.status, OrchardID: c.orchardID, OrchardName: c.orchName,
			StartDate: c.start, EndDate: c.end, ExpenseVND: rep.ExpenseVND, RevenueVND: rep.RevenueVND,
			ProfitVND: rep.ProfitVND, YieldKg: kg, CostPerKg: perKg(rep.ExpenseVND, kg),
		},
		AreaHa: area, BearingTrees: trees, DurationDays: int(to.Sub(from).Hours()/24) + 1,
		MaterialVND: rep.MaterialVND, LaborVND: rep.LaborVND, OtherVND: rep.OtherExpenseVND,
		RevenuePerKg: perKg(rep.RevenueVND, kg), ByCategory: rep.ByCategory,
		categories: map[string]string{}, catAmounts: map[string]decimal.Decimal{},
	}
	for _, ca := range cats {
		m.categories[ca.Key] = ca.Name
		m.catAmounts[ca.Key] = ca.AmountVND
	}
	treesD := decimal.NewFromInt(int64(trees))
	m.KgPerTree = ratio(kg, treesD, 1)
	m.CostPerTree = ratio(rep.ExpenseVND, treesD, 0)
	if area != nil {
		m.KgPerHa = ratio(kg, *area, 0)
		m.ProfitPerHa = ratio(rep.ProfitVND, *area, 0)
		m.CostPerHa = ratio(rep.ExpenseVND, *area, 0)
	}
	if rep.ExpenseVND.IsPositive() {
		v := rep.ProfitVND.Mul(hundred).Div(rep.ExpenseVND).Round(1)
		m.ReturnPct = &v
	}
	cache[c.id] = m
	cp := *m
	return &cp, nil
}

// expenseCategories: chi phí theo từng nhóm (không gộp "Khác") để tìm nhóm thay đổi nhiều nhất.
func (s *Service) expenseCategories(ctx context.Context, farmID uuid.UUID, sc *Scope) ([]CategoryAmount, error) {
	cond, args := sc.where("f")
	c, a := bind(cond, args, []any{farmID})
	rows, err := s.db.Query(ctx, `SELECT CASE WHEN f.category='MATERIAL' THEN 'MATERIAL:' || COALESCE(pc.code, pc.id::text) ELSE f.category END,
		CASE WHEN f.category='MATERIAL' THEN COALESCE(pc.name, 'Vật tư') ELSE f.category END, sum(f.amount_vnd)
		FROM `+ledgerSQL+` f
		LEFT JOIN inventory_transactions it ON f.source_type='inventory_txn' AND it.id=f.source_id
		LEFT JOIN products p ON p.id=it.product_id
		LEFT JOIN product_categories pc ON pc.id=p.category_id
		WHERE f.farm_id=$1 AND f.kind='EXPENSE' AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND `+c+`
		GROUP BY 1, 2`, a...)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (CategoryAmount, error) {
		var ca CategoryAmount
		err := r.Scan(&ca.Key, &ca.Name, &ca.AmountVND)
		if ca.Key == ca.Name {
			ca.Name = CategoryName(ca.Key)
		}
		return ca, err
	})
}

func compareSeasons(cur, prev *SeasonMetrics) *SeasonChange {
	ch := &SeasonChange{
		PrevCycleID: prev.CycleID, PrevCycleName: prev.CycleName,
		ExpensePct: pctChange(cur.ExpenseVND, prev.ExpenseVND), RevenuePct: pctChange(cur.RevenueVND, prev.RevenueVND),
		ProfitPct: pctChange(cur.ProfitVND, prev.ProfitVND), YieldPct: pctChange(cur.YieldKg, prev.YieldKg),
		CostPerKgPct: pctChangeOpt(cur.CostPerKg, prev.CostPerKg), KgPerTreePct: pctChangeOpt(cur.KgPerTree, prev.KgPerTree),
	}
	ch.Drivers = costDrivers(cur.categories, cur.catAmounts, prev.categories, prev.catAmounts)
	return ch
}

// costDrivers: tối đa 3 nhóm chi phí chênh lệch lớn nhất giữa hai mùa vụ (bỏ nhóm không đổi).
func costDrivers(curNames map[string]string, cur map[string]decimal.Decimal, prevNames map[string]string, prev map[string]decimal.Decimal) []CostDriver {
	keys := map[string]string{}
	for k, n := range prevNames {
		keys[k] = n
	}
	for k, n := range curNames {
		keys[k] = n
	}
	out := []CostDriver{}
	for k, n := range keys {
		d := CostDriver{Key: k, Name: n, CurrentVND: cur[k], PreviousVND: prev[k]}
		d.DeltaVND = d.CurrentVND.Sub(d.PreviousVND)
		if d.DeltaVND.IsZero() {
			continue
		}
		out = append(out, d)
	}
	sort.Slice(out, func(i, j int) bool {
		a, b := out[i].DeltaVND.Abs(), out[j].DeltaVND.Abs()
		if a.Equal(b) {
			return out[i].Key < out[j].Key
		}
		return a.GreaterThan(b)
	})
	if len(out) > maxDrivers {
		out = out[:maxDrivers]
	}
	return out
}

// benchmark: bình quân gia quyền trên các mùa vụ đã kết thúc (tổng chi / tổng kg, ...), không phải trung bình các tỷ lệ.
func benchmark(items []SeasonMetrics) Benchmark {
	var b Benchmark
	var exp, rev, kg, trees, profitArea, area decimal.Decimal
	var kgWithTrees decimal.Decimal
	for _, m := range items {
		if m.Status != "CLOSED" {
			continue
		}
		b.ClosedSeasons++
		if m.YieldKg.IsPositive() {
			exp, rev, kg = exp.Add(m.ExpenseVND), rev.Add(m.RevenueVND), kg.Add(m.YieldKg)
		}
		if m.BearingTrees > 0 {
			trees = trees.Add(decimal.NewFromInt(int64(m.BearingTrees)))
			kgWithTrees = kgWithTrees.Add(m.YieldKg)
		}
		if m.AreaHa != nil && m.AreaHa.IsPositive() {
			area, profitArea = area.Add(*m.AreaHa), profitArea.Add(m.ProfitVND)
		}
	}
	b.CostPerKg = ratio(exp, kg, 0)
	b.RevenuePerKg = ratio(rev, kg, 0)
	b.KgPerTree = ratio(kgWithTrees, trees, 1)
	b.ProfitPerHa = ratio(profitArea, area, 0)
	return b
}
