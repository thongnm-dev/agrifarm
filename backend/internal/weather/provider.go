// Package weather lấy dự báo thời tiết theo GPS của vườn qua adapter nhà cung cấp (ADR-013), lưu bộ nhớ đệm
// và tính gợi ý "cân nhắc dời lịch phun" theo quy tắc của trang trại (WF-15).
package weather

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"time"
)

// Forecast là dự báo đã chuẩn hóa, không phụ thuộc nhà cung cấp. Mã thời tiết theo chuẩn WMO.
type Forecast struct {
	Provider  string     `json:"provider"`
	Latitude  float64    `json:"latitude"`
	Longitude float64    `json:"longitude"`
	Timezone  string     `json:"timezone"`
	IssuedAt  *time.Time `json:"issued_at"`
	Current   *Current   `json:"current"`
	Hourly    []Hour     `json:"hourly"`
	Daily     []Day      `json:"daily"`
}

// Current là giá trị "hiện tại" do mô hình ước tính cho đúng tọa độ vườn, không phải số đo của trạm.
type Current struct {
	Time        time.Time `json:"time"`
	Kind        string    `json:"kind"` // MODEL: ước tính từ mô hình; OBSERVED: số đo trạm (khi nhà cung cấp có)
	TempC       float64   `json:"temp_c"`
	HumidityPct *float64  `json:"humidity_pct"`
	PrecipMM    *float64  `json:"precip_mm"`
	WindKmh     *float64  `json:"wind_kmh"`
	UVIndex     *float64  `json:"uv_index"`
	Code        int       `json:"code"`
}

type Hour struct {
	Time          time.Time `json:"time"`
	TempC         float64   `json:"temp_c"`
	HumidityPct   *float64  `json:"humidity_pct"`
	PrecipProbPct *float64  `json:"precip_prob_pct"`
	PrecipMM      *float64  `json:"precip_mm"`
	WindKmh       *float64  `json:"wind_kmh"`
	Code          int       `json:"code"`
}

type Day struct {
	Date          string   `json:"date"` // YYYY-MM-DD theo giờ địa phương của trang trại
	TempMaxC      float64  `json:"temp_max_c"`
	TempMinC      float64  `json:"temp_min_c"`
	PrecipProbPct *float64 `json:"precip_prob_pct"`
	PrecipMM      *float64 `json:"precip_mm"`
	WindMaxKmh    *float64 `json:"wind_max_kmh"`
	UVIndexMax    *float64 `json:"uv_index_max"`
	Code          int      `json:"code"`
}

// Provider là adapter của một nhà cung cấp thời tiết. Đổi nhà cung cấp chỉ cần thêm adapter mới.
type Provider interface {
	Name() string
	Fetch(ctx context.Context, lat, lon float64, timezone string) (*Forecast, error)
}

// ErrProviderUnavailable: nhà cung cấp lỗi hoặc không gọi được.
var ErrProviderUnavailable = errors.New("weather provider unavailable")

// OpenMeteo gọi API dự báo của Open-Meteo. Gói miễn phí chỉ cho dùng phi thương mại;
// dùng thương mại thì đặt APIKey và BaseURL của gói trả phí (customer-api.open-meteo.com).
type OpenMeteo struct {
	BaseURL string
	APIKey  string
	Client  *http.Client
}

func NewOpenMeteo(baseURL, apiKey string) *OpenMeteo {
	if baseURL == "" {
		baseURL = "https://api.open-meteo.com"
	}
	return &OpenMeteo{BaseURL: baseURL, APIKey: apiKey, Client: &http.Client{Timeout: 10 * time.Second}}
}

func (p *OpenMeteo) Name() string { return "open-meteo" }

type omResponse struct {
	Latitude     float64 `json:"latitude"`
	Longitude    float64 `json:"longitude"`
	UTCOffsetSec int     `json:"utc_offset_seconds"`
	Timezone     string  `json:"timezone"`
	Current      *struct {
		Time        string   `json:"time"`
		Temp        float64  `json:"temperature_2m"`
		Humidity    *float64 `json:"relative_humidity_2m"`
		Precip      *float64 `json:"precipitation"`
		WeatherCode int      `json:"weather_code"`
		Wind        *float64 `json:"wind_speed_10m"`
		UV          *float64 `json:"uv_index"`
	} `json:"current"`
	Hourly struct {
		Time        []string   `json:"time"`
		Temp        []float64  `json:"temperature_2m"`
		Humidity    []*float64 `json:"relative_humidity_2m"`
		PrecipProb  []*float64 `json:"precipitation_probability"`
		Precip      []*float64 `json:"precipitation"`
		WeatherCode []int      `json:"weather_code"`
		Wind        []*float64 `json:"wind_speed_10m"`
	} `json:"hourly"`
	Daily struct {
		Time        []string   `json:"time"`
		WeatherCode []int      `json:"weather_code"`
		TempMax     []float64  `json:"temperature_2m_max"`
		TempMin     []float64  `json:"temperature_2m_min"`
		PrecipSum   []*float64 `json:"precipitation_sum"`
		PrecipProb  []*float64 `json:"precipitation_probability_max"`
		WindMax     []*float64 `json:"wind_speed_10m_max"`
		UVMax       []*float64 `json:"uv_index_max"`
	} `json:"daily"`
}

func (p *OpenMeteo) Fetch(ctx context.Context, lat, lon float64, timezone string) (*Forecast, error) {
	q := url.Values{}
	q.Set("latitude", strconv.FormatFloat(lat, 'f', 4, 64))
	q.Set("longitude", strconv.FormatFloat(lon, 'f', 4, 64))
	q.Set("current", "temperature_2m,relative_humidity_2m,precipitation,weather_code,wind_speed_10m,uv_index")
	q.Set("hourly", "temperature_2m,relative_humidity_2m,precipitation_probability,precipitation,weather_code,wind_speed_10m")
	q.Set("daily", "weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,uv_index_max")
	q.Set("forecast_days", "7")
	q.Set("timezone", timezone)
	q.Set("wind_speed_unit", "kmh")
	if p.APIKey != "" {
		q.Set("apikey", p.APIKey)
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, p.BaseURL+"/v1/forecast?"+q.Encode(), nil)
	if err != nil {
		return nil, err
	}
	res, err := p.Client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrProviderUnavailable, err)
	}
	defer res.Body.Close()
	body, err := io.ReadAll(io.LimitReader(res.Body, 4<<20))
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrProviderUnavailable, err)
	}
	if res.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("%w: status %d", ErrProviderUnavailable, res.StatusCode)
	}
	var r omResponse
	if err := json.Unmarshal(body, &r); err != nil {
		return nil, fmt.Errorf("%w: decode: %v", ErrProviderUnavailable, err)
	}
	return r.normalize(p.Name())
}

func (r *omResponse) normalize(provider string) (*Forecast, error) {
	loc := time.FixedZone(r.Timezone, r.UTCOffsetSec)
	parse := func(s string) (time.Time, error) { return time.ParseInLocation("2006-01-02T15:04", s, loc) }
	f := &Forecast{Provider: provider, Latitude: r.Latitude, Longitude: r.Longitude, Timezone: r.Timezone}
	if c := r.Current; c != nil {
		t, err := parse(c.Time)
		if err != nil {
			return nil, fmt.Errorf("%w: current time %q", ErrProviderUnavailable, c.Time)
		}
		f.Current = &Current{Time: t, Kind: "MODEL", TempC: c.Temp, HumidityPct: c.Humidity, PrecipMM: c.Precip,
			WindKmh: c.Wind, UVIndex: c.UV, Code: c.WeatherCode}
	}
	h := r.Hourly
	for i, s := range h.Time {
		t, err := parse(s)
		if err != nil || i >= len(h.Temp) {
			return nil, fmt.Errorf("%w: hourly[%d]", ErrProviderUnavailable, i)
		}
		f.Hourly = append(f.Hourly, Hour{Time: t, TempC: h.Temp[i], HumidityPct: at(h.Humidity, i),
			PrecipProbPct: at(h.PrecipProb, i), PrecipMM: at(h.Precip, i), WindKmh: at(h.Wind, i), Code: atInt(h.WeatherCode, i)})
	}
	d := r.Daily
	for i, s := range d.Time {
		if i >= len(d.TempMax) || i >= len(d.TempMin) {
			return nil, fmt.Errorf("%w: daily[%d]", ErrProviderUnavailable, i)
		}
		f.Daily = append(f.Daily, Day{Date: s, TempMaxC: d.TempMax[i], TempMinC: d.TempMin[i],
			PrecipProbPct: at(d.PrecipProb, i), PrecipMM: at(d.PrecipSum, i), WindMaxKmh: at(d.WindMax, i),
			UVIndexMax: at(d.UVMax, i), Code: atInt(d.WeatherCode, i)})
	}
	return f, nil
}

func at(xs []*float64, i int) *float64 {
	if i < len(xs) {
		return xs[i]
	}
	return nil
}

func atInt(xs []int, i int) int {
	if i < len(xs) {
		return xs[i]
	}
	return 0
}
