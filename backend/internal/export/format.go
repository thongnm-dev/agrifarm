package export

import (
	"strconv"
	"strings"
	"time"

	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/vnfmt"
)

func itoa(i int) string { return strconv.Itoa(i) }

// fmtNum: định dạng kiểu Việt Nam, dấu chấm ngăn nghìn, dấu phẩy thập phân (tối đa 3 số lẻ).
func fmtNum(d decimal.Decimal, places int32) string { return vnfmt.Num(d, places) }

func fmtVND(d decimal.Decimal) string { return fmtNum(d, 0) }

// parseVNNumber đọc lại số đã định dạng để ghi ô số trong Excel.
func parseVNNumber(s string) (float64, bool) {
	s = strings.TrimSpace(s)
	if s == "" {
		return 0, false
	}
	s = strings.ReplaceAll(s, ".", "")
	s = strings.ReplaceAll(s, ",", ".")
	f, err := strconv.ParseFloat(s, 64)
	return f, err == nil
}

// fmtDate: "2026-12-03" → "03/12/2026".
func fmtDate(iso string) string {
	t, err := time.Parse(time.DateOnly, iso)
	if err != nil {
		return iso
	}
	return t.Format("02/01/2006")
}
