package server

import (
	"net/http"
	"testing"
	"time"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
)

func expect(t *testing.T, what string, got any, want string) {
	t.Helper()
	if got != want {
		t.Fatalf("%s = %v, want %s", what, got, want)
	}
}

func TestHarvestSaleFinanceFlow(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000111")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	units := cat["units"].([]any)
	kg := find(t, units, "code", "kg")["id"].(string)
	g := find(t, units, "code", "g")["id"].(string)
	bao := find(t, units, "code", "bao")["id"].(string)
	fert := find(t, cat["product_categories"].([]any), "code", "FERTILIZER")["id"].(string)
	pest := find(t, cat["product_categories"].([]any), "code", "PESTICIDE")["id"].(string)
	fertilize := find(t, cat["activity_types"].([]any), "code", "FERTILIZE")["id"].(string)
	spray := find(t, cat["activity_types"].([]any), "code", "SPRAY")["id"].(string)
	grade1 := find(t, cat["harvest_grades"].([]any), "name", "Loại 1")["id"].(string)
	grade2 := find(t, cat["harvest_grades"].([]any), "name", "Loại 2")["id"].(string)

	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)
	aID := a["id"].(string)
	c.do("POST", base+"/orchards/"+aID+"/blocks", map[string]any{"name": "Khu 1", "area_ha": "2", "tree_count": 120, "bearing_count": 100},
		http.StatusCreated)
	cy := c.do("POST", base+"/orchards/"+aID+"/crop-cycles", map[string]any{"name": "Vụ 2026", "start_date": "2026-06-01"}, http.StatusCreated)
	cyID := cy["id"].(string)

	// Nhập kho và dùng vật tư (PR 2): vật tư đã dùng 1.020.000, nhân công 300.000.
	npk := c.do("POST", base+"/products", map[string]any{"name": "NPK", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "50"}}}, http.StatusCreated)
	actara := c.do("POST", base+"/products", map[string]any{"name": "Actara 25WG", "category_id": pest,
		"pesticide": map[string]any{"formulation": "WG", "phi_days": 7}}, http.StatusCreated)
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "confirm": true, "items": []any{
		map[string]any{"product_id": npk["id"], "quantity": "10", "unit_id": bao, "unit_price": "1250000"},
		map[string]any{"product_id": actara["id"], "quantity": "100", "unit_id": g, "unit_price": "2000"}}}, http.StatusCreated)
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-03", "confirm": true,
		"targets":  []any{map[string]any{"orchard_id": aID}},
		"products": []any{map[string]any{"product_id": npk["id"], "quantity": "40", "unit_id": kg}},
		"labors":   []any{map[string]any{"workdays": "1", "rate_vnd": "300000"}}}, http.StatusCreated)
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": spray, "performed_on": "2026-12-08", "confirm": true,
		"targets":  []any{map[string]any{"orchard_id": aID}},
		"products": []any{map[string]any{"product_id": actara["id"], "quantity": "10", "unit_id": g}}}, http.StatusCreated)

	// Thu chi ghi tay: không cho ghi vật tư ở đây; tiền điện chung trang trại; xăng dầu còn nháp.
	c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "MATERIAL", "occurred_on": "2026-12-02",
		"amount_vnd": "100"}, http.StatusUnprocessableEntity)
	elec := c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "ELECTRICITY",
		"occurred_on": "2026-12-02", "amount_vnd": "1200000", "confirm": true}, http.StatusCreated)
	expect(t, "electricity status", elec["status"], "CONFIRMED")
	fuel := c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "FUEL", "orchard_id": aID,
		"occurred_on": "2026-12-04", "amount_vnd": "500000"}, http.StatusCreated)
	expect(t, "fuel cycle", fuel["crop_cycle_id"], cyID)

	// Thu hoạch: cảnh báo cách ly vì phun Actara 08/12 (PHI 7 ngày → an toàn từ 15/12).
	hv := c.do("POST", base+"/harvests", map[string]any{"orchard_id": aID, "harvested_on": "2026-12-12",
		"items": []any{map[string]any{"grade_id": grade1, "weight_kg": "800"}, map[string]any{"grade_id": grade2, "weight_kg": "300"}}},
		http.StatusCreated)
	expect(t, "harvest total", hv["total_kg"], "1100")
	w := hv["phi_warnings"].([]any)
	if len(w) != 1 {
		t.Fatalf("expected 1 PHI warning, got %v", w)
	}
	expect(t, "safe from", w[0].(map[string]any)["safe_from"], "2026-12-15")
	hvID := hv["id"].(string)
	y := c.do("GET", base+"/crop-cycles/"+cyID+"/yield", nil, http.StatusOK)
	expect(t, "draft yield", y["total_kg"], "0")
	c.do("POST", base+"/harvests/"+hvID+"/confirm", nil, http.StatusOK)
	y = c.do("GET", base+"/crop-cycles/"+cyID+"/yield", nil, http.StatusOK)
	expect(t, "yield", y["total_kg"], "1100")
	expect(t, "kg/tree", y["kg_per_tree"], "11")

	// Phiếu bán theo kg: thành tiền sai bị từ chối (ADR-014), có tiền cọc ngay khi tạo.
	buyer := c.do("POST", base+"/buyers", map[string]any{"name": "Chú Tư"}, http.StatusCreated)
	same := c.do("POST", base+"/buyers", map[string]any{"name": "chú  tư"}, http.StatusCreated)
	expect(t, "buyer dedupe", same["id"], buyer["id"].(string))
	sale := map[string]any{"buyer_id": buyer["id"], "orchard_id": aID, "sold_on": "2026-12-13", "sale_type": "BY_WEIGHT",
		"harvest_ids": []any{hvID},
		"items": []any{
			map[string]any{"grade_id": grade1, "weight_kg": "800", "unit_price_vnd": "95000", "amount_vnd": "76000000"},
			map[string]any{"grade_id": grade2, "weight_kg": "300", "unit_price_vnd": "70000", "amount_vnd": "1"}},
		"payments": []any{map[string]any{"paid_on": "2026-12-10", "amount_vnd": "20000000", "is_deposit": true}}}
	c.do("POST", base+"/sales", sale, http.StatusUnprocessableEntity)
	sale["items"].([]any)[1].(map[string]any)["amount_vnd"] = "21000000"
	s := c.do("POST", base+"/sales", sale, http.StatusCreated)
	sID := s["id"].(string)
	expect(t, "sale total", s["total_vnd"], "97000000")
	expect(t, "remaining", s["remaining_vnd"], "77000000")
	if got := c.do("GET", base+"/harvests/"+hvID, nil, http.StatusOK); got["sale_id"] != sID {
		t.Fatalf("harvest should link to sale, got %v", got["sale_id"])
	}
	c.do("POST", base+"/sales/"+sID+"/confirm", nil, http.StatusOK)
	s = c.do("POST", base+"/sales/"+sID+"/payments", map[string]any{"paid_on": "2026-12-14", "amount_vnd": "60000000"}, http.StatusCreated)
	expect(t, "remaining after payment", s["remaining_vnd"], "17000000")
	c.do("POST", base+"/sales/"+sID+"/payments", map[string]any{"paid_on": "2026-12-14", "amount_vnd": "20000000"}, http.StatusUnprocessableEntity)
	c.do("POST", base+"/sales/"+sID+"/cancel", map[string]any{"reason": "x"}, http.StatusConflict)

	// Ghi tay "bán sầu riêng" gần ngày phiếu bán: cảnh báo trùng; hủy cần lý do.
	dup := c.do("POST", base+"/finance/transactions", map[string]any{"kind": "REVENUE", "category": "DURIAN_SALE", "orchard_id": aID,
		"occurred_on": "2026-12-13", "amount_vnd": "5000000", "confirm": true}, http.StatusCreated)
	if ws, _ := dup["warnings"].([]any); len(ws) != 1 || ws[0] != "POSSIBLE_DUPLICATE_SALE" {
		t.Fatalf("expected duplicate warning, got %v", dup["warnings"])
	}
	c.do("POST", base+"/finance/transactions/"+dup["id"].(string)+"/cancel", map[string]any{}, http.StatusUnprocessableEntity)
	c.do("POST", base+"/finance/transactions/"+dup["id"].(string)+"/cancel", map[string]any{"reason": "Trùng phiếu bán"}, http.StatusOK)

	// Tổng hợp mùa vụ, tất cả vườn: Tổng chi = vật tư đã dùng + nhân công + chi khác; mua nhập kho tách riêng.
	sum := c.do("GET", base+"/finance/summary", nil, http.StatusOK)
	expect(t, "revenue", sum["revenue_vnd"], "97000000")
	expect(t, "material", sum["material_vnd"], "1020000")
	expect(t, "labor", sum["labor_vnd"], "300000")
	expect(t, "other", sum["other_expense_vnd"], "1200000")
	expect(t, "expense", sum["expense_vnd"], "2520000")
	expect(t, "profit", sum["profit_vnd"], "94480000")
	expect(t, "stock purchase", sum["stock_purchase_vnd"], "12700000")
	if sum["draft_count"].(float64) != 1 {
		t.Fatalf("draft count %v", sum["draft_count"])
	}
	sa := c.do("GET", base+"/finance/summary?orchard_id="+aID, nil, http.StatusOK)
	// Một vườn duy nhất nên toàn bộ tiền điện chung (1.200.000) được phân bổ cho Vườn A (Phase 1b).
	expect(t, "orchard A expense", sa["expense_vnd"], "2520000")
	expect(t, "orchard A allocated", sa["allocated_vnd"], "1200000")
	if sa["stock_purchase_vnd"] != nil {
		t.Fatalf("stock purchase is farm-level, got %v", sa["stock_purchase_vnd"])
	}

	rep := c.do("GET", base+"/finance/report", nil, http.StatusOK)
	bc := rep["by_category"].([]any)
	expect(t, "top category", bc[0].(map[string]any)["name"], "Điện")
	expect(t, "fertilizer", find(t, bc, "name", "Phân bón")["amount_vnd"], "1000000")
	expect(t, "pesticide", find(t, bc, "name", "Thuốc BVTV")["amount_vnd"], "20000")
	expect(t, "labor share", find(t, bc, "name", "Công ghi nhật ký")["percent"], "11.9")
	bo := rep["by_orchard"].([]any)
	expect(t, "orchard A revenue", find(t, bo, "name", "Vườn A")["revenue_vnd"], "97000000")
	expect(t, "orchard A expense incl. allocation", find(t, bo, "name", "Vườn A")["expense_vnd"], "2520000")
	if len(bo) != 1 {
		t.Fatalf("no unallocated farm-level row expected, got %v", bo)
	}
	dec := find(t, rep["monthly"].([]any), "month", "2026-12")
	expect(t, "december expense", dec["expense_vnd"], "2520000")

	// Khoảng ngày tùy chọn trước khi có dữ liệu.
	empty := c.do("GET", base+"/finance/summary?period=custom&from=2026-01-01&to=2026-01-31", nil, http.StatusOK)
	expect(t, "empty expense", empty["expense_vnd"], "0")
	c.do("GET", base+"/finance/summary?period=custom&from=2026-02-01&to=2026-01-01", nil, http.StatusUnprocessableEntity)

	// Tổng quan: hoạt động gần đây gồm phiếu bán (+) và hoạt động có chi phí (-).
	d := c.do("GET", base+"/dashboard", nil, http.StatusOK)
	recent := d["recent"].([]any)
	first := recent[0].(map[string]any)
	expect(t, "first recent", first["type"], "sale")
	expect(t, "first direction", first["direction"], "IN")
	expect(t, "dashboard harvest kg", d["harvest_kg"], "1100")
	sprayRow := find(t, recent, "code", "SPRAY")
	expect(t, "spray cost", sprayRow["amount_vnd"], "20000")
	if len(d["monthly"].([]any)) != 6 {
		t.Fatalf("dashboard chart should cover 6 months, got %d", len(d["monthly"].([]any)))
	}

	// Danh sách thu chi theo kỳ.
	lst := c.do("GET", base+"/finance/transactions?period=season&kind=EXPENSE", nil, http.StatusOK)
	if n := len(lst["items"].([]any)); n != 5 {
		t.Fatalf("expected 5 expense rows (2 material, 1 labor, electricity, fuel draft), got %d", n)
	}

	// Dòng tiền: chi = mua nhập kho + nhân công + điện (vật tư xuất dùng không phải dòng tiền);
	// thu = các lần thanh toán của phiếu bán; còn phải thu 17.000.000.
	cf := c.do("GET", base+"/finance/cashflow", nil, http.StatusOK)
	expect(t, "cash out", cf["out_vnd"], "14200000")
	expect(t, "cash in", cf["in_vnd"], "80000000")
	expect(t, "net", cf["net_vnd"], "65800000")
	expect(t, "receivable", cf["receivable_vnd"], "17000000")
	expect(t, "stock purchase out", find(t, cf["out"].([]any), "key", "STOCK_PURCHASE")["amount_vnd"], "12700000")
	cfDec := find(t, cf["monthly"].([]any), "month", "2026-12")
	expect(t, "december cash in", cfDec["in_vnd"], "80000000")

	// Báo cáo mùa vụ: 1.100 kg, chi 2.520.000 → giá thành 2.291 đ/kg; chưa có vụ trước.
	sr := c.do("GET", base+"/finance/seasons/"+cyID, nil, http.StatusOK)
	expect(t, "season yield", sr["yield_kg"], "1100")
	expect(t, "cost per kg", sr["cost_per_kg"], "2291")
	expect(t, "revenue per kg", sr["revenue_per_kg"], "88182")
	expect(t, "season expense", sr["report"].(map[string]any)["expense_vnd"], "2520000")
	if sr["previous"] != nil {
		t.Fatalf("no previous season expected, got %v", sr["previous"])
	}
	ss := c.do("GET", base+"/finance/seasons?orchard_id="+aID, nil, http.StatusOK)["items"].([]any)
	if len(ss) != 1 {
		t.Fatalf("seasons = %v", ss)
	}

	// Chốt mùa vụ: không ghi thêm thu hoạch vào kỳ đã chốt.
	c.do("POST", base+"/crop-cycles/"+cyID+"/close", map[string]any{"end_date": "2026-12-14"}, http.StatusOK)
	c.do("POST", base+"/harvests", map[string]any{"orchard_id": aID, "harvested_on": "2026-12-14",
		"items": []any{map[string]any{"grade_id": grade1, "weight_kg": "10"}}}, http.StatusConflict)
}

// Vụ chưa chốt so chi phí với vụ trước ở cùng số ngày kể từ đầu vụ; vụ đã chốt thì không có mốc này.
func TestOpenSeasonComparesSameElapsedDays(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000117")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	oID := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	today := time.Now().In(dbutil.VNLocation)
	ago := func(days int) string { return today.AddDate(0, 0, -days).Format(time.DateOnly) }
	spend := func(day, amount string) {
		c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "FUEL", "orchard_id": oID,
			"occurred_on": day, "amount_vnd": amount, "confirm": true}, http.StatusCreated)
	}

	old := c.do("POST", base+"/orchards/"+oID+"/crop-cycles", map[string]any{"name": "Vụ trước", "start_date": ago(100)}, http.StatusCreated)["id"].(string)
	spend(ago(90), "1000000")
	spend(ago(70), "200000") // đúng ngày thứ 30, vẫn tính
	spend(ago(69), "5000000")
	c.do("POST", base+"/crop-cycles/"+old+"/close", map[string]any{"end_date": ago(40)}, http.StatusOK)
	cur := c.do("POST", base+"/orchards/"+oID+"/crop-cycles", map[string]any{"name": "Vụ này", "start_date": ago(30)}, http.StatusCreated)["id"].(string)
	spend(ago(5), "2000000")

	prev := c.do("GET", base+"/finance/seasons/"+cur, nil, http.StatusOK)["previous"].(map[string]any)
	expect(t, "previous expense", prev["expense_vnd"], "6200000")
	expect(t, "same time expense", prev["same_time_expense_vnd"], "1200000")
	expect(t, "same time to", prev["same_time_to"], ago(70))

	c.do("POST", base+"/crop-cycles/"+cur+"/close", map[string]any{"end_date": ago(0)}, http.StatusOK)
	prev = c.do("GET", base+"/finance/seasons/"+cur, nil, http.StatusOK)["previous"].(map[string]any)
	if prev["same_time_expense_vnd"] != nil {
		t.Fatalf("closed season must compare whole seasons, got %v", prev)
	}
}
