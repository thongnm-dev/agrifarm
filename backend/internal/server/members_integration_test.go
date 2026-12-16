package server

import (
	"net/http"
	"testing"
)

func TestMembersAndRoles(t *testing.T) {
	h := setup(t)
	owner, _ := register(t, h, "0912000201")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	farmID := f["id"].(string)
	base := "/api/v1/farms/" + farmID
	cat := owner.do("GET", base+"/catalog", nil, http.StatusOK)
	spray := find(t, cat["activity_types"].([]any), "code", "SPRAY")["id"].(string)
	a := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)

	// Mời trước khi người đó có tài khoản; số viết kiểu +84 vẫn khớp.
	owner.do("POST", base+"/members/invitations", map[string]any{"phone": "abc", "role": "WORKER"}, http.StatusUnprocessableEntity)
	owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000202", "role": "OWNER"}, http.StatusUnprocessableEntity)
	inv := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "+84912000202", "full_name": "Anh Ba", "role": "VIEWER"},
		http.StatusCreated)
	// Mời lại cùng số: cập nhật vai trò, không tạo lời mời thứ hai.
	inv2 := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000202", "role": "WORKER"}, http.StatusCreated)
	expect(t, "same invitation", inv2["id"], inv["id"].(string))
	expect(t, "updated role", inv2["role"], "WORKER")

	worker, _ := register(t, h, "0912000202")
	stranger, _ := register(t, h, "0912000203")
	worker.do("GET", base, nil, http.StatusNotFound) // chưa chấp nhận thì chưa vào được

	mine := worker.do("GET", "/api/v1/invitations", nil, http.StatusOK)["items"].([]any)
	if len(mine) != 1 {
		t.Fatalf("worker invitations = %v", mine)
	}
	expect(t, "farm name", mine[0].(map[string]any)["farm_name"], "Trang trại")
	invID := inv["id"].(string)
	stranger.do("POST", "/api/v1/invitations/"+invID+"/accept", nil, http.StatusNotFound)
	joined := worker.do("POST", "/api/v1/invitations/"+invID+"/accept", nil, http.StatusOK)
	expect(t, "joined role", joined["role"], "WORKER")
	worker.do("POST", "/api/v1/invitations/"+invID+"/accept", nil, http.StatusConflict)

	// Công nhân: ghi nháp được, không xác nhận, không thấy tiền, không quản lý thành viên.
	act := worker.do("POST", base+"/activities", map[string]any{"activity_type_id": spray, "performed_on": "2026-12-03",
		"targets": []any{map[string]any{"orchard_id": a["id"]}}}, http.StatusCreated)
	expect(t, "worker draft", act["status"], "DRAFT")
	worker.do("POST", base+"/activities/"+act["id"].(string)+"/confirm", nil, http.StatusForbidden)
	worker.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000203", "role": "WORKER"}, http.StatusForbidden)
	worker.do("GET", base+"/finance/summary", nil, http.StatusForbidden)

	l := owner.do("GET", base+"/members", nil, http.StatusOK)
	members := l["members"].([]any)
	if len(members) != 2 {
		t.Fatalf("members = %v", members)
	}
	ownerRow := members[0].(map[string]any)
	workerRow := members[1].(map[string]any)
	expect(t, "first is owner", ownerRow["role"], "OWNER")
	if ownerRow["is_me"] != true {
		t.Fatalf("owner row should be me: %v", ownerRow)
	}
	owner.do("PUT", base+"/members/"+ownerRow["id"].(string)+"/role", map[string]any{"role": "VIEWER"}, http.StatusConflict)
	owner.do("POST", base+"/members/"+ownerRow["id"].(string)+"/remove", nil, http.StatusConflict)

	wl := worker.do("GET", base+"/members", nil, http.StatusOK)
	if p := wl["members"].([]any)[0].(map[string]any)["phone"]; p != "" {
		t.Fatalf("worker should not see owner phone, got %v", p)
	}

	// Lên quản lý: xác nhận được và thấy tiền.
	owner.do("PUT", base+"/members/"+workerRow["id"].(string)+"/role", map[string]any{"role": "MANAGER"}, http.StatusOK)
	worker.do("POST", base+"/activities/"+act["id"].(string)+"/confirm", nil, http.StatusOK)
	worker.do("GET", base+"/finance/summary", nil, http.StatusOK)

	// Thu hồi lời mời chưa xử lý; người bị thu hồi không chấp nhận được.
	inv3 := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000203", "role": "VIEWER"}, http.StatusCreated)
	owner.do("POST", base+"/members/invitations/"+inv3["id"].(string)+"/revoke", nil, http.StatusNoContent)
	stranger.do("POST", "/api/v1/invitations/"+inv3["id"].(string)+"/accept", nil, http.StatusConflict)
	owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000202", "role": "VIEWER"}, http.StatusConflict)

	// Gỡ thành viên: mất quyền ngay; mời lại và chấp nhận thì khôi phục.
	owner.do("POST", base+"/members/"+workerRow["id"].(string)+"/remove", nil, http.StatusNoContent)
	worker.do("GET", base, nil, http.StatusNotFound)
	inv4 := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000202", "role": "VIEWER"}, http.StatusCreated)
	worker.do("POST", "/api/v1/invitations/"+inv4["id"].(string)+"/accept", nil, http.StatusOK)
	worker.do("GET", base, nil, http.StatusOK)
	worker.do("POST", base+"/leave", nil, http.StatusNoContent)
	worker.do("GET", base, nil, http.StatusNotFound)
	owner.do("POST", base+"/leave", nil, http.StatusConflict)
}

func TestMergeDuplicateProducts(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000301")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	units := cat["units"].([]any)
	kg := find(t, units, "code", "kg")["id"].(string)
	bao := find(t, units, "code", "bao")["id"].(string)
	fert := find(t, cat["product_categories"].([]any), "code", "FERTILIZER")["id"].(string)
	pest := find(t, cat["product_categories"].([]any), "code", "PESTICIDE")["id"].(string)
	fertilize := find(t, cat["activity_types"].([]any), "code", "FERTILIZE")["id"].(string)
	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)

	keep := c.do("POST", base+"/products", map[string]any{"name": "Phân NPK", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "50"}}}, http.StatusCreated)
	dup := c.do("POST", base+"/products", map[string]any{"name": "phan npk", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "50"}}}, http.StatusCreated)
	odd := c.do("POST", base+"/products", map[string]any{"name": "phân  NPK ", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "25"}}}, http.StatusCreated)
	liquid := c.do("POST", base+"/products", map[string]any{"name": "Thuốc lỏng", "category_id": pest,
		"pesticide": map[string]any{"formulation": "SL"}}, http.StatusCreated)

	groups := c.do("GET", base+"/products/duplicates", nil, http.StatusOK)["items"].([]any)
	if len(groups) != 1 || len(groups[0].(map[string]any)["products"].([]any)) != 3 {
		t.Fatalf("duplicate groups = %v", groups)
	}

	// 10 bao × 50 kg giá 1.000.000/bao vào bản chính, 10 bao giá 1.500.000/bao vào bản trùng.
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "confirm": true, "items": []any{
		map[string]any{"product_id": keep["id"], "quantity": "10", "unit_id": bao, "unit_price": "1000000"},
		map[string]any{"product_id": dup["id"], "quantity": "10", "unit_id": bao, "unit_price": "1500000"}}}, http.StatusCreated)
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-03", "confirm": true,
		"targets":  []any{map[string]any{"orchard_id": a["id"]}},
		"products": []any{map[string]any{"product_id": dup["id"], "quantity": "100", "unit_id": kg}}}, http.StatusCreated)

	dupID := dup["id"].(string)
	c.do("POST", base+"/products/"+dupID+"/merge", map[string]any{"into_id": dupID}, http.StatusUnprocessableEntity)
	c.do("POST", base+"/products/"+dupID+"/merge", map[string]any{"into_id": liquid["id"]}, http.StatusConflict)
	c.do("POST", base+"/products/"+odd["id"].(string)+"/merge", map[string]any{"into_id": keep["id"]}, http.StatusConflict)

	merged := c.do("POST", base+"/products/"+dupID+"/merge", map[string]any{"into_id": keep["id"]}, http.StatusOK)
	// 1000 kg nhập, giá bình quân 25.000/kg; dùng 100 kg → còn 900 kg.
	expect(t, "stock", merged["stock_qty"], "900")
	expect(t, "avg cost", merged["avg_cost"], "25000")
	c.do("GET", base+"/products/"+dupID, nil, http.StatusNotFound)
	c.do("POST", base+"/products/"+dupID+"/merge", map[string]any{"into_id": keep["id"]}, http.StatusConflict)

	// Bản nháp offline còn tham chiếu sản phẩm cũ vẫn lưu được, gắn sang bản chính.
	act := c.do("POST", base+"/activities", map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-05",
		"targets":  []any{map[string]any{"orchard_id": a["id"]}},
		"products": []any{map[string]any{"product_id": dupID, "quantity": "1", "unit_id": bao}}}, http.StatusCreated)
	line := act["products"].([]any)[0].(map[string]any)
	expect(t, "redirected product", line["product_id"], keep["id"].(string))

	// Chi phí vật tư của hoạt động đã xác nhận được tính lại theo giá bình quân mới: 100 kg × 25.000.
	sum := c.do("GET", base+"/finance/summary?period=custom&from=2026-12-01&to=2026-12-31", nil, http.StatusOK)
	expect(t, "material cost", sum["material_vnd"], "2500000")
}
