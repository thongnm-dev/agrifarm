package weather

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"math"
	"net/http"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrUnavailable = httpx.NewError(http.StatusServiceUnavailable, "WEATHER_UNAVAILABLE",
		"Chưa lấy được dự báo thời tiết, vui lòng thử lại sau")
	ErrNoLocation = httpx.NewError(http.StatusUnprocessableEntity, "ORCHARD_NO_LOCATION",
		"Vườn chưa có tọa độ GPS. Thêm vị trí vườn để xem dự báo")
)

// Options chỉnh hành vi bộ nhớ đệm. TTL mặc định 30 phút; quá MaxStale thì không dùng bản cũ nữa.
type Options struct {
	TTL      time.Duration
	MaxStale time.Duration
	Now      func() time.Time
	Log      *slog.Logger
}

type Service struct {
	db       *pgxpool.Pool
	provider Provider // nil = tắt tích hợp thời tiết
	ttl      time.Duration
	maxStale time.Duration
	now      func() time.Time
	log      *slog.Logger

	mu    sync.Mutex
	locks map[string]*sync.Mutex // chống gọi trùng nhà cung cấp cho cùng một vị trí
}

func NewService(db *pgxpool.Pool, p Provider, o Options) *Service {
	if o.TTL <= 0 {
		o.TTL = 30 * time.Minute
	}
	if o.MaxStale <= 0 {
		o.MaxStale = 24 * time.Hour
	}
	if o.Now == nil {
		o.Now = time.Now
	}
	if o.Log == nil {
		o.Log = slog.Default()
	}
	return &Service{db: db, provider: p, ttl: o.TTL, maxStale: o.MaxStale, now: o.Now, log: o.Log,
		locks: map[string]*sync.Mutex{}}
}

// cached là dự báo kèm thời điểm lấy. Stale = nhà cung cấp đang lỗi nên trả bản cũ hơn TTL.
type cached struct {
	Forecast  *Forecast
	FetchedAt time.Time
	Stale     bool
}

// roundKey làm tròn 0,01 độ (khoảng 1 km): đủ chính xác cho dự báo, các vườn sát nhau dùng chung.
func roundKey(v float64) float64 { return math.Round(v*100) / 100 }

func (s *Service) lockFor(key string) *sync.Mutex {
	s.mu.Lock()
	defer s.mu.Unlock()
	l, ok := s.locks[key]
	if !ok {
		l = &sync.Mutex{}
		s.locks[key] = l
	}
	return l
}

func (s *Service) forecast(ctx context.Context, lat, lon float64, tz string) (*cached, error) {
	name := "none"
	if s.provider != nil {
		name = s.provider.Name()
	}
	latK, lonK := roundKey(lat), roundKey(lon)
	key := fmt.Sprintf("%s|%.2f|%.2f|%s", name, latK, lonK, tz)
	l := s.lockFor(key)
	l.Lock()
	defer l.Unlock()

	var payload []byte
	var fetchedAt time.Time
	err := s.db.QueryRow(ctx, `SELECT payload, fetched_at FROM weather_forecasts
WHERE provider=$1 AND lat_key=$2 AND lon_key=$3 AND timezone=$4`, name, latK, lonK, tz).Scan(&payload, &fetchedAt)
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return nil, err
	}
	var old *Forecast
	if err == nil {
		old = &Forecast{}
		if json.Unmarshal(payload, old) != nil {
			old = nil
		}
	}
	now := s.now()
	if old != nil && now.Sub(fetchedAt) < s.ttl {
		return &cached{Forecast: old, FetchedAt: fetchedAt}, nil
	}
	if s.provider != nil {
		f, ferr := s.provider.Fetch(ctx, latK, lonK, tz)
		if ferr == nil {
			b, _ := json.Marshal(f)
			if _, err := s.db.Exec(ctx, `INSERT INTO weather_forecasts (provider, lat_key, lon_key, timezone, fetched_at, issued_at, payload)
VALUES ($1,$2,$3,$4,$5,$6,$7)
ON CONFLICT (provider, lat_key, lon_key, timezone) DO UPDATE
SET fetched_at=EXCLUDED.fetched_at, issued_at=EXCLUDED.issued_at, payload=EXCLUDED.payload`,
				name, latK, lonK, tz, now, f.IssuedAt, b); err != nil {
				return nil, err
			}
			return &cached{Forecast: f, FetchedAt: now}, nil
		}
		s.log.Warn("weather fetch failed", "provider", name, "error", ferr)
	}
	if old != nil && now.Sub(fetchedAt) < s.maxStale {
		return &cached{Forecast: old, FetchedAt: fetchedAt, Stale: true}, nil
	}
	return nil, ErrUnavailable
}

// Rule là quy tắc gợi ý dời lịch phun của trang trại.
type Rule struct {
	Enabled      bool    `json:"enabled"`
	RainProbPct  int     `json:"rain_prob_pct"`
	HorizonHours int     `json:"horizon_hours"`
	WindKmh      float64 `json:"wind_kmh"`
	IsDefault    bool    `json:"is_default"`
}

var DefaultRule = Rule{Enabled: true, RainProbPct: 60, HorizonHours: 6, WindKmh: 20, IsDefault: true}

func (s *Service) GetRule(ctx context.Context, farmID uuid.UUID) (Rule, error) {
	r := Rule{}
	err := s.db.QueryRow(ctx, `SELECT enabled, rain_prob_pct, horizon_hours, wind_kmh::float8
FROM spray_advisory_rules WHERE farm_id=$1`, farmID).Scan(&r.Enabled, &r.RainProbPct, &r.HorizonHours, &r.WindKmh)
	if errors.Is(err, pgx.ErrNoRows) {
		return DefaultRule, nil
	}
	return r, err
}

func (s *Service) SaveRule(ctx context.Context, farmID, userID uuid.UUID, in Rule) (Rule, error) {
	errs := map[string]string{}
	if in.RainProbPct < 10 || in.RainProbPct > 100 {
		errs["rain_prob_pct"] = "range_10_100"
	}
	if in.HorizonHours < 1 || in.HorizonHours > 24 {
		errs["horizon_hours"] = "range_1_24"
	}
	if in.WindKmh < 5 || in.WindKmh > 80 {
		errs["wind_kmh"] = "range_5_80"
	}
	if len(errs) > 0 {
		return Rule{}, httpx.Validation("Ngưỡng gợi ý không hợp lệ", errs)
	}
	in.WindKmh = math.Round(in.WindKmh*10) / 10
	_, err := s.db.Exec(ctx, `INSERT INTO spray_advisory_rules (farm_id, enabled, rain_prob_pct, horizon_hours, wind_kmh, updated_by, updated_at)
VALUES ($1,$2,$3,$4,$5,$6,now())
ON CONFLICT (farm_id) DO UPDATE SET enabled=EXCLUDED.enabled, rain_prob_pct=EXCLUDED.rain_prob_pct,
  horizon_hours=EXCLUDED.horizon_hours, wind_kmh=EXCLUDED.wind_kmh, updated_by=EXCLUDED.updated_by, updated_at=now()`,
		farmID, in.Enabled, in.RainProbPct, in.HorizonHours, in.WindKmh, userID)
	if err != nil {
		return Rule{}, err
	}
	in.IsDefault = false
	return in, nil
}

// Advisory là một gợi ý theo thời tiết. Chỉ là gợi ý, không phải khuyến cáo nông học.
type Advisory struct {
	Kind      string    `json:"kind"` // RAIN | WIND
	At        time.Time `json:"at"`   // giờ đầu tiên vượt ngưỡng
	Value     float64   `json:"value"`
	Threshold float64   `json:"threshold"`
	Message   string    `json:"message"`
}

// Advisories xét các giờ dự báo trong [now, now+horizon) và báo lần đầu vượt ngưỡng mưa hoặc gió.
func Advisories(f *Forecast, r Rule, now time.Time) []Advisory {
	if f == nil || !r.Enabled {
		return []Advisory{}
	}
	out := []Advisory{}
	end := now.Add(time.Duration(r.HorizonHours) * time.Hour)
	var rain, wind *Hour
	for i := range f.Hourly {
		h := &f.Hourly[i]
		// Giờ đang diễn ra vẫn tính: mốc giờ h bao phủ [h, h+1).
		if !h.Time.Add(time.Hour).After(now) || !h.Time.Before(end) {
			continue
		}
		if rain == nil && h.PrecipProbPct != nil && *h.PrecipProbPct >= float64(r.RainProbPct) {
			rain = h
		}
		if wind == nil && h.WindKmh != nil && *h.WindKmh >= r.WindKmh {
			wind = h
		}
	}
	if rain != nil {
		out = append(out, Advisory{Kind: "RAIN", At: rain.Time, Value: *rain.PrecipProbPct, Threshold: float64(r.RainProbPct),
			Message: fmt.Sprintf("Khả năng mưa %.0f%% %s. Cân nhắc dời lịch phun thuốc.", *rain.PrecipProbPct, hourLabel(rain.Time, now))})
	}
	if wind != nil {
		out = append(out, Advisory{Kind: "WIND", At: wind.Time, Value: *wind.WindKmh, Threshold: r.WindKmh,
			Message: fmt.Sprintf("Gió %.0f km/h %s. Cân nhắc dời lịch phun thuốc.", *wind.WindKmh, hourLabel(wind.Time, now))})
	}
	return out
}

func hourLabel(t, now time.Time) string {
	n := now.In(t.Location())
	if !t.After(n) {
		return "ngay bây giờ"
	}
	if t.YearDay() != n.YearDay() || t.Year() != n.Year() {
		return fmt.Sprintf("lúc %dh ngày mai", t.Hour())
	}
	return fmt.Sprintf("lúc %dh", t.Hour())
}

type orchardLoc struct {
	ID       uuid.UUID
	Name     string
	Address  *string
	Lat, Lon *float64
	Timezone string
}

func (s *Service) orchards(ctx context.Context, farmID uuid.UUID, only *uuid.UUID) ([]orchardLoc, error) {
	rows, err := s.db.Query(ctx, `SELECT o.id, o.name, o.address, o.latitude::float8, o.longitude::float8, f.timezone
FROM orchards o JOIN farms f ON f.id=o.farm_id
WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND o.status <> 'ARCHIVED' AND ($2::uuid IS NULL OR o.id=$2)
ORDER BY o.name`, farmID, only)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (orchardLoc, error) {
		var o orchardLoc
		err := r.Scan(&o.ID, &o.Name, &o.Address, &o.Lat, &o.Lon, &o.Timezone)
		return o, err
	})
}

// OrchardWeather là dữ liệu màn Thời tiết (WF-15) của một vườn.
type OrchardWeather struct {
	OrchardID   uuid.UUID  `json:"orchard_id"`
	OrchardName string     `json:"orchard_name"`
	Address     *string    `json:"address"`
	Latitude    float64    `json:"latitude"`
	Longitude   float64    `json:"longitude"`
	Provider    string     `json:"provider"`
	FetchedAt   time.Time  `json:"fetched_at"`
	IssuedAt    *time.Time `json:"issued_at"`
	Stale       bool       `json:"stale"`
	Current     *Current   `json:"current"`
	Hourly      []Hour     `json:"hourly"` // từ giờ hiện tại, tối đa 48 giờ
	Daily       []Day      `json:"daily"`
	Advisories  []Advisory `json:"advisories"`
	Rule        Rule       `json:"rule"`
}

func (s *Service) Orchard(ctx context.Context, farmID, orchardID uuid.UUID) (*OrchardWeather, error) {
	os, err := s.orchards(ctx, farmID, &orchardID)
	if err != nil {
		return nil, err
	}
	if len(os) == 0 {
		return nil, httpx.ErrNotFound
	}
	o := os[0]
	if o.Lat == nil || o.Lon == nil {
		return nil, ErrNoLocation
	}
	c, err := s.forecast(ctx, *o.Lat, *o.Lon, o.Timezone)
	if err != nil {
		return nil, err
	}
	rule, err := s.GetRule(ctx, farmID)
	if err != nil {
		return nil, err
	}
	now := s.now()
	f := c.Forecast
	return &OrchardWeather{OrchardID: o.ID, OrchardName: o.Name, Address: o.Address, Latitude: *o.Lat, Longitude: *o.Lon,
		Provider: f.Provider, FetchedAt: c.FetchedAt, IssuedAt: f.IssuedAt, Stale: c.Stale, Current: f.Current,
		Hourly: upcoming(f.Hourly, now, 48), Daily: f.Daily, Advisories: Advisories(f, rule, now), Rule: rule}, nil
}

func upcoming(hs []Hour, now time.Time, n int) []Hour {
	out := []Hour{}
	for _, h := range hs {
		if h.Time.Add(time.Hour).After(now) {
			out = append(out, h)
			if len(out) == n {
				break
			}
		}
	}
	return out
}

// OverviewItem là khối thời tiết tóm tắt của một vườn trên Tổng quan và Danh sách vườn.
type OverviewItem struct {
	OrchardID   uuid.UUID  `json:"orchard_id"`
	OrchardName string     `json:"orchard_name"`
	HasLocation bool       `json:"has_location"`
	Unavailable bool       `json:"unavailable"`
	Stale       bool       `json:"stale"`
	FetchedAt   *time.Time `json:"fetched_at"`
	Current     *Current   `json:"current"`
	Today       *Day       `json:"today"`
	// RainProbMaxPct: khả năng mưa cao nhất trong khung giờ của quy tắc (mặc định 6 giờ tới).
	RainProbMaxPct *float64   `json:"rain_prob_max_pct"`
	Advisories     []Advisory `json:"advisories"`
}

type Overview struct {
	Items        []OverviewItem `json:"items"`
	HorizonHours int            `json:"horizon_hours"`
	Enabled      bool           `json:"enabled"` // backend có nối nhà cung cấp thời tiết hay không
}

func (s *Service) Overview(ctx context.Context, farmID uuid.UUID) (*Overview, error) {
	os, err := s.orchards(ctx, farmID, nil)
	if err != nil {
		return nil, err
	}
	rule, err := s.GetRule(ctx, farmID)
	if err != nil {
		return nil, err
	}
	now := s.now()
	items := make([]OverviewItem, len(os))
	var wg sync.WaitGroup
	sem := make(chan struct{}, 4)
	for i, o := range os {
		items[i] = OverviewItem{OrchardID: o.ID, OrchardName: o.Name, HasLocation: o.Lat != nil && o.Lon != nil,
			Advisories: []Advisory{}}
		if !items[i].HasLocation {
			continue
		}
		wg.Add(1)
		go func(it *OverviewItem, o orchardLoc) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			c, err := s.forecast(ctx, *o.Lat, *o.Lon, o.Timezone)
			if err != nil {
				if !errors.Is(err, ErrUnavailable) {
					s.log.Error("weather overview", "orchard", o.ID, "error", err)
				}
				it.Unavailable = true
				return
			}
			f := c.Forecast
			it.Stale, it.FetchedAt, it.Current = c.Stale, &c.FetchedAt, f.Current
			today := now.In(time.FixedZone("", 0))
			if len(f.Hourly) > 0 {
				today = now.In(f.Hourly[0].Time.Location())
			}
			for i := range f.Daily {
				if f.Daily[i].Date == today.Format(time.DateOnly) {
					it.Today = &f.Daily[i]
				}
			}
			for _, h := range upcoming(f.Hourly, now, rule.HorizonHours) {
				if h.PrecipProbPct != nil && (it.RainProbMaxPct == nil || *h.PrecipProbPct > *it.RainProbMaxPct) {
					v := *h.PrecipProbPct
					it.RainProbMaxPct = &v
				}
			}
			it.Advisories = Advisories(f, rule, now)
		}(&items[i], o)
	}
	wg.Wait()
	return &Overview{Items: items, HorizonHours: rule.HorizonHours, Enabled: s.provider != nil}, nil
}
