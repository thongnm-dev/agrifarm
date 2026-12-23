// Package export xuất nhật ký canh tác và báo cáo tài chính ra Excel/PDF (Phase 1b).
package export

import (
	"bytes"
	_ "embed"
	"slices"
	"strings"

	"github.com/go-pdf/fpdf"
	"github.com/xuri/excelize/v2"
)

// Document là nội dung trung gian, render được ra cả Excel và PDF.
type Document struct {
	Title    string
	Meta     [][2]string // các dòng "nhãn: giá trị" ở đầu
	Sections []Table
	Notes    []string
}

type Table struct {
	Title   string
	Headers []string
	Widths  []float64 // tỷ lệ độ rộng cột (PDF) và độ rộng ký tự (Excel)
	Rows    [][]string
	// Numeric đánh dấu cột số (căn phải).
	Numeric map[int]bool
}

// dropColumn bỏ cột thứ i khỏi bảng.
func (t *Table) dropColumn(i int) {
	t.Headers = slices.Delete(t.Headers, i, i+1)
	t.Widths = slices.Delete(t.Widths, i, i+1)
	for r := range t.Rows {
		t.Rows[r] = slices.Delete(t.Rows[r], i, i+1)
	}
	numeric := map[int]bool{}
	for c, v := range t.Numeric {
		if c > i {
			c--
		}
		numeric[c] = v
	}
	t.Numeric = numeric
}

//go:embed fonts/BeVietnamPro-Regular.ttf
var fontRegular []byte

//go:embed fonts/BeVietnamPro-Bold.ttf
var fontBold []byte

// XLSX: mỗi bảng một sheet; sheet đầu có tiêu đề và thông tin chung.
func (d *Document) XLSX() ([]byte, error) {
	f := excelize.NewFile()
	defer f.Close()
	bold, _ := f.NewStyle(&excelize.Style{Font: &excelize.Font{Bold: true}})
	head, _ := f.NewStyle(&excelize.Style{
		Font:      &excelize.Font{Bold: true, Color: "FFFFFF"},
		Fill:      excelize.Fill{Type: "pattern", Color: []string{"1B5E20"}, Pattern: 1},
		Alignment: &excelize.Alignment{WrapText: true, Vertical: "center"},
	})
	wrap, _ := f.NewStyle(&excelize.Style{Alignment: &excelize.Alignment{WrapText: true, Vertical: "top"}})
	title, _ := f.NewStyle(&excelize.Style{Font: &excelize.Font{Bold: true, Size: 14}})

	used := map[string]bool{}
	for i, t := range d.Sections {
		name := sheetName(t.Title, used)
		if i == 0 {
			if err := f.SetSheetName("Sheet1", name); err != nil {
				return nil, err
			}
		} else if _, err := f.NewSheet(name); err != nil {
			return nil, err
		}
		row := 1
		if i == 0 {
			_ = f.SetCellValue(name, "A1", d.Title)
			_ = f.SetCellStyle(name, "A1", "A1", title)
			row = 2
			for _, m := range d.Meta {
				a, _ := excelize.CoordinatesToCellName(1, row)
				b, _ := excelize.CoordinatesToCellName(2, row)
				_ = f.SetCellValue(name, a, m[0])
				_ = f.SetCellStyle(name, a, a, bold)
				_ = f.SetCellValue(name, b, m[1])
				row++
			}
			row++
		}
		hdr := row
		for c, h := range t.Headers {
			cell, _ := excelize.CoordinatesToCellName(c+1, row)
			_ = f.SetCellValue(name, cell, h)
			_ = f.SetCellStyle(name, cell, cell, head)
			col, _ := excelize.ColumnNumberToName(c + 1)
			w := 14.0
			if c < len(t.Widths) {
				w = t.Widths[c] * 4
			}
			_ = f.SetColWidth(name, col, col, w)
		}
		row++
		for _, r := range t.Rows {
			for c, v := range r {
				cell, _ := excelize.CoordinatesToCellName(c+1, row)
				// Cột số ghi dạng số để người dùng tự cộng trong Excel.
				if t.Numeric[c] {
					if n, ok := parseVNNumber(v); ok {
						_ = f.SetCellValue(name, cell, n)
						continue
					}
				}
				_ = f.SetCellValue(name, cell, v)
				_ = f.SetCellStyle(name, cell, cell, wrap)
			}
			row++
		}
		if len(t.Rows) > 0 {
			_ = f.SetPanes(name, &excelize.Panes{Freeze: true, YSplit: hdr, TopLeftCell: "A" + itoa(hdr+1), ActivePane: "bottomLeft"})
		}
		if i == len(d.Sections)-1 {
			row++
			for _, n := range d.Notes {
				cell, _ := excelize.CoordinatesToCellName(1, row)
				_ = f.SetCellValue(name, cell, n)
				row++
			}
		}
	}
	var buf bytes.Buffer
	if err := f.Write(&buf); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

// PDF khổ A4 ngang, font Be Vietnam Pro nhúng sẵn để hiển thị đủ dấu tiếng Việt.
func (d *Document) PDF() ([]byte, error) {
	p := fpdf.New("L", "mm", "A4", "")
	p.AddUTF8FontFromBytes("bvp", "", fontRegular)
	p.AddUTF8FontFromBytes("bvp", "B", fontBold)
	p.SetMargins(10, 10, 10)
	p.SetAutoPageBreak(true, 12)
	p.AliasNbPages("{nb}")
	p.SetFooterFunc(func() {
		p.SetY(-10)
		p.SetFont("bvp", "", 8)
		p.SetTextColor(110, 110, 110)
		p.CellFormat(0, 5, d.Title+" · Trang "+itoa(p.PageNo())+"/{nb}", "", 0, "R", false, 0, "")
	})
	p.AddPage()
	p.SetFont("bvp", "B", 15)
	p.MultiCell(0, 7, d.Title, "", "L", false)
	p.SetFont("bvp", "", 10)
	for _, m := range d.Meta {
		p.SetFont("bvp", "B", 10)
		p.CellFormat(45, 5.5, m[0], "", 0, "L", false, 0, "")
		p.SetFont("bvp", "", 10)
		p.MultiCell(0, 5.5, m[1], "", "L", false)
	}
	pageW, _ := p.GetPageSize()
	l, _, r, _ := p.GetMargins()
	usable := pageW - l - r
	for _, t := range d.Sections {
		p.Ln(4)
		p.SetFont("bvp", "B", 12)
		p.SetTextColor(27, 94, 32)
		p.MultiCell(0, 6, t.Title, "", "L", false)
		p.SetTextColor(0, 0, 0)
		widths := scale(t.Widths, len(t.Headers), usable)
		header := func() {
			p.SetFont("bvp", "B", 8.5)
			p.SetFillColor(232, 245, 233)
			drawRow(p, t.Headers, widths, nil, true)
			p.SetFont("bvp", "", 8.5)
		}
		header()
		if len(t.Rows) == 0 {
			p.SetFont("bvp", "", 9)
			p.CellFormat(usable, 6, "Không có dữ liệu trong kỳ", "1", 1, "C", false, 0, "")
			continue
		}
		for _, row := range t.Rows {
			h := rowHeight(p, row, widths)
			if p.GetY()+h > 210-12 {
				p.AddPage()
				header()
			}
			drawRow(p, row, widths, t.Numeric, false)
		}
	}
	if len(d.Notes) > 0 {
		p.Ln(4)
		p.SetFont("bvp", "", 8.5)
		p.SetTextColor(90, 90, 90)
		for _, n := range d.Notes {
			p.MultiCell(0, 4.5, n, "", "L", false)
		}
	}
	var buf bytes.Buffer
	if err := p.Output(&buf); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

const lineH = 4.2

func rowHeight(p *fpdf.Fpdf, cells []string, widths []float64) float64 {
	maxLines := 1
	for i, c := range cells {
		if i >= len(widths) {
			break
		}
		n := len(p.SplitText(c, widths[i]-2))
		if n > maxLines {
			maxLines = n
		}
	}
	return float64(maxLines)*lineH + 2
}

func drawRow(p *fpdf.Fpdf, cells []string, widths []float64, numeric map[int]bool, fill bool) {
	h := rowHeight(p, cells, widths)
	x, y := p.GetXY()
	for i, w := range widths {
		v := ""
		if i < len(cells) {
			v = cells[i]
		}
		p.Rect(x, y, w, h, map[bool]string{true: "FD", false: "D"}[fill])
		align := "L"
		if numeric[i] {
			align = "R"
		}
		p.SetXY(x+1, y+1)
		p.MultiCell(w-2, lineH, v, "", align, false)
		x += w
	}
	p.SetXY(10, y+h)
}

func scale(ws []float64, n int, total float64) []float64 {
	out := make([]float64, n)
	sum := 0.0
	for i := range out {
		out[i] = 1
		if i < len(ws) {
			out[i] = ws[i]
		}
		sum += out[i]
	}
	for i := range out {
		out[i] = out[i] / sum * total
	}
	return out
}

// sheetName: tên sheet Excel tối đa 31 ký tự, không trùng, không có ký tự cấm.
func sheetName(s string, used map[string]bool) string {
	s = strings.NewReplacer("/", "-", "\\", "-", "?", "", "*", "", "[", "(", "]", ")", ":", "").Replace(s)
	r := []rune(s)
	if len(r) > 31 {
		r = r[:31]
	}
	name := string(r)
	if name == "" {
		name = "Sheet"
	}
	base := name
	for i := 2; used[name]; i++ {
		name = base + " " + itoa(i)
	}
	used[name] = true
	return name
}
