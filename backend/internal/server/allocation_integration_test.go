package server

import (
	"net/http"
	"testing"
)

func TestCostAllocation(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000401")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)["id"].(string)
	b := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn B", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	period := "?period=custom&from=2026-11-01&to=2026-11-30"
	expense := func(day, amount string) {
		c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "ELECTRICITY",
			"occurred_on": "2026-11-" + day, "amount_vnd": amount, "confirm": true}, http.StatusCreated)
	}

	st := c.do("GET", base+"/finance/allocation", nil, http.StatusOK)
	expect(t, "default method", st["method"], "AREA")

	// 3.000.000 chia theo diện tích 2:1. Số lẻ: 1.000.001 → 666.667 + 333.334.
	expense("05", "3000000")
	expense("06", "1000001")
	sa := c.do("GET", base+"/finance/summary"+period+"&orchard_id="+a, nil, http.StatusOK)
	sb := c.do("GET", base+"/finance/summary"+period+"&orchard_id="+b, nil, http.StatusOK)
	expect(t, "A share", sa["expense_vnd"], "2666667")
	expect(t, "B share", sb["expense_vnd"], "1333334")
	if bases := sa["allocation_basis"].([]any); len(bases) != 1 || bases[0] != "Theo diện tích" {
		t.Fatalf("basis = %v", bases)
	}
	all := c.do("GET", base+"/finance/summary"+period, nil, http.StatusOK)
	expect(t, "farm total unchanged", all["expense_vnd"], "4000001")

	// Thêm vườn mới: khoản đã phân bổ giữ nguyên (snapshot); khoản mới chia cho cả 3 vườn.
	cID := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn C", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	sa = c.do("GET", base+"/finance/summary"+period+"&orchard_id="+a, nil, http.StatusOK)
	expect(t, "A after new orchard", sa["expense_vnd"], "2666667")
	expense("20", "400000")
	sc := c.do("GET", base+"/finance/summary"+period+"&orchard_id="+cID, nil, http.StatusOK)
	expect(t, "C gets only new cost", sc["expense_vnd"], "100000")

	// Tỷ lệ tay: tổng phải bằng 100; chỉ chủ trang trại đổi được; áp dụng lại từ 01/11.
	shares := func(pa, pb, pc string) []any {
		return []any{map[string]any{"orchard_id": a, "percent": pa}, map[string]any{"orchard_id": b, "percent": pb},
			map[string]any{"orchard_id": cID, "percent": pc}}
	}
	c.do("PUT", base+"/finance/allocation", map[string]any{"method": "MANUAL", "shares": shares("50", "30", "10")},
		http.StatusUnprocessableEntity)
	c.do("PUT", base+"/finance/allocation", map[string]any{"method": "BAD"}, http.StatusUnprocessableEntity)
	st = c.do("PUT", base+"/finance/allocation", map[string]any{"method": "MANUAL", "shares": shares("50", "30", "20"),
		"apply_from": "2026-11-01"}, http.StatusOK)
	expect(t, "manual basis", st["basis"], "MANUAL")
	sa = c.do("GET", base+"/finance/summary"+period+"&orchard_id="+a, nil, http.StatusOK)
	expect(t, "A manual 50%", sa["expense_vnd"], "2200001") // 1.500.000 + 500.001 (làm tròn) + 200.000
	rep := c.do("GET", base+"/finance/report"+period, nil, http.StatusOK)
	bo := rep["by_orchard"].([]any)
	if len(bo) != 3 {
		t.Fatalf("by_orchard = %v", bo)
	}
	all = c.do("GET", base+"/finance/summary"+period, nil, http.StatusOK)
	expect(t, "farm total still unchanged", all["expense_vnd"], "4400001")
}
