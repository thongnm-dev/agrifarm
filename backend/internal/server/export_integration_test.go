package server

import (
	"bytes"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/xuri/excelize/v2"
)

func (c *client) raw(path string, wantStatus int) (*httptest.ResponseRecorder, []byte) {
	c.t.Helper()
	req := httptest.NewRequest("GET", path, nil)
	req.Header.Set("Authorization", "Bearer "+c.token)
	w := httptest.NewRecorder()
	c.h.ServeHTTP(w, req)
	if w.Code != wantStatus {
		c.t.Fatalf("GET %s: status %d, want %d; body %s", path, w.Code, wantStatus, w.Body.String())
	}
	return w, w.Body.Bytes()
}

func TestExportDiaryAndReport(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000501")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại Đắk Lắk"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	cat := c.do("GET", base+"/catalog", nil, http.StatusOK)
	g := find(t, cat["units"].([]any), "code", "g")["id"].(string)
	pest := find(t, cat["product_categories"].([]any), "code", "PESTICIDE")["id"].(string)
	spray := find(t, cat["activity_types"].([]any), "code", "SPRAY")["id"].(string)
	grade1 := find(t, cat["harvest_grades"].([]any), "name", "Loại 1")["id"].(string)

	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn Sầu Riêng A", "area_ha": "2", "planting_area_code": "VN-DL-0001"},
		http.StatusCreated)["id"].(string)
	b := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn B", "area_ha": "2"}, http.StatusCreated)["id"].(string)
	cy := c.do("POST", base+"/orchards/"+a+"/crop-cycles", map[string]any{"name": "Vụ 2026", "start_date": "2026-06-01"},
		http.StatusCreated)["id"].(string)
	c.do("POST", base+"/orchards/"+b+"/crop-cycles", map[string]any{"name": "Vụ B", "start_date": "2026-06-01"}, http.StatusCreated)
	actara := c.do("POST", base+"/products", map[string]any{"name": "Actara 25WG", "category_id": pest,
		"pesticide": map[string]any{"formulation": "WG", "active_ingredient": "Thiamethoxam", "phi_days": 7}}, http.StatusCreated)
	c.do("POST", base+"/purchases", map[string]any{"purchased_on": "2026-12-01", "confirm": true, "items": []any{
		map[string]any{"product_id": actara["id"], "quantity": "100", "unit_id": g, "unit_price": "2000"}}}, http.StatusCreated)
	// Một lần phun cho 2 vườn chia đều: nhật ký Vườn A ghi 10 g (một nửa của 20 g).
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": spray, "performed_on": "2026-12-08", "confirm": true,
		"performed_by": "Anh Ba", "targets": []any{map[string]any{"orchard_id": a}, map[string]any{"orchard_id": b}},
		"products": []any{map[string]any{"product_id": actara["id"], "quantity": "20", "unit_id": g, "dosage_note": "10 g/bình 16 lít"}}},
		http.StatusCreated)
	c.do("POST", base+"/activities", map[string]any{"activity_type_id": spray, "performed_on": "2026-12-09",
		"targets": []any{map[string]any{"orchard_id": a}}}, http.StatusCreated) // nháp: không vào nhật ký
	hv := c.do("POST", base+"/harvests", map[string]any{"orchard_id": a, "harvested_on": "2026-12-15",
		"items": []any{map[string]any{"grade_id": grade1, "weight_kg": "800"}}}, http.StatusCreated)
	c.do("POST", base+"/harvests/"+hv["id"].(string)+"/confirm", nil, http.StatusOK)

	c.raw(base+"/exports/diary", http.StatusUnprocessableEntity)
	c.raw(base+"/exports/diary?orchard_id="+a+"&from=2026-12-31&to=2026-01-01", http.StatusUnprocessableEntity)
	c.raw(base+"/exports/diary?orchard_id="+a+"&crop_cycle_id="+cy+"&format=doc", http.StatusUnprocessableEntity)

	w, pdf := c.raw(base+"/exports/diary?orchard_id="+a+"&crop_cycle_id="+cy, http.StatusOK)
	if ct := w.Header().Get("Content-Type"); ct != "application/pdf" || !bytes.HasPrefix(pdf, []byte("%PDF")) {
		t.Fatalf("pdf content-type %q", ct)
	}
	if cd := w.Header().Get("Content-Disposition"); !strings.Contains(cd, "nhat-ky-vuon-sau-rieng-a") {
		t.Fatalf("filename %q", cd)
	}

	_, xb := c.raw(base+"/exports/diary?orchard_id="+a+"&crop_cycle_id="+cy+"&format=xlsx", http.StatusOK)
	x, err := excelize.OpenReader(bytes.NewReader(xb))
	if err != nil {
		t.Fatal(err)
	}
	sheets := x.GetSheetList()
	if len(sheets) != 2 {
		t.Fatalf("sheets %v", sheets)
	}
	rows, _ := x.GetRows(sheets[0])
	all := ""
	for _, r := range rows {
		all += strings.Join(r, "|") + "\n"
	}
	for _, want := range []string{"VN-DL-0001", "Actara 25WG", "Thiamethoxam", "10 g", "Anh Ba", "08/12/2026", "|7|"} {
		if !strings.Contains(all, want) {
			t.Fatalf("diary missing %q:\n%s", want, all)
		}
	}
	if strings.Contains(all, "Khu vực") || strings.Contains(all, "Cả vườn") {
		t.Fatalf("orchard without blocks must not show a block column:\n%s", all)
	}
	if strings.Contains(all, "09/12/2026") {
		t.Fatalf("draft activity must not be exported:\n%s", all)
	}
	hrows, _ := x.GetRows(sheets[1])
	if len(hrows) < 3 || !strings.Contains(strings.Join(hrows[1], "|"), "Loại 1: 800 kg") {
		t.Fatalf("harvest rows %v", hrows)
	}

	_, rp := c.raw(base+"/exports/finance-report?period=custom&from=2026-12-01&to=2026-12-31", http.StatusOK)
	if !bytes.HasPrefix(rp, []byte("%PDF")) {
		t.Fatal("finance report pdf")
	}
	_, rx := c.raw(base+"/exports/finance-report?period=custom&from=2026-12-01&to=2026-12-31&format=xlsx&orchard_id="+a, http.StatusOK)
	rf, err := excelize.OpenReader(bytes.NewReader(rx))
	if err != nil {
		t.Fatal(err)
	}
	srows, _ := rf.GetRows(rf.GetSheetList()[0])
	joined := ""
	for _, r := range srows {
		joined += strings.Join(r, "|") + "\n"
	}
	if !strings.Contains(joined, "Vườn Sầu Riêng A") || !strings.Contains(joined, "Dòng tiền: thực chi") {
		t.Fatalf("finance sheet:\n%s", joined)
	}

	// Công nhân không xuất được báo cáo tài chính nhưng xuất được nhật ký.
	c.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000502", "role": "WORKER"}, http.StatusCreated)
	wk, _ := register(t, h, "0912000502")
	inv := wk.do("GET", "/api/v1/invitations", nil, http.StatusOK)["items"].([]any)[0].(map[string]any)
	wk.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	wk.raw(base+"/exports/finance-report", http.StatusForbidden)
	wk.raw(base+"/exports/diary?orchard_id="+a+"&from=2026-12-01&to=2026-12-31", http.StatusOK)
}
