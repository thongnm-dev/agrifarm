package export

import (
	"testing"

	"github.com/shopspring/decimal"
)

func TestFormatting(t *testing.T) {
	d := decimal.RequireFromString
	cases := map[string]string{
		fmtVND(d("1234567.4")):      "1.234.567",
		fmtNum(d("2.500"), 3):       "2,5",
		fmtNum(d("-1000"), 0):       "-1.000",
		fmtNum(d("999"), 0):         "999",
		fmtDate("2026-12-03"):       "03/12/2026",
		slug("Vườn Sầu Riêng số 1"): "vuon-sau-rieng-so-1",
	}
	for got, want := range cases {
		if got != want {
			t.Errorf("got %q want %q", got, want)
		}
	}
	if n, ok := parseVNNumber("1.234,5"); !ok || n != 1234.5 {
		t.Errorf("parse = %v %v", n, ok)
	}
}

func TestRenderBothFormats(t *testing.T) {
	doc := &Document{
		Title: "Nhật ký canh tác – Vườn A",
		Meta:  [][2]string{{"Mã số vùng trồng", "VN-DL-001"}},
		Sections: []Table{{Title: "Hoạt động chăm sóc", Headers: []string{"Ngày", "Sản phẩm", "Số lượng"},
			Rows: [][]string{{"03/12/2026", "Phân bón NPK 16-16-8 – loại dài để thử xuống dòng trong ô", "40"}}, Numeric: map[int]bool{2: true}}},
	}
	pdf, err := doc.PDF()
	if err != nil || len(pdf) < 1000 || string(pdf[:4]) != "%PDF" {
		t.Fatalf("pdf: %v len=%d", err, len(pdf))
	}
	x, err := doc.XLSX()
	if err != nil || string(x[:2]) != "PK" {
		t.Fatalf("xlsx: %v", err)
	}
}
