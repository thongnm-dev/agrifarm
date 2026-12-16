package inventory

import (
	"testing"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"
)

func TestAllocateFEFO(t *testing.T) {
	d := decimal.RequireFromString
	s := func(v string) *string { return &v }
	lots := []LotFlow{
		{LotID: uuid.New(), ExpiresOn: s("2027-06-01"), Qty: d("10")},
		{LotID: uuid.New(), ExpiresOn: nil, Qty: d("5")},
		{LotID: uuid.New(), ExpiresOn: s("2027-01-01"), Qty: d("4")},
	}
	// Xuất 7 không ghi lô: lô hết hạn 01/2027 hết trước (4), rồi lô 06/2027 (3).
	left, rest := AllocateFEFO(lots, d("2"), d("7"))
	for i, want := range []string{"7", "5", "0"} {
		if !left[i].Equal(d(want)) {
			t.Fatalf("lot %d = %s, want %s", i, left[i], want)
		}
	}
	if !rest.Equal(d("2")) {
		t.Fatalf("untracked = %s", rest)
	}
	// Xuất vượt mọi lô: phần thiếu trừ vào hàng không ghi lô (có thể âm).
	left, rest = AllocateFEFO(lots, d("2"), d("25"))
	for i := range left {
		if !left[i].IsZero() {
			t.Fatalf("lot %d should be empty, got %s", i, left[i])
		}
	}
	if !rest.Equal(d("-4")) {
		t.Fatalf("untracked = %s, want -4", rest)
	}
}
