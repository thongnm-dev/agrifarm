package server

import (
	"net/http"
	"testing"
)

func TestExtendedReports(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000811")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	kg := find(t, cat["units"].([]any), "code", "kg")["id"].(string)
	fert := find(t, cat["product_categories"].([]any), "code", "FERTILIZER")["id"].(string)
	fertilize := find(t, cat["activity_types"].([]any), "code", "FERTILIZE")["id"].(string)
	grade1 := find(t, cat["harvest_grades"].([]any), "name", "Loại 1")["id"].(string)

	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)
	b := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn B", "area_ha": "1"}, http.StatusCreated)
	aID, bID := a["id"].(string), b["id"].(string)
	c.do("POST", base+"/orchards/"+aID+"/blocks", map[string]any{"name": "K1", "area_ha": "2", "tree_count": 120, "bearing_count": 100},
		http.StatusCreated)
	c.do("POST", base+"/orchards/"+bID+"/blocks", map[string]any{"name": "K1", "area_ha": "1", "tree_count": 50, "bearing_count": 50},
		http.StatusCreated)

	npk := c.do("POST", base+"/products", map[string]any{"name": "NPK", "category_id": fert}, http.StatusCreated)
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "confirm": true, "items": []any{
		map[string]any{"product_id": npk["id"], "quantity": "300", "unit_id": kg, "unit_price": "20000"}}}, http.StatusCreated)
	// Bón phân cả hai vườn: 150 kg chia theo diện tích (A 100 kg, B 50 kg), 3 công × 300.000.
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-03", "confirm": true,
		"targets":  []any{map[string]any{"orchard_id": aID}, map[string]any{"orchard_id": bID}},
		"products": []any{map[string]any{"product_id": npk["id"], "quantity": "150", "unit_id": kg}},
		"labors":   []any{map[string]any{"workdays": "3", "rate_vnd": "300000"}}}, http.StatusCreated)

	hv := c.do("POST", base+"/harvests", map[string]any{"orchard_id": aID, "harvested_on": "2026-12-10", "confirm": true,
		"items": []any{map[string]any{"grade_id": grade1, "weight_kg": "1000"}}}, http.StatusCreated)
	if hv["status"] != "CONFIRMED" {
		c.do("POST", base+"/harvests/"+hv["id"].(string)+"/confirm", nil, http.StatusOK)
	}
	buyer := c.do("POST", base+"/buyers", map[string]any{"name": "Chú Tư"}, http.StatusCreated)
	c.do("POST", base+"/sales", map[string]any{"buyer_id": buyer["id"], "orchard_id": aID, "sold_on": "2026-12-11", "sale_type": "BY_WEIGHT",
		"confirm": true, "items": []any{map[string]any{"grade_id": grade1, "weight_kg": "1000", "unit_price_vnd": "90000"}}}, http.StatusCreated)
	c.do("POST", base+"/sales", map[string]any{"orchard_id": bID, "sold_on": "2026-12-12", "sale_type": "LUMP_SUM", "total_vnd": "30000000",
		"confirm": true}, http.StatusCreated)

	q := "?period=custom&from=2026-12-01&to=2026-12-31"
	cmp := c.do("GET", base+"/reports/orchards"+q, nil, http.StatusOK)
	ra := find(t, cmp["items"].([]any), "name", "Vườn A")
	expect(t, "A revenue", ra["revenue_vnd"], "90000000")
	expect(t, "A expense", ra["expense_vnd"], "2600000") // 100 kg × 20.000 + 2/3 × 900.000
	expect(t, "A yield", ra["yield_kg"], "1000")
	expect(t, "A kg/tree", ra["kg_per_tree"], "10")
	expect(t, "A cost/kg", ra["cost_per_kg"], "2600")
	expect(t, "A profit/ha", ra["profit_per_ha"], "43700000")
	rb := find(t, cmp["items"].([]any), "name", "Vườn B")
	expect(t, "B profit", rb["profit_vnd"], "28700000")
	if rb["cost_per_kg"] != nil {
		t.Fatalf("B sold lump sum without harvest: cost/kg should be empty, got %v", rb["cost_per_kg"])
	}
	expect(t, "best first", cmp["items"].([]any)[0].(map[string]any)["name"], "Vườn A")
	tot := cmp["total"].(map[string]any)
	expect(t, "total revenue", tot["revenue_vnd"], "120000000")
	expect(t, "total area", tot["area_ha"], "3")
	c.do("GET", base+"/reports/orchards?period=xyz", nil, http.StatusUnprocessableEntity)

	mat := c.do("GET", base+"/reports/materials"+q, nil, http.StatusOK)
	expect(t, "materials total", mat["total_vnd"], "3000000")
	m := mat["items"].([]any)[0].(map[string]any)
	expect(t, "npk qty", m["base_quantity"], "150")
	expect(t, "npk A", find(t, m["by_orchard"].([]any), "name", "Vườn A")["base_quantity"], "100")
	matB := c.do("GET", base+"/reports/materials"+q+"&orchard_id="+bID, nil, http.StatusOK)
	expect(t, "materials B", matB["total_vnd"], "1000000")

	lab := c.do("GET", base+"/reports/labor"+q, nil, http.StatusOK)
	expect(t, "workdays", lab["workdays"], "3")
	expect(t, "labor amount", lab["amount_vnd"], "900000")
	expect(t, "avg rate", lab["avg_rate_vnd"], "300000")
	expect(t, "A workdays", find(t, lab["by_orchard"].([]any), "name", "Vườn A")["workdays"], "2")
	expect(t, "monthly", lab["monthly"].([]any)[0].(map[string]any)["name"], "12/2026")

	sal := c.do("GET", base+"/reports/sales"+q, nil, http.StatusOK)
	expect(t, "sales amount", sal["amount_vnd"], "120000000")
	expect(t, "sales kg", sal["weight_kg"], "1000")
	expect(t, "lump sum", sal["lump_sum_vnd"], "30000000")
	tu := find(t, sal["by_buyer"].([]any), "name", "Chú Tư")
	expect(t, "buyer avg price", tu["avg_price_per_kg"], "90000")
	noName := find(t, sal["by_buyer"].([]any), "name", "Chưa ghi tên")
	if noName["avg_price_per_kg"] != nil {
		t.Fatalf("lump sum has no price/kg, got %v", noName["avg_price_per_kg"])
	}
	expect(t, "grade", find(t, sal["by_grade"].([]any), "name", "Loại 1")["weight_kg"], "1000")

	for _, format := range []string{"pdf", "xlsx"} {
		_, body := c.raw(base+"/exports/extended-report"+q+"&format="+format, http.StatusOK)
		if len(body) < 1000 {
			t.Fatalf("export %s: only %d bytes", format, len(body))
		}
	}

	inv := c.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000812", "role": "WORKER"}, http.StatusCreated)
	w, _ := register(t, h, "0912000812")
	w.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	w.do("GET", base+"/reports/orchards", nil, http.StatusForbidden)
	w.do("GET", base+"/reports/sales", nil, http.StatusForbidden)
}
