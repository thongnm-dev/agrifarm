package finance

import (
	"testing"

	"github.com/shopspring/decimal"
)

func TestTopCategoriesMergesRest(t *testing.T) {
	var items []CategoryAmount
	total := decimal.Zero
	for i, v := range []int64{50, 10, 20, 5, 5, 4, 6} {
		amt := decimal.NewFromInt(v)
		items = append(items, CategoryAmount{Key: string(rune('A' + i)), Name: string(rune('A' + i)), AmountVND: amt})
		total = total.Add(amt)
	}
	got := topCategories(items, total)
	if len(got) != maxCategories {
		t.Fatalf("len = %d", len(got))
	}
	if got[0].Name != "A" || got[1].Name != "C" || got[2].Name != "B" || got[3].Name != "G" {
		t.Fatalf("order %v", got)
	}
	last := got[len(got)-1]
	if last.Name != "Khác" || !last.AmountVND.Equal(decimal.NewFromInt(14)) {
		t.Fatalf("rest = %v", last)
	}
	sum := decimal.Zero
	for _, c := range got {
		sum = sum.Add(c.AmountVND)
	}
	if !sum.Equal(total) {
		t.Fatalf("sum %v != total %v", sum, total)
	}
	if !got[0].Percent.Equal(decimal.NewFromInt(50)) {
		t.Fatalf("percent %v", got[0].Percent)
	}
}

func TestCategoryName(t *testing.T) {
	for code, want := range map[string]string{"MATERIAL": "Vật tư", "ELECTRICITY": "Điện", "SALE": "Bán sầu riêng", "XYZ": "XYZ"} {
		if got := CategoryName(code); got != want {
			t.Errorf("%s = %s", code, got)
		}
	}
	if manualCategory("EXPENSE", "MATERIAL") || manualCategory("REVENUE", "ELECTRICITY") || !manualCategory("REVENUE", "OTHER_INCOME") {
		t.Fatal("manual category rules")
	}
}
