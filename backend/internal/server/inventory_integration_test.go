package server

import (
	"net/http"
	"testing"
)

func find(t *testing.T, items []any, key, value string) map[string]any {
	t.Helper()
	for _, it := range items {
		m := it.(map[string]any)
		if m[key] == value {
			return m
		}
	}
	t.Fatalf("no item with %s=%s", key, value)
	return nil
}

func TestCycleInventoryActivityFlow(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912345678")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	units := cat["units"].([]any)
	kg := find(t, units, "code", "kg")["id"].(string)
	ml := find(t, units, "code", "ml")["id"].(string)
	bao := find(t, units, "code", "bao")["id"].(string)
	fert := find(t, cat["product_categories"].([]any), "code", "FERTILIZER")["id"].(string)
	pest := find(t, cat["product_categories"].([]any), "code", "PESTICIDE")["id"].(string)
	fertilize := find(t, cat["activity_types"].([]any), "code", "FERTILIZE")["id"].(string)
	stage := find(t, cat["growth_stage_templates"].([]any), "code", "FRUIT_DEVELOPMENT")["id"].(string)

	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)
	b := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn B", "area_ha": "1"}, http.StatusCreated)
	aID, bID := a["id"].(string), b["id"].(string)

	// Mùa vụ: mở vụ, vườn thành "Đang hoạt động"; không mở được vụ thứ hai.
	cy := c.do("POST", base+"/orchards/"+aID+"/crop-cycles", map[string]any{"name": "Vụ 2026-2027", "start_date": "2026-06-01",
		"initial_stage_template_id": stage}, http.StatusCreated)
	if cy["current_stage"].(map[string]any)["code"] != "FRUIT_DEVELOPMENT" {
		t.Fatalf("unexpected current stage %v", cy["current_stage"])
	}
	c.do("POST", base+"/orchards/"+aID+"/crop-cycles", map[string]any{"name": "X", "start_date": "2026-07-01"}, http.StatusConflict)
	if got := c.do("GET", base+"/orchards/"+aID, nil, http.StatusOK); got["display_status"] != "ACTIVE" {
		t.Fatalf("orchard with open cycle should be ACTIVE, got %v", got["display_status"])
	}

	// Sản phẩm: phân bón gốc kg có quy đổi bao = 50 kg; thuốc WG gợi ý đơn vị gốc g.
	npk := c.do("POST", base+"/products", map[string]any{"name": "NPK 16-16-8", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "50"}}}, http.StatusCreated)
	if npk["base_unit_code"] != "kg" {
		t.Fatalf("fertilizer base unit should be kg, got %v", npk["base_unit_code"])
	}
	actara := c.do("POST", base+"/products", map[string]any{"name": "Actara 25WG", "category_id": pest,
		"pesticide": map[string]any{"active_ingredient": "Thiamethoxam", "formulation": "wg", "phi_days": 7}}, http.StatusCreated)
	if actara["base_unit_code"] != "g" {
		t.Fatalf("WG pesticide base unit should be g, got %v", actara["base_unit_code"])
	}
	npkID := npk["id"].(string)

	// Nhập kho 10 bao × 1.250.000 = 500 kg, BQ 25.000 đ/kg.
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "confirm": true,
		"items": []any{map[string]any{"product_id": npkID, "quantity": "10", "unit_id": bao, "unit_price": "1250000"}}}, http.StatusCreated)
	p := c.do("GET", base+"/products/"+npkID, nil, http.StatusOK)
	if p["stock_qty"] != "500" || p["avg_cost"] != "25000" {
		t.Fatalf("stock=%v avg=%v", p["stock_qty"], p["avg_cost"])
	}
	// Đơn vị khác chiều đo bị từ chối.
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01",
		"items": []any{map[string]any{"product_id": npkID, "quantity": "1", "unit_id": ml, "unit_price": "1"}}}, http.StatusUnprocessableEntity)

	// Bón 30 kg cho hai vườn, chia theo diện tích 2:1, kèm 1 công × 300.000.
	act := map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-05",
		"targets":  []any{map[string]any{"orchard_id": aID}, map[string]any{"orchard_id": bID}},
		"products": []any{map[string]any{"product_id": npkID, "quantity": "30", "unit_id": kg}},
		"labors":   []any{map[string]any{"workdays": "1", "rate_vnd": "300000"}}}
	draft := c.do("POST", base+"/activities", act, http.StatusCreated)
	if draft["status"] != "DRAFT" || draft["total_cost_vnd"] != nil {
		t.Fatalf("draft should have no confirmed cost: %v", draft)
	}
	// Bản nháp không làm đổi tồn kho.
	if p := c.do("GET", base+"/products/"+npkID, nil, http.StatusOK); p["stock_qty"] != "500" {
		t.Fatalf("draft must not change stock, got %v", p["stock_qty"])
	}
	actID := draft["id"].(string)
	conf := c.do("POST", base+"/activities/"+actID+"/confirm", nil, http.StatusOK)
	if conf["material_cost_vnd"] != "750000" || conf["labor_cost_vnd"] != "300000" || conf["total_cost_vnd"] != "1050000" {
		t.Fatalf("costs: material=%v labor=%v total=%v", conf["material_cost_vnd"], conf["labor_cost_vnd"], conf["total_cost_vnd"])
	}
	targets := conf["targets"].([]any)
	if targets[0].(map[string]any)["crop_cycle_id"] != cy["id"] || targets[1].(map[string]any)["crop_cycle_id"] != nil {
		t.Fatalf("crop cycle should attach only to orchard A: %v", targets)
	}
	// Bản đã xác nhận không sửa được.
	act["version"] = conf["version"]
	c.do("PUT", base+"/activities/"+actID, act, http.StatusConflict)

	// Phiếu nhập ghi lùi ngày làm thay đổi giá xuất: (100×31.000 + 500×25.000)/600 = 26.000.
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-11-25", "confirm": true,
		"items": []any{map[string]any{"product_id": npkID, "quantity": "100", "unit_id": kg, "unit_price": "31000"}}}, http.StatusCreated)
	again := c.do("GET", base+"/activities/"+actID, nil, http.StatusOK)
	if again["material_cost_vnd"] != "780000" {
		t.Fatalf("backdated receipt should recost issue to 780000, got %v", again["material_cost_vnd"])
	}
	p = c.do("GET", base+"/products/"+npkID, nil, http.StatusOK)
	if p["stock_qty"] != "570" {
		t.Fatalf("stock after issue = %v", p["stock_qty"])
	}

	// Nhật ký lọc theo vườn.
	list := c.do("GET", base+"/activities?orchard_id="+bID, nil, http.StatusOK)
	if n := len(list["items"].([]any)); n != 1 {
		t.Fatalf("expected 1 activity for orchard B, got %d", n)
	}

	// Kiểm kê: đếm được 565 kg → điều chỉnh -5 kg.
	adj := c.do("POST", base+"/stock-counts", map[string]any{"product_id": npkID, "counted_on": "2026-12-10",
		"counted_quantity": "565", "reason": "Hao hụt"}, http.StatusCreated)
	if adj["base_quantity"] != "-5" {
		t.Fatalf("adjustment qty %v", adj["base_quantity"])
	}

	// Hủy hoạt động đã xác nhận: cần lý do, trả hàng về kho.
	c.do("POST", base+"/activities/"+actID+"/cancel", map[string]any{}, http.StatusUnprocessableEntity)
	c.do("POST", base+"/activities/"+actID+"/cancel", map[string]any{"reason": "Ghi nhầm"}, http.StatusOK)
	if p := c.do("GET", base+"/products/"+npkID, nil, http.StatusOK); p["stock_qty"] != "595" {
		t.Fatalf("cancel should return stock, got %v", p["stock_qty"])
	}
	st := c.do("GET", base+"/stock", nil, http.StatusOK)
	if st["negative_count"].(float64) != 0 {
		t.Fatalf("unexpected negative stock %v", st)
	}

	// Chốt mùa vụ; sau đó không ghi được hoạt động đã xác nhận vào kỳ đã chốt.
	c.do("POST", base+"/crop-cycles/"+cy["id"].(string)+"/close", map[string]any{"end_date": "2026-12-31"}, http.StatusOK)
	act2 := map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-20", "confirm": true,
		"targets": []any{map[string]any{"orchard_id": aID}}}
	c.do("POST", base+"/activities", act2, http.StatusConflict)
}
