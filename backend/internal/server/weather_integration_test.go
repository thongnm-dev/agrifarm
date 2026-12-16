package server

import (
	"context"
	"net/http"
	"sync"
	"testing"
	"time"

	"github.com/thongnm-dev/agrifarm/backend/internal/weather"
)

type fakeWeather struct {
	mu    sync.Mutex
	calls int
	fail  bool
	base  time.Time
}

func (f *fakeWeather) Name() string { return "fake" }

func (f *fakeWeather) Fetch(_ context.Context, lat, lon float64, tz string) (*weather.Forecast, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.calls++
	if f.fail {
		return nil, weather.ErrProviderUnavailable
	}
	loc, _ := time.LoadLocation(tz)
	start := f.base.In(loc).Truncate(time.Hour)
	fc := &weather.Forecast{Provider: "fake", Latitude: lat, Longitude: lon, Timezone: tz,
		Current: &weather.Current{Time: f.base, Kind: "MODEL", TempC: 30, Code: 2}}
	for i := 0; i < 72; i++ {
		p := 10.0
		if i == 3 {
			p = 70
		}
		w := 8.0
		fc.Hourly = append(fc.Hourly, weather.Hour{Time: start.Add(time.Duration(i) * time.Hour), TempC: 28,
			PrecipProbPct: &p, WindKmh: &w, Code: 2})
	}
	for d := 0; d < 7; d++ {
		fc.Daily = append(fc.Daily, weather.Day{Date: start.AddDate(0, 0, d).Format(time.DateOnly), TempMaxC: 32, TempMinC: 22})
	}
	return fc, nil
}

func (f *fakeWeather) count() int {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.calls
}

func TestWeather(t *testing.T) {
	now := time.Date(2026, 12, 16, 2, 10, 0, 0, time.UTC) // 09:10 giờ Việt Nam
	var clockMu sync.Mutex
	clock := func() time.Time { clockMu.Lock(); defer clockMu.Unlock(); return now }
	advance := func(d time.Duration) { clockMu.Lock(); now = now.Add(d); clockMu.Unlock() }
	fw := &fakeWeather{base: now}
	h, _ := setupOpts(t, nil, Options{Weather: fw, Now: clock})

	owner, _ := register(t, h, "0912000701")
	worker, _ := register(t, h, "0912000702")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại thời tiết"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	a := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "latitude": "12.681234", "longitude": "108.041111"},
		http.StatusCreated)["id"].(string)
	// Vườn B cách vườn A vài chục mét: dùng chung bản dự báo trong bộ nhớ đệm.
	owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn B", "latitude": "12.682", "longitude": "108.0405"}, http.StatusCreated)
	c := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn C"}, http.StatusCreated)["id"].(string)

	inv := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000702", "role": "WORKER"}, http.StatusCreated)
	worker.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)

	ov := owner.do("GET", base+"/weather/overview", nil, http.StatusOK)
	items := ov["items"].([]any)
	if len(items) != 3 || fw.count() != 1 {
		t.Fatalf("overview items=%d calls=%d: %v", len(items), fw.count(), ov)
	}
	ia := items[0].(map[string]any)
	if ia["orchard_name"] != "Vườn A" || ia["rain_prob_max_pct"].(float64) != 70 || len(ia["advisories"].([]any)) != 1 {
		t.Fatalf("unexpected item A: %v", ia)
	}
	if ia["today"].(map[string]any)["date"] != "2026-12-16" {
		t.Fatalf("today should be local date: %v", ia["today"])
	}
	if ic := items[2].(map[string]any); ic["has_location"] != false || ic["current"] != nil {
		t.Fatalf("orchard without GPS: %v", ic)
	}

	w := worker.do("GET", base+"/weather/orchards/"+a, nil, http.StatusOK)
	adv := w["advisories"].([]any)
	if len(adv) != 1 || adv[0].(map[string]any)["message"] != "Khả năng mưa 70% lúc 12h. Cân nhắc dời lịch phun thuốc." {
		t.Fatalf("advisories %v", adv)
	}
	if n := len(w["hourly"].([]any)); n != 48 || w["stale"] != false || w["provider"] != "fake" {
		t.Fatalf("orchard weather: hourly=%d %v", n, w["stale"])
	}
	owner.do("GET", base+"/weather/orchards/"+c, nil, http.StatusUnprocessableEntity)
	if fw.count() != 1 {
		t.Fatalf("cache not used: %d calls", fw.count())
	}

	// Đổi quy tắc: chỉ quản lý trở lên; ngưỡng 80% thì hết gợi ý.
	worker.do("PUT", base+"/weather/advisory-rule", map[string]any{"enabled": true, "rain_prob_pct": 80, "horizon_hours": 6,
		"wind_kmh": 20}, http.StatusForbidden)
	owner.do("PUT", base+"/weather/advisory-rule", map[string]any{"enabled": true, "rain_prob_pct": 5, "horizon_hours": 6,
		"wind_kmh": 20}, http.StatusUnprocessableEntity)
	r := owner.do("PUT", base+"/weather/advisory-rule", map[string]any{"enabled": true, "rain_prob_pct": 80, "horizon_hours": 6,
		"wind_kmh": 20}, http.StatusOK)
	if r["is_default"] != false {
		t.Fatalf("rule %v", r)
	}
	if adv := owner.do("GET", base+"/weather/orchards/"+a, nil, http.StatusOK)["advisories"].([]any); len(adv) != 0 {
		t.Fatalf("expected no advisory at 80%%: %v", adv)
	}

	// Hết hạn bộ nhớ đệm mà nhà cung cấp lỗi: trả bản cũ, đánh dấu stale.
	advance(45 * time.Minute)
	fw.mu.Lock()
	fw.fail = true
	fw.mu.Unlock()
	w = owner.do("GET", base+"/weather/orchards/"+a, nil, http.StatusOK)
	if w["stale"] != true || fw.count() != 2 {
		t.Fatalf("expected stale fallback: %v calls=%d", w["stale"], fw.count())
	}
	// Quá 24 giờ thì không dùng bản cũ nữa.
	advance(25 * time.Hour)
	owner.do("GET", base+"/weather/orchards/"+a, nil, http.StatusServiceUnavailable)
	if ov := owner.do("GET", base+"/weather/overview", nil, http.StatusOK); ov["items"].([]any)[0].(map[string]any)["unavailable"] != true {
		t.Fatalf("overview should mark unavailable: %v", ov)
	}
}
