package inventory

import (
	"testing"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"
)

func d(s string) decimal.Decimal   { return decimal.RequireFromString(s) }
func dp(s string) *decimal.Decimal { v := d(s); return &v }

func mv(t, qty string, amount *decimal.Decimal) Movement {
	return Movement{ID: uuid.New(), Type: t, Qty: d(qty), Amount: amount}
}

func TestRecostWeightedAverage(t *testing.T) {
	moves := []Movement{
		mv("RECEIPT", "100", dp("2500000")), // 100 kg × 25.000
		mv("ISSUE", "-40", nil),             // 40 kg × 25.000 = 1.000.000
		mv("RECEIPT", "60", dp("1680000")),  // 60 × 28.000 → BQ (60×25.000 + 1.680.000)/120 = 26.500
		mv("ISSUE", "-20", nil),             // 20 × 26.500 = 530.000
	}
	r := Recost(moves)
	if !r.Qty.Equal(d("100")) || !r.AvgCost.Equal(d("26500")) || !r.Value.Equal(d("2650000")) {
		t.Fatalf("qty=%s avg=%s value=%s", r.Qty, r.AvgCost, r.Value)
	}
	if len(r.Changed) != 2 || !r.Changed[0].Amount.Equal(d("1000000")) || !r.Changed[1].Amount.Equal(d("530000")) {
		t.Fatalf("unexpected issue amounts %+v", r.Changed)
	}
}

func TestRecostNegativeStockUsesLaterReceipt(t *testing.T) {
	// Dùng trước khi nhập phiếu mua: tạm tính theo giá lần nhập sau.
	moves := []Movement{
		mv("ISSUE", "-125", nil),
		mv("RECEIPT", "500", dp("500000")), // 1.000 đ/g
	}
	r := Recost(moves)
	if !r.Changed[0].Amount.Equal(d("125000")) || !r.Qty.Equal(d("375")) {
		t.Fatalf("amount=%s qty=%s", r.Changed[0].Amount, r.Qty)
	}
}

func TestRecostLockedKeepsCost(t *testing.T) {
	locked := Movement{ID: uuid.New(), Type: "ISSUE", Qty: d("-10"), UnitCost: dp("20000"), Amount: dp("200000"), Locked: true}
	r := Recost([]Movement{mv("RECEIPT", "10", dp("300000")), locked})
	if len(r.Changed) != 0 {
		t.Fatalf("locked movement must not change: %+v", r.Changed)
	}
}

func TestRecostAdjustment(t *testing.T) {
	r := Recost([]Movement{mv("OPENING", "50", dp("1000000")), mv("ADJUSTMENT", "-5", nil)})
	if !r.Changed[0].Amount.Equal(d("-100000")) || !r.Qty.Equal(d("45")) {
		t.Fatalf("amount=%s qty=%s", r.Changed[0].Amount, r.Qty)
	}
}

func TestSuggestBaseUnit(t *testing.T) {
	cases := map[[2]string]string{
		{"PESTICIDE", "WG"}: "g", {"PESTICIDE", "ec"}: "ml", {"PESTICIDE", ""}: "ml",
		{"FERTILIZER", ""}: "kg", {"TOOL", ""}: "cai",
	}
	for in, want := range cases {
		if got := SuggestBaseUnit(in[0], in[1]); got != want {
			t.Errorf("SuggestBaseUnit(%v)=%s want %s", in, got, want)
		}
	}
}
