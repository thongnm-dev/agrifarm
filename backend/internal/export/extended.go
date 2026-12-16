package export

import (
	"context"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/finance"
)

func optVND(d *decimal.Decimal) string {
	if d == nil {
		return ""
	}
	return fmtVND(*d)
}

func optNum(d *decimal.Decimal, places int32) string {
	if d == nil {
		return ""
	}
	return fmtNum(*d, places)
}

// ExtendedReport dựng báo cáo mở rộng (Phase 2): so sánh vườn, vật tư đã dùng, nhân công, bán hàng.
// Khi sc.OrchardID có giá trị (Phase 5): chỉ số liệu của vườn đó, bảng so sánh chỉ còn dòng của vườn đó.
func ExtendedReport(ctx context.Context, fin *finance.Service, farmName, scopeName string, farmID uuid.UUID, sc *finance.Scope) (*Document, string, error) {
	cmp, err := fin.CompareOrchards(ctx, farmID, sc.Period, sc.From, sc.To)
	if err != nil {
		return nil, "", err
	}
	mat, err := fin.Materials(ctx, farmID, sc)
	if err != nil {
		return nil, "", err
	}
	lab, err := fin.Labor(ctx, farmID, sc)
	if err != nil {
		return nil, "", err
	}
	sal, err := fin.Sales(ctx, farmID, sc)
	if err != nil {
		return nil, "", err
	}
	rowsCmp := append(cmp.Items, cmp.Total)
	if sc.OrchardID != nil {
		rowsCmp = nil
		for _, r := range cmp.Items {
			if r.OrchardID == *sc.OrchardID {
				rowsCmp = append(rowsCmp, r)
			}
		}
	}
	orchards := [][]string{}
	for _, r := range rowsCmp {
		orchards = append(orchards, []string{r.Name, optNum(r.AreaHa, 2), fmtVND(r.RevenueVND), fmtVND(r.ExpenseVND), fmtVND(r.ProfitVND),
			optVND(r.ProfitPerHa), fmtNum(r.YieldKg, 1), optNum(r.KgPerTree, 1), optVND(r.CostPerKg)})
	}
	materials := [][]string{}
	for _, m := range mat.Items {
		materials = append(materials, []string{m.Name, m.CategoryName, fmtNum(m.Quantity, 3) + " " + m.BaseUnitCode, fmtVND(m.AmountVND),
			fmtNum(m.Percent, 1)})
	}
	labor := [][]string{}
	for _, g := range lab.ByOrchard {
		labor = append(labor, []string{"Vườn", g.Name, fmtNum(g.Workdays, 2), fmtVND(g.AmountVND)})
	}
	for _, g := range lab.ByActivityType {
		labor = append(labor, []string{"Công việc", g.Name, fmtNum(g.Workdays, 2), fmtVND(g.AmountVND)})
	}
	for _, g := range lab.Monthly {
		labor = append(labor, []string{"Tháng", g.Name, fmtNum(g.Workdays, 2), fmtVND(g.AmountVND)})
	}
	sales := [][]string{}
	for _, g := range sal.ByBuyer {
		sales = append(sales, []string{"Người mua", g.Name, itoa(g.SaleCount), fmtNum(g.WeightKg, 1), fmtVND(g.AmountVND), optVND(g.AvgPriceKg)})
	}
	for _, g := range sal.ByGrade {
		sales = append(sales, []string{"Loại", g.Name, itoa(g.SaleCount), fmtNum(g.WeightKg, 1), fmtVND(g.AmountVND), optVND(g.AvgPriceKg)})
	}
	for _, g := range sal.Monthly {
		sales = append(sales, []string{"Tháng", g.Name, itoa(g.SaleCount), fmtNum(g.WeightKg, 1), fmtVND(g.AmountVND), optVND(g.AvgPriceKg)})
	}
	doc := &Document{
		Title: "Báo cáo mở rộng",
		Meta: [][2]string{
			{"Trang trại", farmName},
			{"Phạm vi", scopeName},
			{"Kỳ", sc.Label + " (" + fmtDate(sc.From) + " – " + fmtDate(sc.To) + ")"},
			{"Vật tư đã dùng", fmtVND(mat.TotalVND) + " đ"},
			{"Nhân công", fmtNum(lab.Workdays, 2) + " ngày công, " + fmtVND(lab.AmountVND) + " đ"},
			{"Bán hàng", itoa(sal.SaleCount) + " phiếu, " + fmtVND(sal.AmountVND) + " đ"},
		},
		Sections: []Table{
			{Title: "So sánh các vườn", Headers: []string{"Vườn", "Diện tích (ha)", "Doanh thu", "Chi phí", "Lợi nhuận", "Lãi/ha", "Sản lượng (kg)",
				"Kg/cây", "Giá thành/kg"}, Widths: []float64{6, 3, 5, 5, 5, 5, 4, 3, 4}, Rows: orchards,
				Numeric: map[int]bool{1: true, 2: true, 3: true, 4: true, 5: true, 6: true, 7: true, 8: true}},
			{Title: "Vật tư đã dùng", Headers: []string{"Sản phẩm", "Nhóm", "Số lượng", "Giá trị (đ)", "Tỷ lệ (%)"},
				Widths: []float64{7, 5, 5, 5, 3}, Rows: materials, Numeric: map[int]bool{2: true, 3: true, 4: true}},
			{Title: "Nhân công", Headers: []string{"Theo", "Nhóm", "Ngày công", "Tiền công (đ)"}, Widths: []float64{3, 8, 4, 5},
				Rows: labor, Numeric: map[int]bool{2: true, 3: true}},
			{Title: "Bán hàng", Headers: []string{"Theo", "Nhóm", "Số phiếu", "Khối lượng (kg)", "Doanh thu (đ)", "Giá bình quân/kg"},
				Widths: []float64{3, 7, 3, 4, 5, 4}, Rows: sales, Numeric: map[int]bool{2: true, 3: true, 4: true, 5: true}},
		},
		Notes: []string{
			"Chỉ gồm bản ghi đã xác nhận. Chi phí từng vườn đã gồm phần chi phí chung được phân bổ.",
			"Kỳ \"mùa vụ\" khi so sánh vườn là mùa vụ gần nhất của từng vườn.",
			"Giá bình quân/kg chỉ tính các phiếu bán theo kg; bán bao vườn không có khối lượng.",
		},
	}
	file := "bao-cao-mo-rong-" + sc.From + "-" + sc.To
	if sc.OrchardID != nil {
		file = "bao-cao-mo-rong-" + slug(scopeName) + "-" + sc.From + "-" + sc.To
	}
	return doc, file, nil
}
