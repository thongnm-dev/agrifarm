package finance

import (
	"testing"

	"github.com/shopspring/decimal"
)

func TestPctChange(t *testing.T) {
	d := decimal.RequireFromString
	if v := pctChange(d("150"), d("100")); v == nil || !v.Equal(d("50")) {
		t.Fatalf("150 vs 100 = %v", v)
	}
	// Lỗ giảm từ -100 xuống -50 là tốt lên 50%.
	if v := pctChange(d("-50"), d("-100")); v == nil || !v.Equal(d("50")) {
		t.Fatalf("-50 vs -100 = %v", v)
	}
	if pctChange(d("10"), decimal.Zero) != nil {
		t.Fatal("previous zero must be empty")
	}
	if pctChangeOpt(nil, &[]decimal.Decimal{d("1")}[0]) != nil {
		t.Fatal("nil current must be empty")
	}
}

func TestCostDrivers(t *testing.T) {
	d := decimal.RequireFromString
	names := map[string]string{"A": "A", "B": "B", "C": "C", "D": "D"}
	cur := map[string]decimal.Decimal{"A": d("100"), "B": d("50"), "C": d("10"), "D": d("5")}
	prev := map[string]decimal.Decimal{"A": d("100"), "B": d("10"), "C": d("70"), "E": d("30")}
	got := costDrivers(names, cur, map[string]string{"A": "A", "B": "B", "C": "C", "E": "E"}, prev)
	if len(got) != maxDrivers {
		t.Fatalf("len = %d: %v", len(got), got)
	}
	// C giảm 60, B tăng 40, E mất 30; A không đổi bị bỏ, D (+5) ngoài top 3.
	if got[0].Key != "C" || got[1].Key != "B" || got[2].Key != "E" {
		t.Fatalf("order = %v", got)
	}
	if !got[0].DeltaVND.Equal(d("-60")) || !got[2].CurrentVND.IsZero() {
		t.Fatalf("values = %v", got)
	}
}

func TestBenchmarkWeighted(t *testing.T) {
	d := decimal.RequireFromString
	area := d("1")
	items := []SeasonMetrics{
		{SeasonBrief: SeasonBrief{Status: "CLOSED", ExpenseVND: d("100"), RevenueVND: d("300"), ProfitVND: d("200"), YieldKg: d("10")},
			BearingTrees: 5, AreaHa: &area},
		{SeasonBrief: SeasonBrief{Status: "CLOSED", ExpenseVND: d("300"), RevenueVND: d("300"), ProfitVND: d("0"), YieldKg: d("10")},
			BearingTrees: 5, AreaHa: &area},
		{SeasonBrief: SeasonBrief{Status: "OPEN", ExpenseVND: d("999"), YieldKg: d("1")}},
	}
	b := benchmark(items)
	if b.ClosedSeasons != 2 || !b.CostPerKg.Equal(d("20")) || !b.KgPerTree.Equal(d("2")) || !b.ProfitPerHa.Equal(d("100")) {
		t.Fatalf("benchmark = %+v", b)
	}
}
