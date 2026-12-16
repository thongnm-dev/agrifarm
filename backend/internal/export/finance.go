package export

import (
	"context"

	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/finance"
)

// FinanceReport dựng báo cáo tài chính (WF-26) và dòng tiền của cùng kỳ để xuất file.
func FinanceReport(ctx context.Context, fin *finance.Service, farmName, scopeName string, farmID uuid.UUID, sc *finance.Scope) (*Document, string, error) {
	rep, err := fin.Report(ctx, farmID, sc)
	if err != nil {
		return nil, "", err
	}
	cf, err := fin.CashFlow(ctx, farmID, sc)
	if err != nil {
		return nil, "", err
	}
	meta := [][2]string{
		{"Trang trại", farmName},
		{"Phạm vi", scopeName},
		{"Kỳ", sc.Label + " (" + fmtDate(sc.From) + " – " + fmtDate(sc.To) + ")"},
	}
	summary := [][]string{
		{"Doanh thu", fmtVND(rep.RevenueVND)},
		{"Chi phí", fmtVND(rep.ExpenseVND)},
		{"  Vật tư đã dùng", fmtVND(rep.MaterialVND)},
		{"  Nhân công", fmtVND(rep.LaborVND)},
		{"  Chi phí khác", fmtVND(rep.OtherExpenseVND)},
	}
	if rep.AllocatedVND != nil && rep.AllocatedVND.IsPositive() {
		summary = append(summary, []string{"    trong đó chi phí chung phân bổ", fmtVND(*rep.AllocatedVND)})
	}
	summary = append(summary, []string{"Lợi nhuận", fmtVND(rep.ProfitVND)})
	if rep.StockPurchase != nil {
		summary = append(summary, []string{"Mua vật tư nhập kho (không tính vào chi phí)", fmtVND(*rep.StockPurchase)})
	}
	summary = append(summary,
		[]string{"Dòng tiền: thực thu", fmtVND(cf.InVND)},
		[]string{"Dòng tiền: thực chi", fmtVND(cf.OutVND)},
		[]string{"Dòng tiền: chênh lệch", fmtVND(cf.NetVND)},
		[]string{"Còn phải thu", fmtVND(cf.ReceivableVND)},
	)
	cats := [][]string{}
	for _, c := range rep.ByCategory {
		cats = append(cats, []string{c.Name, fmtVND(c.AmountVND), fmtNum(c.Percent, 1)})
	}
	orchards := [][]string{}
	for _, o := range rep.ByOrchard {
		orchards = append(orchards, []string{o.Name, fmtVND(o.ExpenseVND), fmtVND(o.RevenueVND), fmtVND(o.RevenueVND.Sub(o.ExpenseVND))})
	}
	months := [][]string{}
	cash := map[string]finance.CashMonth{}
	for _, m := range cf.Monthly {
		cash[m.Month] = m
	}
	for _, m := range rep.Monthly {
		c := cash[m.Month]
		months = append(months, []string{m.Month[5:] + "/" + m.Month[:4], fmtVND(m.RevenueVND), fmtVND(m.ExpenseVND),
			fmtVND(c.InVND), fmtVND(c.OutVND)})
	}
	flows := [][]string{}
	for _, it := range cf.In {
		flows = append(flows, []string{"Thu", it.Name, fmtVND(it.AmountVND)})
	}
	for _, it := range cf.Out {
		flows = append(flows, []string{"Chi", it.Name, fmtVND(it.AmountVND)})
	}
	doc := &Document{
		Title: "Báo cáo tài chính",
		Meta:  meta,
		Sections: []Table{
			{Title: "Tổng hợp", Headers: []string{"Chỉ tiêu", "Số tiền (đ)"}, Widths: []float64{10, 5}, Rows: summary, Numeric: map[int]bool{1: true}},
			{Title: "Chi phí theo danh mục", Headers: []string{"Danh mục", "Số tiền (đ)", "Tỷ lệ (%)"}, Widths: []float64{10, 5, 3},
				Rows: cats, Numeric: map[int]bool{1: true, 2: true}},
			{Title: "Theo tháng", Headers: []string{"Tháng", "Doanh thu", "Chi phí", "Thực thu", "Thực chi"}, Widths: []float64{4, 5, 5, 5, 5},
				Rows: months, Numeric: map[int]bool{1: true, 2: true, 3: true, 4: true}},
			{Title: "Dòng tiền", Headers: []string{"Chiều", "Khoản", "Số tiền (đ)"}, Widths: []float64{3, 10, 5},
				Rows: flows, Numeric: map[int]bool{2: true}},
		},
		Notes: []string{
			"Chi phí = vật tư đã xuất dùng + nhân công + chi phí khác; chỉ gồm bản ghi đã xác nhận (ADR-017).",
			"Dòng tiền theo ngày thanh toán, gồm tiền mua vật tư nhập kho; vật tư xuất dùng không phải dòng tiền.",
		},
	}
	if sc.OrchardID == nil {
		doc.Sections = append(doc.Sections[:2], append([]Table{{Title: "Theo vườn",
			Headers: []string{"Vườn", "Chi phí", "Doanh thu", "Lợi nhuận"}, Widths: []float64{8, 5, 5, 5},
			Rows: orchards, Numeric: map[int]bool{1: true, 2: true, 3: true}}}, doc.Sections[2:]...)...)
		doc.Notes = append(doc.Notes, "Chi phí từng vườn đã gồm phần chi phí chung được phân bổ.")
	}
	return doc, "bao-cao-tai-chinh-" + sc.From + "-" + sc.To, nil
}
