package server

import (
	"fmt"
	"net/http"
	"testing"
)

// Sửa khu vực và sản phẩm từ app: chỉ gửi các trường app có, phần còn lại phải giữ nguyên.
func TestEditBlockVarietyAndProductKeepsUnsentFields(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912345671")
	base := "/api/v1/farms/" + c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)["id"].(string)
	oid := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A"}, http.StatusCreated)["id"].(string)
	blocks := base + "/orchards/" + oid + "/blocks"

	b := c.do("POST", blocks, map[string]any{"name": "Khu 1", "variety_name": " Ri6 ", "planting_area_code": "VN-01", "tree_count": 10}, http.StatusCreated)
	expect(t, "variety created by name", b["variety_name"], "Ri6")
	b2 := c.do("POST", blocks, map[string]any{"name": "Khu 2", "variety_name": "RI6"}, http.StatusCreated)
	expect(t, "variety reused ignoring case", b2["variety_id"], b["variety_id"].(string))

	path := blocks + "/" + b["id"].(string)
	up := c.do("PUT", path, map[string]any{"name": "Khu 1B", "variety_name": "Dona", "planted_year": 2019, "version": b["version"]}, http.StatusOK)
	expect(t, "name", up["name"], "Khu 1B")
	expect(t, "variety", up["variety_name"], "Dona")
	expect(t, "planting area code kept", up["planting_area_code"], "VN-01")
	expect(t, "tree count kept", fmt.Sprint(up["tree_count"]), "10")
	c.do("PUT", path, map[string]any{"name": "X", "variety_name": "Musang King", "version": b["version"]}, http.StatusConflict)
	items := c.do("GET", base+"/varieties", nil, http.StatusOK)["items"].([]any)
	expect(t, "stale edit adds no variety", fmt.Sprint(len(items)), "2")

	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	pesticide, unit := find(t, cat["product_categories"].([]any), "code", "PESTICIDE")["id"], find(t, cat["units"].([]any), "code", "goi")["id"]
	p := c.do("POST", base+"/products", map[string]any{"name": "Aliette", "category_id": pesticide, "notes": "Kho lạnh",
		"conversions": []any{map[string]any{"unit_id": unit, "factor_to_base": "100"}},
		"pesticide":   map[string]any{"formulation": "WP", "phi_days": 7, "registration_no": "123/CNĐKT"}}, http.StatusCreated)
	pp := base + "/products/" + p["id"].(string)
	e := c.do("PUT", pp, map[string]any{"name": "Aliette 80WP", "category_id": pesticide, "version": p["version"],
		"pesticide": map[string]any{"formulation": "WP", "phi_days": 14}}, http.StatusOK)
	pi := e["pesticide"].(map[string]any)
	expect(t, "phi", fmt.Sprint(pi["phi_days"]), "14")
	expect(t, "registration kept", pi["registration_no"], "123/CNĐKT")
	expect(t, "notes kept", e["notes"], "Kho lạnh")
	expect(t, "conversions kept", fmt.Sprint(len(e["conversions"].([]any))), "1")
	e = c.do("PUT", pp, map[string]any{"name": "Aliette 80WP", "category_id": pesticide, "version": e["version"],
		"conversions": []any{}, "archived": true}, http.StatusOK)
	expect(t, "conversions cleared", fmt.Sprint(len(e["conversions"].([]any))), "0")
	expect(t, "archived", fmt.Sprint(e["archived"]), "true")
}
