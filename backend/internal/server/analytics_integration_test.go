package server

import (
	"net/http"
	"strings"
	"testing"
)

func TestSeasonAnalytics(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000911")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	grade1 := find(t, cat["harvest_grades"].([]any), "name", "Loại 1")["id"].(string)

	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)
	aID := a["id"].(string)
	c.do("POST", base+"/orchards/"+aID+"/blocks", map[string]any{"name": "K1", "area_ha": "2", "tree_count": 120, "bearing_count": 100},
		http.StatusCreated)

	expense := func(category, on, amount string) {
		c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": category, "orchard_id": aID,
			"occurred_on": on, "amount_vnd": amount, "confirm": true}, http.StatusCreated)
	}
	harvest := func(on, kg string) {
		hv := c.do("POST", base+"/harvests", map[string]any{"orchard_id": aID, "harvested_on": on, "confirm": true,
			"items": []any{map[string]any{"grade_id": grade1, "weight_kg": kg}}}, http.StatusCreated)
		if hv["status"] != "CONFIRMED" {
			c.do("POST", base+"/harvests/"+hv["id"].(string)+"/confirm", nil, http.StatusOK)
		}
	}

	// Vụ trước: 10 triệu, 1.000 kg. Vụ này: 15 triệu (xăng dầu +2 triệu, điện +3 triệu), 1.500 kg.
	v1 := c.do("POST", base+"/orchards/"+aID+"/crop-cycles", map[string]any{"name": "Vụ 2025", "start_date": "2025-01-01"}, http.StatusCreated)
	expense("FUEL", "2025-03-01", "10000000")
	harvest("2025-11-01", "1000")
	c.do("POST", base+"/crop-cycles/"+v1["id"].(string)+"/close", map[string]any{"end_date": "2025-12-31"}, http.StatusOK)
	c.do("POST", base+"/orchards/"+aID+"/crop-cycles", map[string]any{"name": "Vụ 2026", "start_date": "2026-01-01"}, http.StatusCreated)
	expense("FUEL", "2026-03-01", "12000000")
	expense("ELECTRICITY", "2026-04-01", "3000000")
	harvest("2026-11-01", "1500")

	r := c.do("GET", base+"/analytics/seasons", nil, http.StatusOK)
	items := r["items"].([]any)
	if len(items) != 2 {
		t.Fatalf("expected 2 seasons, got %d", len(items))
	}
	cur := items[0].(map[string]any)
	expect(t, "newest first", cur["crop_cycle_name"], "Vụ 2026")
	expect(t, "expense", cur["expense_vnd"], "15000000")
	expect(t, "yield", cur["yield_kg"], "1500")
	expect(t, "cost/kg", cur["cost_per_kg"], "10000")
	expect(t, "kg/tree", cur["kg_per_tree"], "15")
	expect(t, "kg/ha", cur["kg_per_ha"], "750")
	expect(t, "cost/tree", cur["cost_per_tree"], "150000")
	ch := cur["change"].(map[string]any)
	expect(t, "prev", ch["prev_crop_cycle_name"], "Vụ 2025")
	expect(t, "expense pct", ch["expense_pct"], "50")
	expect(t, "yield pct", ch["yield_pct"], "50")
	expect(t, "cost/kg pct", ch["cost_per_kg_pct"], "0")
	drivers := ch["drivers"].([]any)
	if len(drivers) != 2 {
		t.Fatalf("drivers = %v", drivers)
	}
	expect(t, "top driver", drivers[0].(map[string]any)["key"], "ELECTRICITY")
	expect(t, "driver delta", drivers[0].(map[string]any)["delta_vnd"], "3000000")

	old := items[1].(map[string]any)
	if old["bearing_trees"] != float64(100) {
		t.Fatalf("old trees (first record when none before end) = %v", old["bearing_trees"])
	}
	if old["change"] != nil {
		t.Fatalf("first season has no previous, got %v", old["change"])
	}
	bm := r["benchmark"].(map[string]any)
	if bm["closed_seasons"] != float64(1) {
		t.Fatalf("closed seasons = %v", bm["closed_seasons"])
	}
	expect(t, "benchmark cost/kg", bm["cost_per_kg"], "10000")

	one := c.do("GET", base+"/analytics/seasons?orchard_id="+aID+"&limit=1", nil, http.StatusOK)
	if n := len(one["items"].([]any)); n != 1 {
		t.Fatalf("limit=1 returned %d", n)
	}
	// Vụ liền trước vẫn được so sánh dù nằm ngoài giới hạn.
	if one["items"].([]any)[0].(map[string]any)["change"] == nil {
		t.Fatal("change missing with limit=1")
	}
	c.do("GET", base+"/analytics/seasons?limit=99", nil, http.StatusUnprocessableEntity)

	for _, format := range []string{"pdf", "xlsx"} {
		resp, body := c.raw(base+"/exports/extended-report?period=year&orchard_id="+aID+"&format="+format, http.StatusOK)
		if len(body) < 1000 {
			t.Fatalf("export %s: only %d bytes", format, len(body))
		}
		if cd := resp.Header().Get("Content-Disposition"); !strings.Contains(cd, "vuon-a") {
			t.Fatalf("file name should name the orchard: %s", cd)
		}
	}
}
