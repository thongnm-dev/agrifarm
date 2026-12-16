package server

import (
	"net/http"
	"testing"
	"time"
)

func TestTrends(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000921")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "2"}, http.StatusCreated)
	aID := a["id"].(string)

	vn := time.FixedZone("ICT", 7*3600)
	thisMonth := time.Now().In(vn)
	thisMonth = time.Date(thisMonth.Year(), thisMonth.Month(), 1, 0, 0, 0, 0, vn)
	day := func(monthsAgo int) string { return thisMonth.AddDate(0, -monthsAgo, 0).Format(time.DateOnly) }
	expense := func(on, amount string) {
		c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "FUEL", "orchard_id": aID,
			"occurred_on": on, "amount_vnd": amount, "confirm": true}, http.StatusCreated)
	}
	expense(day(12), "2000000")
	expense(day(0), "5000000") // +150% so với cùng tháng năm trước

	r := c.do("GET", base+"/analytics/trends", nil, http.StatusOK)
	pts := r["points"].([]any)
	if len(pts) != 24 {
		t.Fatalf("points = %d", len(pts))
	}
	last := pts[23].(map[string]any)
	expect(t, "last month", last["month"], thisMonth.Format("2006-01"))
	expect(t, "last expense", last["expense_vnd"], "5000000")
	an := r["anomalies"].([]any)
	if len(an) != 1 {
		t.Fatalf("anomalies = %v", an)
	}
	expect(t, "anomaly key", an[0].(map[string]any)["key"], "FUEL")
	expect(t, "anomaly pct", an[0].(map[string]any)["change_pct"], "150")
	yoy := r["yoy"].(map[string]any)
	expect(t, "yoy expense pct", yoy["expense_pct"], "150")

	r = c.do("GET", base+"/analytics/trends?months=12&orchard_id="+aID, nil, http.StatusOK)
	if n := len(r["points"].([]any)); n != 12 {
		t.Fatalf("months=12 → %d points", n)
	}
	c.do("GET", base+"/analytics/trends?months=6", nil, http.StatusUnprocessableEntity)

	inv := c.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000922", "role": "WORKER"}, http.StatusCreated)
	w, _ := register(t, h, "0912000922")
	w.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	w.do("GET", base+"/analytics/trends", nil, http.StatusForbidden)
}
