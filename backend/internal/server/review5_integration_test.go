package server

import (
	"net/http"
	"testing"
)

// Rà soát vòng 5: tiền thuê nhân công ghi ở Thu chi nằm trong "Nhân công", không nằm trong "Chi phí khác";
// lần thanh toán của phiếu bán xóa được qua POST (hàng đợi đồng bộ của app chỉ gửi POST/PUT), sau đó hủy được phiếu.
func TestHiredLaborAndSalePaymentDelete(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000851")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	grade1 := find(t, cat["harvest_grades"].([]any), "name", "Loại 1")["id"].(string)
	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)["id"].(string)
	c.do("POST", base+"/orchards/"+a+"/crop-cycles", map[string]any{"name": "Vụ 2026", "start_date": "2026-06-01"}, http.StatusCreated)

	c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "HIRED_LABOR", "orchard_id": a,
		"occurred_on": "2026-12-02", "amount_vnd": "3600000", "confirm": true}, http.StatusCreated)
	c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "FUEL", "orchard_id": a,
		"occurred_on": "2026-12-02", "amount_vnd": "400000", "confirm": true}, http.StatusCreated)
	sum := c.do("GET", base+"/finance/summary", nil, http.StatusOK)
	expect(t, "labor", sum["labor_vnd"], "3600000")
	expect(t, "other", sum["other_expense_vnd"], "400000")
	expect(t, "expense", sum["expense_vnd"], "4000000")

	s := c.do("POST", base+"/sales", map[string]any{"orchard_id": a, "sold_on": "2026-12-13", "sale_type": "BY_WEIGHT", "confirm": true,
		"items":    []any{map[string]any{"grade_id": grade1, "weight_kg": "100", "unit_price_vnd": "90000"}},
		"payments": []any{map[string]any{"paid_on": "2026-12-13", "amount_vnd": "1000000", "is_deposit": true}}}, http.StatusCreated)
	sID := s["id"].(string)
	payID := s["payments"].([]any)[0].(map[string]any)["id"].(string)
	c.do("POST", base+"/sales/"+sID+"/cancel", map[string]any{"reason": "Ghi nhầm"}, http.StatusConflict)
	s = c.do("POST", base+"/sales/"+sID+"/payments/"+payID+"/delete", nil, http.StatusOK)
	expect(t, "remaining after delete", s["remaining_vnd"], "9000000")
	s = c.do("POST", base+"/sales/"+sID+"/cancel", map[string]any{"reason": "Ghi nhầm"}, http.StatusOK)
	expect(t, "status", s["status"], "CANCELLED")
}
