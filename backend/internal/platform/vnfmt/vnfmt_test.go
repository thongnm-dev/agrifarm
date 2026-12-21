package vnfmt

import (
	"testing"

	"github.com/shopspring/decimal"
)

func TestNum(t *testing.T) {
	cases := []struct {
		in     string
		places int32
		want   string
	}{
		{"-8500", 3, "-8.500"},
		{"1234567.891", 2, "1.234.567,89"},
		{"0.5", 1, "0,5"},
		{"551000", 0, "551.000"},
	}
	for _, c := range cases {
		if got := Num(decimal.RequireFromString(c.in), c.places); got != c.want {
			t.Errorf("Num(%s,%d)=%q want %q", c.in, c.places, got, c.want)
		}
	}
	if got := Million(decimal.RequireFromString("2214000")); got != "2,2 triệu" {
		t.Errorf("Million=%q", got)
	}
	if got := Million(decimal.RequireFromString("551000")); got != "551.000 đ" {
		t.Errorf("Million=%q", got)
	}
}
