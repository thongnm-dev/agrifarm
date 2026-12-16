package finance

import (
	"strings"
	"testing"

	"github.com/shopspring/decimal"
)

func series(n int) []TrendPoint {
	pts := make([]TrendPoint, n)
	for i := range pts {
		y, m := 2025+i/12, i%12+1
		pts[i] = TrendPoint{Month: decimal.NewFromInt(int64(y)).String() + "-" + map[bool]string{true: "0", false: ""}[m < 10] +
			decimal.NewFromInt(int64(m)).String(), ByCategory: map[string]decimal.Decimal{}}
	}
	return pts
}

func TestDetectExpenseSpikeSameMonthLastYear(t *testing.T) {
	pts := series(24)
	d := decimal.RequireFromString
	pts[2].ByCategory["FUEL"] = d("2000000")  // 03/2025
	pts[14].ByCategory["FUEL"] = d("3500000") // 03/2026: +75% → bất thường
	pts[15].ByCategory["FUEL"] = d("1500000") // 04/2026: không có năm trước, chưa đủ 3 tháng làm mốc
	pts[3].ByCategory["LABOR"] = d("1000000")
	pts[15].ByCategory["LABOR"] = d("1400000") // +40% → chưa tới ngưỡng
	got := detectAnomalies(pts, map[string]string{"FUEL": "Xăng dầu", "LABOR": "Nhân công"})
	if len(got) != 1 {
		t.Fatalf("anomalies = %+v", got)
	}
	a := got[0]
	if a.Month != "2026-03" || a.Key != "FUEL" || a.Baseline != "SAME_MONTH_LAST_YEAR" || !a.ChangePct.Equal(d("75")) || a.Severity != "MEDIUM" {
		t.Fatalf("anomaly = %+v", a)
	}
	if !strings.Contains(a.Message, "Xăng dầu tháng 03/2026") || !strings.Contains(a.Message, "3.5 triệu") {
		t.Fatalf("message = %s", a.Message)
	}
}

func TestDetectExpenseSpikeMedianAndMinDelta(t *testing.T) {
	pts := series(24)
	d := decimal.RequireFromString
	for i := 14; i < 20; i++ {
		pts[i].ByCategory["ELECTRICITY"] = d("400000")
	}
	pts[20].ByCategory["ELECTRICITY"] = d("1200000") // ×3 nhưng chỉ chênh 800 nghìn → bỏ qua
	pts[21].ByCategory["ELECTRICITY"] = d("1600000") // ×4, chênh 1,2 triệu → HIGH
	got := detectAnomalies(pts, map[string]string{"ELECTRICITY": "Điện"})
	if len(got) != 1 || got[0].Month != "2026-10" || got[0].Baseline != "MEDIAN_6M" || got[0].Severity != "HIGH" {
		t.Fatalf("anomalies = %+v", got)
	}
}

func TestDetectPriceDrop(t *testing.T) {
	pts := series(24)
	d := decimal.RequireFromString
	set := func(i int, kg, amt string) {
		pts[i].SoldKg, pts[i].SoldKgVND = d(kg), d(amt)
		pts[i].AvgPriceKg = ratio(d(amt), d(kg), 0)
	}
	set(14, "1000", "90000000")
	set(15, "1000", "70000000") // TB một tháng trước: chưa đủ 2 tháng làm mốc
	set(16, "1000", "60000000") // TB 80.000 → 60.000 < 68.000 → giảm 25%
	got := detectAnomalies(pts, map[string]string{})
	if len(got) != 1 || got[0].Kind != "PRICE_DROP" || got[0].Month != "2026-05" || !got[0].ChangePct.Equal(d("-25")) {
		t.Fatalf("anomalies = %+v", got)
	}
}

func TestYearOverYear(t *testing.T) {
	d := decimal.RequireFromString
	pts := series(24)
	pts[0].ExpenseVND, pts[12].ExpenseVND = d("100"), d("150")
	y := yearOverYear(pts)
	if !y.Complete || !y.ExpensePct.Equal(d("50")) || y.RevenuePct != nil || y.CurrentFrom != "2026-01" || y.PreviousTo != "2025-12" {
		t.Fatalf("yoy = %+v", y)
	}
	if yearOverYear(series(18)).Complete {
		t.Fatal("18 months cannot be complete")
	}
}
