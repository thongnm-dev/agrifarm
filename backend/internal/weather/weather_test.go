package weather

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

const sample = `{"latitude":12.68,"longitude":108.04,"utc_offset_seconds":25200,"timezone":"Asia/Ho_Chi_Minh",
"current":{"time":"2026-12-16T09:00","temperature_2m":28.3,"relative_humidity_2m":64,"precipitation":0,"weather_code":2,"wind_speed_10m":8,"uv_index":5},
"hourly":{"time":["2026-12-16T08:00","2026-12-16T09:00","2026-12-16T10:00","2026-12-16T14:00","2026-12-16T16:00"],
 "temperature_2m":[27,28,29,31,30],"relative_humidity_2m":[80,78,70,60,65],
 "precipitation_probability":[90,10,20,65,80],"precipitation":[1,0,0,2,3],"weather_code":[61,2,2,80,80],
 "wind_speed_10m":[5,8,25,10,12]},
"daily":{"time":["2026-12-16","2026-12-17"],"weather_code":[80,3],"temperature_2m_max":[31,30],"temperature_2m_min":[22,21],
 "precipitation_sum":[5,0],"precipitation_probability_max":[80,10],"wind_speed_10m_max":[25,15],"uv_index_max":[7,6]}}`

func TestOpenMeteoNormalizeAndAdvisories(t *testing.T) {
	var gotQuery string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotQuery = r.URL.RawQuery
		_, _ = w.Write([]byte(sample))
	}))
	defer srv.Close()
	p := NewOpenMeteo(srv.URL, "")
	f, err := p.Fetch(context.Background(), 12.68, 108.04, "Asia/Ho_Chi_Minh")
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(gotQuery, "timezone=Asia%2FHo_Chi_Minh") || strings.Contains(gotQuery, "apikey") {
		t.Fatalf("unexpected query %s", gotQuery)
	}
	if f.Current == nil || f.Current.Kind != "MODEL" || f.Current.Time.UTC().Hour() != 2 {
		t.Fatalf("current not normalized: %+v", f.Current)
	}
	if len(f.Hourly) != 5 || len(f.Daily) != 2 || *f.Daily[0].PrecipProbPct != 80 {
		t.Fatalf("unexpected forecast %+v", f)
	}

	now := f.Hourly[1].Time.Add(20 * time.Minute) // 09:20
	// Giờ 08:00 (90%) đã qua nên không tính; mưa 65% lúc 14h nằm trong 6 giờ; gió 25 km/h lúc 10h.
	adv := Advisories(f, DefaultRule, now)
	if len(adv) != 2 || adv[0].Kind != "RAIN" || adv[0].Value != 65 || adv[1].Kind != "WIND" {
		t.Fatalf("unexpected advisories %+v", adv)
	}
	if adv[0].Message != "Khả năng mưa 65% lúc 14h. Cân nhắc dời lịch phun thuốc." {
		t.Fatalf("message %q", adv[0].Message)
	}
	// Khung 3 giờ: mưa 14h nằm ngoài; tắt quy tắc thì không có gợi ý.
	r := DefaultRule
	r.HorizonHours = 3
	if adv := Advisories(f, r, now); len(adv) != 1 || adv[0].Kind != "WIND" {
		t.Fatalf("3h horizon: %+v", adv)
	}
	r.Enabled = false
	if len(Advisories(f, r, now)) != 0 {
		t.Fatal("disabled rule must not advise")
	}
	// Giờ đang diễn ra được tính và hiển thị "bây giờ".
	r = DefaultRule
	r.RainProbPct = 90
	if adv := Advisories(f, r, f.Hourly[0].Time.Add(30*time.Minute)); len(adv) == 0 || !strings.Contains(adv[0].Message, "bây giờ") {
		t.Fatalf("current hour: %+v", adv)
	}

	// Nhà cung cấp lỗi.
	bad := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(500) }))
	defer bad.Close()
	if _, err := NewOpenMeteo(bad.URL, "").Fetch(context.Background(), 1, 1, "UTC"); err == nil {
		t.Fatal("expected error")
	}
}
