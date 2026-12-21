// Package vnfmt định dạng số kiểu Việt Nam cho chữ server tự sinh (cảnh báo, báo cáo xuất file).
package vnfmt

import (
	"strings"

	"github.com/shopspring/decimal"
)

// Num: dấu chấm ngăn nghìn, dấu phẩy thập phân, bỏ số 0 thừa sau dấu phẩy (tối đa places số lẻ).
func Num(d decimal.Decimal, places int32) string {
	d = d.Round(places)
	neg := d.IsNegative()
	s := d.Abs().StringFixed(places)
	intPart, frac, _ := strings.Cut(s, ".")
	frac = strings.TrimRight(frac, "0")
	var b strings.Builder
	for i, c := range intPart {
		if i > 0 && (len(intPart)-i)%3 == 0 {
			b.WriteByte('.')
		}
		b.WriteRune(c)
	}
	out := b.String()
	if frac != "" {
		out += "," + frac
	}
	if neg {
		out = "-" + out
	}
	return out
}

// Million: "2,2 triệu" từ 1 triệu trở lên, dưới đó "551.000 đ".
func Million(d decimal.Decimal) string {
	if d.Abs().GreaterThanOrEqual(decimal.NewFromInt(1_000_000)) {
		return Num(d.Div(decimal.NewFromInt(1_000_000)), 1) + " triệu"
	}
	return Num(d, 0) + " đ"
}
