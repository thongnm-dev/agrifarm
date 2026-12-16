package server

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/config"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/migrations"
)

// Chạy với TEST_DATABASE_URL trỏ tới một CSDL trống dành riêng cho test (schema sẽ bị xóa).
func setup(t *testing.T) http.Handler {
	t.Helper()
	h, _ := setupWith(t, nil)
	return h
}

// setupWith cho phép chỉnh cấu hình và trả cả pool CSDL (dùng cho test IoT: cấp thiết bị, giả lập MQTT).
func setupWith(t *testing.T, tweak func(*config.Config)) (http.Handler, *pgxpool.Pool) {
	t.Helper()
	return setupOpts(t, tweak, Options{})
}

func setupOpts(t *testing.T, tweak func(*config.Config), opts Options) (http.Handler, *pgxpool.Pool) {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL not set")
	}
	gin.SetMode(gin.TestMode)
	ctx := context.Background()
	db, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(db.Close)
	if _, err := db.Exec(ctx, `DROP SCHEMA public CASCADE; CREATE SCHEMA public;`); err != nil {
		t.Fatal(err)
	}
	if err := database.Migrate(db, migrations.FS, "."); err != nil {
		t.Fatal(err)
	}
	cfg := config.Config{JWTSecret: []byte("test-secret-test-secret-test-secret!"), AccessTokenTTL: time.Minute,
		RefreshTokenTTL: time.Hour, MinAppVersion: "0.1.0", Env: "test"}
	if tweak != nil {
		tweak(&cfg)
	}
	ctx, cancel := context.WithCancel(context.Background())
	t.Cleanup(cancel) // chạy trước db.Close (LIFO): dừng bộ lắng nghe sự kiện IoT
	opts.Context = ctx
	return New(cfg, db, slog.New(slog.NewTextHandler(io.Discard, nil)), opts), db
}

type client struct {
	t     *testing.T
	h     http.Handler
	token string
}

func (c *client) do(method, path string, body any, wantStatus int) map[string]any {
	c.t.Helper()
	return c.doHeader(method, path, body, nil, wantStatus)
}

func (c *client) doHeader(method, path string, body any, headers map[string]string, wantStatus int) map[string]any {
	c.t.Helper()
	var r io.Reader
	if body != nil {
		b, _ := json.Marshal(body)
		r = bytes.NewReader(b)
	}
	req := httptest.NewRequest(method, path, r)
	req.Header.Set("Content-Type", "application/json")
	if c.token != "" {
		req.Header.Set("Authorization", "Bearer "+c.token)
	}
	for k, v := range headers {
		req.Header.Set(k, v)
	}
	w := httptest.NewRecorder()
	c.h.ServeHTTP(w, req)
	if w.Code != wantStatus {
		c.t.Fatalf("%s %s: status %d, want %d; body %s", method, path, w.Code, wantStatus, w.Body.String())
	}
	out := map[string]any{}
	if w.Body.Len() > 0 {
		_ = json.Unmarshal(w.Body.Bytes(), &out)
	}
	return out
}

func register(t *testing.T, h http.Handler, phone string) (*client, map[string]any) {
	c := &client{t: t, h: h}
	sess := c.do("POST", "/api/v1/auth/register", map[string]any{
		"phone": phone, "password": "matkhau123", "full_name": "Chủ vườn", "privacy_consent": true,
	}, http.StatusCreated)
	c.token = sess["tokens"].(map[string]any)["access_token"].(string)
	return c, sess
}

func TestAuthFlow(t *testing.T) {
	h := setup(t)
	anon := &client{t: t, h: h}
	anon.do("POST", "/api/v1/auth/register", map[string]any{"phone": "0912345678", "password": "matkhau123",
		"full_name": "A"}, http.StatusUnprocessableEntity) // thiếu đồng ý quyền riêng tư

	c, sess := register(t, h, "0912345678")
	anon.do("POST", "/api/v1/auth/register", map[string]any{"phone": "+84 912 345 678", "password": "matkhau123",
		"full_name": "B", "privacy_consent": true}, http.StatusConflict)

	me := c.do("GET", "/api/v1/me", nil, http.StatusOK)
	if me["phone"] != "+84912345678" {
		t.Fatalf("phone not normalized: %v", me["phone"])
	}
	anon.do("GET", "/api/v1/me", nil, http.StatusUnauthorized)

	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0912345678", "password": "sai"}, http.StatusUnauthorized)
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0912345678", "password": "matkhau123"}, http.StatusOK)

	// Xoay vòng refresh token; dùng lại token cũ thì cả họ token bị thu hồi.
	rt1 := sess["tokens"].(map[string]any)["refresh_token"].(string)
	t2 := anon.do("POST", "/api/v1/auth/refresh", map[string]any{"refresh_token": rt1}, http.StatusOK)
	rt2 := t2["refresh_token"].(string)
	anon.do("POST", "/api/v1/auth/refresh", map[string]any{"refresh_token": rt1}, http.StatusUnauthorized)
	anon.do("POST", "/api/v1/auth/refresh", map[string]any{"refresh_token": rt2}, http.StatusUnauthorized)
}

func TestLoginRateLimit(t *testing.T) {
	h := setup(t)
	register(t, h, "0987654321")
	anon := &client{t: t, h: h}
	for i := 0; i < 5; i++ {
		anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0987654321", "password": "sai"}, http.StatusUnauthorized)
	}
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0987654321", "password": "matkhau123"}, http.StatusTooManyRequests)
}

func TestFarmOrchardFlow(t *testing.T) {
	h := setup(t)
	owner, _ := register(t, h, "0912345678")
	stranger, _ := register(t, h, "0911111111")

	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại Phú Hữu"}, http.StatusCreated)
	farmID := f["id"].(string)
	base := "/api/v1/farms/" + farmID

	cat := owner.do("GET", base+"/catalog", nil, http.StatusOK)
	if n := len(cat["growth_stage_templates"].([]any)); n != 9 {
		t.Fatalf("expected 9 default growth stages, got %d", n)
	}
	if n := len(cat["activity_types"].([]any)); n != 9 {
		t.Fatalf("expected 9 default activity types, got %d", n)
	}
	if n := len(cat["units"].([]any)); n < 10 {
		t.Fatalf("expected system units, got %d", n)
	}

	// Người ngoài không thấy trang trại (404, không lộ sự tồn tại).
	stranger.do("GET", base, nil, http.StatusNotFound)
	stranger.do("GET", base+"/orchards", nil, http.StatusNotFound)

	orchardID := uuid.NewString() // UUID do client sinh khi offline
	o := owner.do("POST", base+"/orchards", map[string]any{"id": orchardID, "name": "Vườn A", "area_ha": "2.5",
		"planted_on": "2018-05-01", "planting_area_code": "VN-TG-001"}, http.StatusCreated)
	if o["display_status"] != "PREPARING" {
		t.Fatalf("new orchard without crop cycle should be PREPARING, got %v", o["display_status"])
	}
	owner.do("POST", base+"/orchards", map[string]any{"name": ""}, http.StatusUnprocessableEntity)
	// Gửi lại cùng thao tác tạo (mất phản hồi khi đồng bộ) trả bản đã có, không ghi đè.
	again := owner.do("POST", base+"/orchards", map[string]any{"id": orchardID, "name": "Tên khác"}, http.StatusCreated)
	if again["name"] != "Vườn A" {
		t.Fatalf("retried create must not overwrite, got %v", again["name"])
	}

	// UUID đã dùng ở trang trại khác bị từ chối, không ghi đè.
	sf := stranger.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại khác"}, http.StatusCreated)
	stranger.do("POST", "/api/v1/farms/"+sf["id"].(string)+"/orchards", map[string]any{"id": orchardID, "name": "X"}, http.StatusConflict)

	v := owner.do("POST", base+"/varieties", map[string]any{"name": "Ri6"}, http.StatusCreated)
	ob := base + "/orchards/" + orchardID
	b := owner.do("POST", ob+"/blocks", map[string]any{"name": "Khu 1", "variety_id": v["id"], "area_ha": "0.8",
		"planted_year": 2019, "tree_count": 200, "bearing_count": 180}, http.StatusCreated)
	owner.do("POST", ob+"/blocks", map[string]any{"name": "Khu 2", "area_ha": "0.7", "tree_count": 120}, http.StatusCreated)
	if b["variety_name"] != "Ri6" || b["tree_count"].(float64) != 200 {
		t.Fatalf("unexpected block %v", b)
	}
	// Khóa ngoại thuộc trang trại khác bị từ chối.
	sv := stranger.do("POST", "/api/v1/farms/"+sf["id"].(string)+"/varieties", map[string]any{"name": "Monthong"}, http.StatusCreated)
	owner.do("POST", ob+"/blocks", map[string]any{"name": "Khu 3", "variety_id": sv["id"]}, http.StatusUnprocessableEntity)

	owner.do("POST", ob+"/blocks/"+b["id"].(string)+"/tree-counts", map[string]any{"effective_date": time.Now().In(time.FixedZone("ICT", 7*3600)).Format(time.DateOnly),
		"tree_count": 195, "bearing_count": 180, "reason": "5 cây chết"}, http.StatusCreated)

	got := owner.do("GET", ob, nil, http.StatusOK)
	if got["tree_count"].(float64) != 315 || got["bearing_count"].(float64) != 180 || got["block_count"].(float64) != 2 {
		t.Fatalf("unexpected totals: trees=%v bearing=%v blocks=%v", got["tree_count"], got["bearing_count"], got["block_count"])
	}
	if got["blocks_area_ha"] != "1.5000" {
		t.Fatalf("unexpected block area %v", got["blocks_area_ha"])
	}

	// Khóa lạc quan theo version.
	ver := got["version"]
	owner.do("PUT", ob, map[string]any{"name": "Vườn A1", "version": ver}, http.StatusOK)
	owner.do("PUT", ob, map[string]any{"name": "Vườn A2", "version": ver}, http.StatusConflict)

	owner.do("POST", ob+"/archive", nil, http.StatusOK)
	list := owner.do("GET", base+"/orchards", nil, http.StatusOK)
	if n := len(list["items"].([]any)); n != 0 {
		t.Fatalf("archived orchard should be hidden by default, got %d", n)
	}
	list = owner.do("GET", base+"/orchards?include_archived=true", nil, http.StatusOK)
	if n := len(list["items"].([]any)); n != 1 {
		t.Fatalf("expected archived orchard with include_archived, got %d", n)
	}
}
