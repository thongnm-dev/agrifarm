package server

import (
	"net/http"
	"testing"
	"time"

	"github.com/thongnm-dev/agrifarm/backend/internal/syncapi"
)

func TestWarehousesLotsOrders(t *testing.T) {
	now := func() time.Time { return time.Date(2026, 12, 16, 9, 0, 0, 0, time.UTC) }
	h, _ := setupOpts(t, nil, Options{Now: now})
	c, _ := register(t, h, "0912000711")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	units := cat["units"].([]any)
	kg := find(t, units, "code", "kg")["id"].(string)
	bao := find(t, units, "code", "bao")["id"].(string)
	fert := find(t, cat["product_categories"].([]any), "code", "FERTILIZER")["id"].(string)
	fertilize := find(t, cat["activity_types"].([]any), "code", "FERTILIZE")["id"].(string)
	npk := c.do("POST", base+"/products", map[string]any{"name": "NPK", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "50"}}}, http.StatusCreated)
	npkID := npk["id"].(string)
	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)
	aID := a["id"].(string)

	// Kho chung có sẵn; thêm kho tại Vườn A, mỗi vườn chỉ một kho.
	whs := c.do("GET", base+"/warehouses", nil, http.StatusOK)["items"].([]any)
	if len(whs) != 1 || whs[0].(map[string]any)["is_default"] != true {
		t.Fatalf("default warehouse = %v", whs)
	}
	mainID := whs[0].(map[string]any)["id"].(string)
	wa := c.do("POST", base+"/warehouses", map[string]any{"name": "Kho vườn A", "orchard_id": aID}, http.StatusCreated)
	waID := wa["id"].(string)
	c.do("POST", base+"/warehouses", map[string]any{"name": "Kho 2", "orchard_id": aID}, http.StatusUnprocessableEntity)

	// Nhập 2 lô vào kho chung: lô L1 hết hạn 31/12/2026 (10 bao), lô L2 hết hạn 30/06/2027 (4 bao); 50 kg không ghi lô.
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "confirm": true, "items": []any{
		map[string]any{"product_id": npkID, "quantity": "10", "unit_id": bao, "unit_price": "1000000", "lot_code": "L1", "expires_on": "2026-12-31"},
		map[string]any{"product_id": npkID, "quantity": "4", "unit_id": bao, "unit_price": "1000000", "lot_code": "L2", "expires_on": "2027-06-30"},
		map[string]any{"product_id": npkID, "quantity": "50", "unit_id": kg, "unit_price": "20000"}}}, http.StatusCreated)
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "items": []any{
		map[string]any{"product_id": npkID, "quantity": "1", "unit_id": bao, "unit_price": "1", "expires_on": "31/12/2026"}}},
		http.StatusUnprocessableEntity)

	// Chuyển 3 bao lô L2 sang kho vườn A; chuyển quá số có bị từ chối; gửi lại cùng id không ghi hai lần.
	tr := map[string]any{"id": "0b4f7f7e-8b6a-4f43-9b39-2d7f0c1a0001", "transferred_on": "2026-12-05", "from_warehouse_id": mainID,
		"to_warehouse_id": waID, "items": []any{map[string]any{"product_id": npkID, "quantity": "150"}}}
	lots := c.do("GET", base+"/stock/lots?product_id="+npkID, nil, http.StatusOK)["items"].([]any)
	l2 := find(t, lots, "lot_code", "L2")
	tr["items"].([]any)[0].(map[string]any)["lot_id"] = l2["lot_id"]
	c.do("POST", base+"/stock-transfers", map[string]any{"transferred_on": "2026-12-05", "from_warehouse_id": mainID, "to_warehouse_id": waID,
		"items": []any{map[string]any{"product_id": npkID, "quantity": "250", "lot_id": l2["lot_id"]}}}, http.StatusUnprocessableEntity)
	res := c.do("POST", base+"/stock-transfers", tr, http.StatusCreated)
	if n := len(res["items"].([]any)); n != 2 {
		t.Fatalf("transfer legs = %d", n)
	}
	c.do("POST", base+"/stock-transfers", tr, http.StatusCreated)

	// Tồn cả trang trại không đổi khi chuyển kho, giá bình quân không đổi.
	p := c.do("GET", base+"/products/"+npkID, nil, http.StatusOK)
	expect(t, "farm stock", p["stock_qty"], "750")
	avg := p["avg_cost"]
	expect(t, "main stock", find(t, c.do("GET", base+"/stock?warehouse_id="+mainID, nil, http.StatusOK)["items"].([]any), "id", npkID)["stock_qty"], "600")
	expect(t, "A stock", find(t, c.do("GET", base+"/stock?warehouse_id="+waID, nil, http.StatusOK)["items"].([]any), "id", npkID)["stock_qty"], "150")

	// Bón phân cho Vườn A xuất từ kho vườn A; 120 kg không ghi lô trừ vào lô L2 ở kho A (FEFO).
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": fertilize, "performed_on": "2026-12-06", "confirm": true,
		"targets":  []any{map[string]any{"orchard_id": aID}},
		"products": []any{map[string]any{"product_id": npkID, "quantity": "120", "unit_id": kg}}}, http.StatusCreated)
	expect(t, "A stock after use", find(t, c.do("GET", base+"/stock?warehouse_id="+waID, nil, http.StatusOK)["items"].([]any), "id", npkID)["stock_qty"], "30")
	expect(t, "avg unchanged by transfer", c.do("GET", base+"/products/"+npkID, nil, http.StatusOK)["avg_cost"], avg.(string))
	aLots := c.do("GET", base+"/stock/lots?warehouse_id="+waID, nil, http.StatusOK)["items"].([]any)
	expect(t, "lot L2 in A", find(t, aLots, "lot_code", "L2")["quantity"], "30")

	// Sắp hết hạn trong 30 ngày: chỉ lô L1 (còn 15 ngày) ở kho chung.
	exp := c.do("GET", base+"/stock/lots?expiring_within_days=30", nil, http.StatusOK)["items"].([]any)
	if len(exp) != 1 {
		t.Fatalf("expiring = %v", exp)
	}
	e := exp[0].(map[string]any)
	expect(t, "expiring lot", e["lot_code"], "L1")
	expect(t, "expiring qty", e["quantity"], "500")
	if e["days_left"] != float64(15) {
		t.Fatalf("days_left = %v", e["days_left"])
	}

	// Kiểm kê theo kho: kho A đếm được 25 kg → điều chỉnh -5 ở kho A.
	adj := c.do("POST", base+"/stock-counts", map[string]any{"product_id": npkID, "warehouse_id": waID, "counted_on": "2026-12-07",
		"counted_quantity": "25", "reason": "Hao hụt"}, http.StatusCreated)
	expect(t, "adjust", adj["base_quantity"], "-5")
	expect(t, "farm stock after count", c.do("GET", base+"/products/"+npkID, nil, http.StatusOK)["stock_qty"], "625")

	// Không ngừng dùng kho còn hàng; kho chung không ngừng dùng được.
	c.do("PUT", base+"/warehouses/"+waID, map[string]any{"name": "Kho vườn A", "orchard_id": aID, "archived": true, "version": wa["version"]},
		http.StatusConflict)
	c.do("PUT", base+"/warehouses/"+mainID, map[string]any{"name": "Kho chung", "archived": true, "version": whs[0].(map[string]any)["version"]},
		http.StatusConflict)

	// Đơn đặt hàng: 20 bao, nhận 15 bao (mua chịu) rồi 5 bao.
	sup := c.do("POST", base+"/suppliers", map[string]any{"name": "Đại lý Hai Lúa"}, http.StatusCreated)
	c.do("POST", base+"/purchase-orders", map[string]any{"ordered_on": "2026-12-08", "items": []any{
		map[string]any{"product_id": npkID, "quantity": "1", "unit_id": bao, "unit_price": "1"}}}, http.StatusUnprocessableEntity)
	po := c.do("POST", base+"/purchase-orders", map[string]any{"supplier_id": sup["id"], "ordered_on": "2026-12-08", "expected_on": "2026-12-12",
		"warehouse_id": waID, "items": []any{map[string]any{"product_id": npkID, "quantity": "20", "unit_id": bao, "unit_price": "950000"}}},
		http.StatusCreated)
	poID := po["id"].(string)
	expect(t, "order draft", po["status"], "DRAFT")
	expect(t, "order total", po["total_vnd"], "19000000")
	line := po["items"].([]any)[0].(map[string]any)["id"].(string)
	c.do("POST", base+"/purchase-orders/"+poID+"/receive", map[string]any{"received_on": "2026-12-13",
		"items": []any{map[string]any{"order_item_id": line, "quantity": "1"}}}, http.StatusConflict)
	po["confirm"] = true
	po = c.do("PUT", base+"/purchase-orders/"+poID, po, http.StatusOK)
	expect(t, "ordered", po["status"], "ORDERED")
	line = po["items"].([]any)[0].(map[string]any)["id"].(string) // sửa đơn thay toàn bộ dòng
	if po["overdue"] != true {
		t.Fatalf("order expected 12/12 should be overdue on 16/12")
	}
	rc := c.do("POST", base+"/purchase-orders/"+poID+"/receive", map[string]any{"received_on": "2026-12-13", "on_credit": true,
		"due_on": "2027-01-13", "items": []any{map[string]any{"order_item_id": line, "quantity": "15", "lot_code": "L3", "expires_on": "2027-12-31"}}},
		http.StatusCreated)
	expect(t, "receipt status", rc["status"], "CONFIRMED")
	expect(t, "receipt total", rc["total_vnd"], "14250000")
	expect(t, "receipt warehouse", rc["warehouse_id"], waID)
	expect(t, "receipt order", rc["order_id"], poID)
	expect(t, "receipt credit", rc["outstanding_vnd"], "14250000")
	po = c.do("GET", base+"/purchase-orders/"+poID, nil, http.StatusOK)
	expect(t, "partial", po["status"], "PARTIAL")
	expect(t, "remaining", po["items"].([]any)[0].(map[string]any)["remaining_quantity"], "5")
	c.do("POST", base+"/purchase-orders/"+poID+"/cancel", nil, http.StatusConflict)
	rc2 := c.do("POST", base+"/purchase-orders/"+poID+"/receive", map[string]any{"received_on": "2026-12-14",
		"items": []any{map[string]any{"order_item_id": line, "quantity": "5"}}}, http.StatusCreated)
	expect(t, "received", c.do("GET", base+"/purchase-orders/"+poID, nil, http.StatusOK)["status"], "RECEIVED")
	c.do("POST", base+"/purchase-orders/"+poID+"/receive", map[string]any{"received_on": "2026-12-14",
		"items": []any{map[string]any{"order_item_id": line, "quantity": "1"}}}, http.StatusConflict)
	// Hủy phiếu nhận lần 2: đơn quay lại nhận một phần.
	c.do("POST", base+"/purchases/"+rc2["id"].(string)+"/cancel", nil, http.StatusOK)
	expect(t, "back to partial", c.do("GET", base+"/purchase-orders/"+poID, nil, http.StatusOK)["status"], "PARTIAL")
	if n := len(c.do("GET", base+"/purchase-orders?status=OPEN", nil, http.StatusOK)["items"].([]any)); n != 1 {
		t.Fatalf("open orders = %d", n)
	}
	expect(t, "A stock after receipt", find(t, c.do("GET", base+"/stock?warehouse_id="+waID, nil, http.StatusOK)["items"].([]any), "id", npkID)["stock_qty"], "775")

	// Công nhân xem được kho và lô (không có tiền) nhưng không chuyển kho, không xem đơn đặt hàng.
	inv := c.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000712", "role": "WORKER"}, http.StatusCreated)
	w, _ := register(t, h, "0912000712")
	w.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	w.do("GET", base+"/warehouses", nil, http.StatusOK)
	w.do("GET", base+"/stock/lots", nil, http.StatusOK)
	w.do("POST", base+"/stock-transfers", tr, http.StatusForbidden)
	w.do("GET", base+"/purchase-orders", nil, http.StatusForbidden)

	syncapi.SettleWindow = 0
	pull := c.do("GET", base+"/sync/pull?cursor=0&limit=500", nil, http.StatusOK)
	found := false
	for _, ch := range pull["changes"].([]any) {
		if ch.(map[string]any)["type"] == "warehouses" {
			found = true
		}
	}
	if !found {
		t.Fatal("warehouses not in pull")
	}
}
