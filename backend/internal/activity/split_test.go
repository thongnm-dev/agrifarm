package activity

import (
	"testing"

	"github.com/shopspring/decimal"
)

func TestSplitKeepsTotal(t *testing.T) {
	w := []decimal.Decimal{decimal.NewFromInt(1), decimal.NewFromInt(1), decimal.NewFromInt(1)}
	parts := Split(decimal.NewFromInt(100000), w, decimal.NewFromInt(3), 0)
	sum := decimal.Zero
	for _, p := range parts {
		sum = sum.Add(p)
	}
	if !sum.Equal(decimal.NewFromInt(100000)) || !parts[0].Equal(decimal.NewFromInt(33333)) || !parts[2].Equal(decimal.NewFromInt(33334)) {
		t.Fatalf("parts=%v sum=%s", parts, sum)
	}
}
