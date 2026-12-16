package server

import (
	"net/http"
	"testing"
	"time"

	"github.com/thongnm-dev/agrifarm/backend/internal/syncapi"
)

func TestSuppliersAndLedgers(t *testing.T) {
	now := func() time.Time { return time.Date(2026, 12, 16, 9, 0, 0, 0, time.UTC) }
	h, _ := setupOpts(t, nil, Options{Now: now})
	c, _ := register(t, h, "0912000611")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	bao := find(t, cat["units"].([]any), "code", "bao")["id"].(string)
	fert := find(t, cat["product_categories"].([]any), "code", "FERTILIZER")["id"].(string)
	npk := c.do("POST", base+"/products", map[string]any{"name": "NPK", "category_id": fert,
		"conversions": []any{map[string]any{"unit_id": bao, "factor_to_base": "50"}}}, http.StatusCreated)

	// Nhà cung cấp: trùng tên không dấu trả bản đã có; đổi tên cập nhật cả phiếu cũ.
	sup := c.do("POST", base+"/suppliers", map[string]any{"name": "Đại lý Hai Lúa", "phone": "0909000111"}, http.StatusCreated)
	supID := sup["id"].(string)
	dup := c.do("POST", base+"/suppliers", map[string]any{"name": "dai ly  hai lua"}, http.StatusCreated)
	expect(t, "supplier dedupe", dup["id"], supID)
	other := c.do("POST", base+"/suppliers", map[string]any{"name": "Cửa hàng Ba Tâm"}, http.StatusCreated)
	c.do("PUT", base+"/suppliers/"+other["id"].(string), map[string]any{"name": "Đại lý Hai Lúa", "version": other["version"]},
		http.StatusUnprocessableEntity)

	item := func(qty, price string) []any {
		return []any{map[string]any{"product_id": npk["id"], "quantity": qty, "unit_id": bao, "unit_price": price}}
	}
	// Mua chịu phải chọn nhà cung cấp và không áp dụng cho tồn đầu kỳ.
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "on_credit": true, "items": item("1", "1")},
		http.StatusUnprocessableEntity)
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "on_credit": true, "supplier_id": supID,
		"is_opening_balance": true, "items": item("1", "1")}, http.StatusUnprocessableEntity)

	p1 := c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "on_credit": true, "supplier_id": supID,
		"due_on": "2026-12-10", "paid_on": "2026-12-01", "confirm": true, "items": item("10", "1000000")}, http.StatusCreated)
	p1ID := p1["id"].(string)
	expect(t, "supplier name copied", p1["supplier_name"], "Đại lý Hai Lúa")
	if p1["paid_on"] != nil {
		t.Fatalf("credit purchase should have no paid_on, got %v", p1["paid_on"])
	}
	expect(t, "p1 outstanding", p1["outstanding_vnd"], "10000000")
	p2 := c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-05", "on_credit": true, "supplier_id": supID,
		"due_on": "2026-12-30", "confirm": true, "items": item("2", "1000000")}, http.StatusCreated)
	cash := c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-06", "supplier_id": supID, "confirm": true,
		"items": item("1", "500000")}, http.StatusCreated)
	expect(t, "cash purchase outstanding", cash["outstanding_vnd"], "0")
	c.do("POST", base+"/purchases/"+cash["id"].(string)+"/payments", map[string]any{"paid_on": "2026-12-06", "amount_vnd": "1"},
		http.StatusConflict)

	// Trả theo phiếu: không vượt số còn nợ.
	p1 = c.do("POST", base+"/purchases/"+p1ID+"/payments", map[string]any{"paid_on": "2026-12-08", "amount_vnd": "3000000"},
		http.StatusCreated)
	expect(t, "p1 after payment", p1["outstanding_vnd"], "7000000")
	if n := len(p1["payments"].([]any)); n != 1 {
		t.Fatalf("payments = %d", n)
	}
	c.do("POST", base+"/purchases/"+p1ID+"/payments", map[string]any{"paid_on": "2026-12-08", "amount_vnd": "8000000"},
		http.StatusUnprocessableEntity)

	// Sổ phải trả: P1 quá hạn 10/12 (hôm nay 16/12).
	pay := c.do("GET", base+"/ledgers/payables", nil, http.StatusOK)
	expect(t, "payable total", pay["outstanding_vnd"], "9000000")
	expect(t, "payable overdue", pay["overdue_vnd"], "7000000")
	row := find(t, pay["items"].([]any), "party_id", supID)
	if row["open_count"] != float64(2) {
		t.Fatalf("open docs = %v", row["open_count"])
	}
	expect(t, "next due", row["next_due_on"], "2026-12-10")

	// Trả gộp theo nhà cung cấp: phân bổ vào phiếu đến hạn trước; gửi lại cùng id không ghi hai lần.
	body := map[string]any{"id": "7b0c4a43-4c3e-4f7b-9a59-1d1f6f1f0001", "paid_on": "2026-12-15", "amount_vnd": "8000000", "method": "CASH"}
	d := c.do("POST", base+"/ledgers/payables/"+supID+"/payments", body, http.StatusCreated)
	expect(t, "after lump payment", d["party"].(map[string]any)["outstanding_vnd"], "1000000")
	d = c.do("POST", base+"/ledgers/payables/"+supID+"/payments", body, http.StatusCreated)
	expect(t, "idempotent", d["party"].(map[string]any)["outstanding_vnd"], "1000000")
	if n := len(d["payments"].([]any)); n != 3 {
		t.Fatalf("payment rows = %d", n)
	}
	expect(t, "p1 settled", find(t, d["documents"].([]any), "id", p1ID)["outstanding_vnd"], "0")
	expect(t, "p2 left", find(t, d["documents"].([]any), "id", p2["id"].(string))["outstanding_vnd"], "1000000")
	c.do("POST", base+"/ledgers/payables/"+supID+"/payments", map[string]any{"paid_on": "2026-12-15", "amount_vnd": "2000000"},
		http.StatusUnprocessableEntity)
	c.do("POST", base+"/purchases/"+p2["id"].(string)+"/cancel", nil, http.StatusConflict)

	// Đổi tên nhà cung cấp: phiếu cũ hiển thị tên mới.
	c.do("PUT", base+"/suppliers/"+supID, map[string]any{"name": "Đại lý Hai Lúa Cái Bè", "version": sup["version"]}, http.StatusOK)
	expect(t, "renamed on purchase", c.do("GET", base+"/purchases/"+p1ID, nil, http.StatusOK)["supplier_name"], "Đại lý Hai Lúa Cái Bè")

	// Dòng tiền: mua chịu chỉ ra tiền khi trả (500k tiền mặt + 3tr + 8tr); còn nợ nhà cung cấp 1tr.
	cf := c.do("GET", base+"/finance/cashflow?period=custom&from=2026-12-01&to=2026-12-31", nil, http.StatusOK)
	expect(t, "stock purchase cash out", find(t, cf["out"].([]any), "key", "STOCK_PURCHASE")["amount_vnd"], "11500000")
	expect(t, "payable", cf["payable_vnd"], "1000000")
	// Báo cáo theo phát sinh không đổi: tiền mua nhập kho vẫn theo ngày nhập.
	sum := c.do("GET", base+"/finance/summary?period=custom&from=2026-12-01&to=2026-12-31", nil, http.StatusOK)
	expect(t, "stock purchase accrual", sum["stock_purchase_vnd"], "12500000")

	// Sổ phải thu: hai phiếu bán bao vườn của Chú Tư, thu gộp trả phiếu cũ trước.
	buyer := c.do("POST", base+"/buyers", map[string]any{"name": "Chú Tư"}, http.StatusCreated)
	bID := buyer["id"].(string)
	s1 := c.do("POST", base+"/sales", map[string]any{"buyer_id": bID, "sold_on": "2026-12-02", "sale_type": "LUMP_SUM",
		"total_vnd": "50000000", "confirm": true, "payments": []any{map[string]any{"paid_on": "2026-12-02", "amount_vnd": "10000000",
			"is_deposit": true}}}, http.StatusCreated)
	s2 := c.do("POST", base+"/sales", map[string]any{"buyer_id": bID, "sold_on": "2026-12-09", "sale_type": "LUMP_SUM",
		"total_vnd": "30000000", "confirm": true}, http.StatusCreated)
	c.do("POST", base+"/sales", map[string]any{"sold_on": "2026-12-09", "sale_type": "LUMP_SUM", "total_vnd": "5000000", "confirm": true},
		http.StatusCreated)
	rec := c.do("GET", base+"/ledgers/receivables", nil, http.StatusOK)
	expect(t, "receivable total", rec["outstanding_vnd"], "75000000")
	expect(t, "biggest debtor first", rec["items"].([]any)[0].(map[string]any)["party_name"], "Chú Tư")
	expect(t, "no-name group", find(t, rec["items"].([]any), "party_name", "Chưa ghi tên")["outstanding_vnd"], "5000000")
	d = c.do("POST", base+"/ledgers/receivables/"+bID+"/payments", map[string]any{"paid_on": "2026-12-16", "amount_vnd": "45000000"},
		http.StatusCreated)
	expect(t, "buyer left", d["party"].(map[string]any)["outstanding_vnd"], "25000000")
	expect(t, "s1 settled", find(t, d["documents"].([]any), "id", s1["id"].(string))["outstanding_vnd"], "0")
	expect(t, "s2 partly", find(t, d["documents"].([]any), "id", s2["id"].(string))["outstanding_vnd"], "25000000")
	expect(t, "sale remaining", c.do("GET", base+"/sales/"+s2["id"].(string), nil, http.StatusOK)["remaining_vnd"], "25000000")
	d = c.do("POST", base+"/ledgers/receivables/none/payments", map[string]any{"paid_on": "2026-12-16", "amount_vnd": "5000000"},
		http.StatusCreated)
	expect(t, "no-name settled", d["party"].(map[string]any)["outstanding_vnd"], "0")
	c.do("GET", base+"/ledgers/receivables/not-a-uuid", nil, http.StatusNotFound)

	// Công nhân không xem được sổ công nợ nhưng chọn được nhà cung cấp.
	inv := c.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000612", "role": "WORKER"}, http.StatusCreated)
	w, _ := register(t, h, "0912000612")
	w.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	w.do("GET", base+"/ledgers/payables", nil, http.StatusForbidden)
	w.do("POST", base+"/ledgers/receivables/"+bID+"/payments", map[string]any{"paid_on": "2026-12-16", "amount_vnd": "1"},
		http.StatusForbidden)
	if n := len(w.do("GET", base+"/suppliers", nil, http.StatusOK)["items"].([]any)); n != 2 {
		t.Fatalf("suppliers = %d", n)
	}

	// Đồng bộ: danh sách nhà cung cấp được kéo về như danh sách người mua.
	syncapi.SettleWindow = 0
	pull := c.do("GET", base+"/sync/pull?cursor=0&limit=500", nil, http.StatusOK)
	found := false
	for _, ch := range pull["changes"].([]any) {
		if ch.(map[string]any)["type"] == "suppliers" {
			found = true
		}
	}
	if !found {
		t.Fatal("suppliers not in pull")
	}
}
