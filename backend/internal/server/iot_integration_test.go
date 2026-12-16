package server

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"strings"
	"testing"
	"time"

	mqtt "github.com/eclipse/paho.mqtt.golang"
	"github.com/jackc/pgx/v5/pgxpool"
	mochi "github.com/mochi-mqtt/server/v2"
	mochiauth "github.com/mochi-mqtt/server/v2/hooks/auth"
	"github.com/mochi-mqtt/server/v2/listeners"

	"github.com/thongnm-dev/agrifarm/backend/internal/config"
	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
)

func jsonBody(v any) []byte {
	b, _ := json.Marshal(v)
	return b
}

func status(sensors ...[2]string) []byte {
	list := []map[string]string{}
	for _, s := range sensors {
		list = append(list, map[string]string{"ch": s[0], "type": s[1]})
	}
	return jsonBody(map[string]any{"online": true, "fw": "1.0.0", "sample_sec": 300, "sensors": list})
}

func telemetry(msgID string, ts time.Time, readings ...map[string]any) []byte {
	return jsonBody(map[string]any{"msg_id": msgID, "ts": ts.Unix(), "readings": readings})
}

func sensorBy(t *testing.T, items []any, channel string) map[string]any {
	t.Helper()
	return find(t, items, "channel", channel)
}

func TestIoTMonitoring(t *testing.T) {
	h, db := setupWith(t, func(c *config.Config) {
		c.EMQXHookSecret = "hook-secret"
		c.MQTTUsername = "agrifarm-backend"
		c.MQTTPassword = "backend-pass"
	})
	ctx := context.Background()
	owner, _ := register(t, h, "0912000601")
	other, _ := register(t, h, "0912000602")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại IoT"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	f2 := other.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại khác"}, http.StatusCreated)
	base2 := "/api/v1/farms/" + f2["id"].(string)
	a := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	b := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn B", "area_ha": "1"}, http.StatusCreated)["id"].(string)

	// Chưa có thiết bị: màn IoT hiển thị "Kết nối thiết bị".
	ov := owner.do("GET", base+"/iot/overview", nil, http.StatusOK)
	if len(ov["devices"].([]any)) != 0 {
		t.Fatalf("expected no devices: %v", ov)
	}

	devs, err := iot.Provision(ctx, db, 2, "")
	if err != nil {
		t.Fatal(err)
	}
	d1 := devs[0]
	owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": d1.Serial, "claim_code": "WRONG123"},
		http.StatusUnprocessableEntity)
	// Gõ chữ thường, có gạch nối vẫn khớp mã.
	dev := owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": strings.ToLower(d1.Serial),
		"claim_code": strings.ToLower(iot.FormatClaimCode(d1.ClaimCode)), "name": "Tủ vườn A", "orchard_id": a},
		http.StatusCreated)
	devID := dev["id"].(string)
	if dev["name"] != "Tủ vườn A" || dev["orchard_id"] != a || dev["online"] != false {
		t.Fatalf("claimed device: %v", dev)
	}
	owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": d1.Serial, "claim_code": d1.ClaimCode}, http.StatusConflict)
	e := other.do("POST", base2+"/iot/devices/claim", map[string]any{"serial": d1.Serial, "claim_code": d1.ClaimCode}, http.StatusConflict)
	if e["error"].(map[string]any)["code"] != "DEVICE_CLAIMED" {
		t.Fatalf("expected DEVICE_CLAIMED: %v", e)
	}
	other.do("GET", base+"/iot/overview", nil, http.StatusNotFound)

	in := iot.NewIngestor(db)
	if err := in.HandleStatus(ctx, d1.Serial, status([2]string{"soil1", "SOIL_MOISTURE"}, [2]string{"soil2", "SOIL_MOISTURE"},
		[2]string{"air_t", "AIR_TEMP"}, [2]string{"rain", "RAIN"}, [2]string{"bad", "LASER"}, [2]string{"Bad Ch", "AIR_TEMP"})); err != nil {
		t.Fatal(err)
	}
	now := time.Now()
	msg := telemetry("m1", now.Add(-time.Minute),
		map[string]any{"ch": "soil1", "raw": 2300}, map[string]any{"ch": "soil2", "raw": 2100},
		map[string]any{"ch": "air_t", "value": 31.5}, map[string]any{"ch": "rain", "value": 1.2},
		map[string]any{"ch": "unknown", "raw": 1})
	n, err := in.HandleTelemetry(ctx, d1.Serial, msg)
	if err != nil || n != 4 {
		t.Fatalf("telemetry inserted %d, err %v", n, err)
	}
	if n, _ := in.HandleTelemetry(ctx, d1.Serial, msg); n != 0 {
		t.Fatalf("duplicate msg_id must not insert, got %d", n)
	}

	ov = owner.do("GET", base+"/iot/overview", nil, http.StatusOK)
	if ov["devices_online"].(float64) != 1 || ov["devices_offline"].(float64) != 0 {
		t.Fatalf("device counts: %v", ov)
	}
	sensors := ov["sensors"].([]any)
	if len(sensors) != 4 {
		t.Fatalf("expected 4 sensors, got %d", len(sensors))
	}
	soil1 := sensorBy(t, sensors, "soil1")
	if soil1["last_value"] != nil || soil1["last_raw"] != "2300" || soil1["level"] != "UNKNOWN" || soil1["stale"] != false {
		t.Fatalf("uncalibrated soil sensor: %v", soil1)
	}
	if v := sensorBy(t, sensors, "air_t")["last_value"]; v != "31.5" {
		t.Fatalf("air temp: %v", v)
	}
	orch := ov["orchards"].([]any)[0].(map[string]any)
	if orch["orchard_id"] != a || orch["soil_moisture"] != nil || orch["air_temp"] != "31.5" || orch["rain_today"] != "1.2" {
		t.Fatalf("orchard summary before calibration: %v", orch)
	}

	// Hiệu chuẩn 2 điểm: 3000 → 5%, 1300 → 45%.
	cal := map[string]any{"raw_dry": "3000", "vwc_dry": "5", "raw_wet": "1300", "vwc_wet": "45"}
	s1 := owner.do("POST", base+"/iot/sensors/"+soil1["id"].(string)+"/calibration", cal, http.StatusOK)
	if s1["last_value"] != "21.5" || s1["calibration_version"].(float64) != 1 {
		t.Fatalf("calibrated soil1: %v", s1)
	}
	soil2 := sensorBy(t, sensors, "soil2")
	owner.do("POST", base+"/iot/sensors/"+soil2["id"].(string)+"/calibration", cal, http.StatusOK)
	owner.do("POST", base+"/iot/sensors/"+sensorBy(t, sensors, "air_t")["id"].(string)+"/calibration", cal,
		http.StatusUnprocessableEntity)
	owner.do("POST", base+"/iot/sensors/"+soil2["id"].(string)+"/calibration",
		map[string]any{"raw_dry": "3000", "vwc_dry": "50", "raw_wet": "1300", "vwc_wet": "45"}, http.StatusUnprocessableEntity)

	ov = owner.do("GET", base+"/iot/overview?orchard_id="+a, nil, http.StatusOK)
	orch = ov["orchards"].([]any)[0].(map[string]any)
	if orch["soil_moisture"] != "23.9" { // trung vị của 21.5 và 26.2
		t.Fatalf("median soil moisture: %v", orch)
	}

	// Ngưỡng và cảnh báo.
	owner.do("PUT", base+"/iot/sensors/"+soil1["id"].(string), map[string]any{"threshold_low": "60", "threshold_high": "25"},
		http.StatusUnprocessableEntity)
	owner.do("PUT", base+"/iot/sensors/"+soil1["id"].(string), map[string]any{"name": "Đầu dò gốc 1",
		"threshold_low": "25", "threshold_high": "60"}, http.StatusOK)
	in.HandleTelemetry(ctx, d1.Serial, telemetry("m2", now, map[string]any{"ch": "soil1", "raw": 2400})) // 19.1%
	ov = owner.do("GET", base+"/iot/overview", nil, http.StatusOK)
	alerts := ov["alerts"].([]any)
	if len(alerts) != 1 || alerts[0].(map[string]any)["kind"] != "LOW" || alerts[0].(map[string]any)["sensor_name"] != "Đầu dò gốc 1" {
		t.Fatalf("expected one LOW alert: %v", alerts)
	}
	orch = ov["orchards"].([]any)[0].(map[string]any)
	if orch["level"] != "LOW" || orch["open_alerts"].(float64) != 1 {
		t.Fatalf("orchard level: %v", orch)
	}
	// 26.2% chưa vượt độ trễ 2% (25 + 2): cảnh báo vẫn mở; 28.5% thì đóng.
	in.HandleTelemetry(ctx, d1.Serial, telemetry("m3", now.Add(time.Second), map[string]any{"ch": "soil1", "raw": 2100}))
	if n := len(owner.do("GET", base+"/iot/overview", nil, http.StatusOK)["alerts"].([]any)); n != 1 {
		t.Fatalf("alert should stay open inside hysteresis, got %d", n)
	}
	in.HandleTelemetry(ctx, d1.Serial, telemetry("m4", now.Add(2*time.Second), map[string]any{"ch": "soil1", "raw": 2000}))
	if n := len(owner.do("GET", base+"/iot/overview", nil, http.StatusOK)["alerts"].([]any)); n != 0 {
		t.Fatalf("alert should close, got %d", n)
	}
	// Số đo gửi bù (cũ hơn) chỉ vào lịch sử, không đổi giá trị hiện tại.
	in.HandleTelemetry(ctx, d1.Serial, telemetry("m0", now.Add(-time.Hour), map[string]any{"ch": "soil1", "raw": 2900}))
	s1 = owner.do("GET", base+"/iot/sensors/"+soil1["id"].(string), nil, http.StatusOK)
	if s1["last_raw"] != "2000" || s1["last_value"] != "28.5" {
		t.Fatalf("late reading changed current value: %v", s1)
	}

	hist := owner.do("GET", base+"/iot/sensors/"+soil1["id"].(string)+"/readings?period=1d", nil, http.StatusOK)
	if hist["uses_raw"] != false || len(hist["points"].([]any)) == 0 {
		t.Fatalf("history: %v", hist)
	}
	owner.do("GET", base+"/iot/sensors/"+soil1["id"].(string)+"/readings?period=2y", nil, http.StatusUnprocessableEntity)
	hist = owner.do("GET", base+"/iot/sensors/"+soil2["id"].(string)+"/readings?period=7d", nil, http.StatusOK)
	if hist["bucket_sec"].(float64) != 3600 {
		t.Fatalf("7d bucket: %v", hist["bucket_sec"])
	}

	// Chuyển thiết bị sang vườn B: cảm biến đi theo (trừ cảm biến đặt vị trí riêng).
	owner.do("PUT", base+"/iot/devices/"+devID, map[string]any{"name": "Tủ vườn B", "orchard_id": b}, http.StatusOK)
	ov = owner.do("GET", base+"/iot/overview?orchard_id="+b, nil, http.StatusOK)
	if len(ov["sensors"].([]any)) != 4 || ov["orchards"].([]any)[0].(map[string]any)["orchard_id"] != b {
		t.Fatalf("sensors should follow device to orchard B: %v", ov)
	}
	owner.do("PUT", base+"/iot/devices/"+devID, map[string]any{"name": "X", "orchard_id": a,
		"block_id": "00000000-0000-0000-0000-000000000001"}, http.StatusUnprocessableEntity)

	// Gỡ thiết bị: số đo sau đó bị bỏ qua; trang trại khác kích hoạt lại được.
	owner.do("POST", base+"/iot/devices/"+devID+"/remove", nil, http.StatusNoContent)
	if n, _ := in.HandleTelemetry(ctx, d1.Serial, telemetry("m5", now, map[string]any{"ch": "soil1", "raw": 2000})); n != 0 {
		t.Fatalf("removed device telemetry must be dropped, got %d", n)
	}
	if len(owner.do("GET", base+"/iot/devices", nil, http.StatusOK)["items"].([]any)) != 0 {
		t.Fatal("device should be removed")
	}
	other.do("POST", base2+"/iot/devices/claim", map[string]any{"serial": d1.Serial, "claim_code": d1.ClaimCode}, http.StatusCreated)
	// Cảm biến được tạo ngay từ danh sách kênh thiết bị đã báo, không chờ thiết bị kết nối lại.
	if n := len(other.do("GET", base2+"/iot/sensors", nil, http.StatusOK)["items"].([]any)); n != 4 {
		t.Fatalf("re-claimed device should get its 4 announced sensors, got %d", n)
	}

	// Thiết bị mất kết nối (Last Will).
	if err := in.HandleStatus(ctx, d1.Serial, jsonBody(map[string]any{"online": false})); err != nil {
		t.Fatal(err)
	}
	ov = other.do("GET", base2+"/iot/overview", nil, http.StatusOK)
	if ov["devices_offline"].(float64) != 1 {
		t.Fatalf("device should be offline: %v", ov)
	}

	// Hook xác thực / phân quyền của EMQX.
	hook := func(path string, body any, secret string, want int) map[string]any {
		t.Helper()
		c := &client{t: t, h: h}
		return c.doHeader("POST", path, body, map[string]string{"X-Hook-Secret": secret}, want)
	}
	authn := "/internal/emqx/authn"
	hook(authn, map[string]any{"username": d1.Serial, "password": d1.Secret, "clientid": d1.Serial}, "", http.StatusNotFound)
	if r := hook(authn, map[string]any{"username": d1.Serial, "password": d1.Secret, "clientid": d1.Serial}, "hook-secret", 200); r["result"] != "allow" || r["is_superuser"] != false {
		t.Fatalf("device authn: %v", r)
	}
	if r := hook(authn, map[string]any{"username": d1.Serial, "password": "nope", "clientid": d1.Serial}, "hook-secret", 200); r["result"] != "deny" {
		t.Fatalf("wrong secret must be denied: %v", r)
	}
	if r := hook(authn, map[string]any{"username": d1.Serial, "password": d1.Secret, "clientid": "other"}, "hook-secret", 200); r["result"] != "deny" {
		t.Fatalf("client id mismatch must be denied: %v", r)
	}
	if r := hook(authn, map[string]any{"username": "agrifarm-backend", "password": "backend-pass", "clientid": "api-1"}, "hook-secret", 200); r["result"] != "allow" || r["is_superuser"] != true {
		t.Fatalf("backend authn: %v", r)
	}
	authz := "/internal/emqx/authz"
	for _, tc := range []struct {
		topic, action, want string
	}{
		{"af/v1/" + d1.Serial + "/telemetry", "publish", "allow"},
		{"af/v1/" + d1.Serial + "/cmd", "subscribe", "allow"},
		{"af/v1/" + d1.Serial + "/cmd", "publish", "deny"},
		{"af/v1/" + devs[1].Serial + "/telemetry", "publish", "deny"},
		{"af/v1/+/telemetry", "subscribe", "deny"},
	} {
		if r := hook(authz, map[string]any{"username": d1.Serial, "topic": tc.topic, "action": tc.action}, "hook-secret", 200); r["result"] != tc.want {
			t.Fatalf("authz %s %s: %v, want %s", tc.action, tc.topic, r["result"], tc.want)
		}
	}
}

// TestIoTMQTTBridge chạy cầu nối với một MQTT broker nhúng: thiết bị gửi status + telemetry, số đo vào CSDL.
func TestIoTMQTTBridge(t *testing.T) {
	h, db := setupWith(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	owner, _ := register(t, h, "0912000603")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại MQTT"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	devs, err := iot.Provision(ctx, db, 1, "")
	if err != nil {
		t.Fatal(err)
	}
	d := devs[0]
	owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": d.Serial, "claim_code": d.ClaimCode}, http.StatusCreated)

	addr := startBroker(t)
	bridge := iot.NewBridge(iot.BridgeConfig{URL: "tcp://" + addr}, iot.NewIngestor(db), slog.New(slog.NewTextHandler(io.Discard, nil)))
	if err := bridge.Start(ctx); err != nil {
		t.Fatal(err)
	}
	waitFor(t, "bridge connect", bridge.Connected)
	time.Sleep(200 * time.Millisecond) // chờ SUBSCRIBE xong

	dc := mqtt.NewClient(mqtt.NewClientOptions().AddBroker("tcp://" + addr).SetClientID(d.Serial))
	if tok := dc.Connect(); tok.Wait() && tok.Error() != nil {
		t.Fatal(tok.Error())
	}
	defer dc.Disconnect(100)
	pub := func(kind string, payload []byte) {
		if tok := dc.Publish("af/v1/"+d.Serial+"/"+kind, 1, false, payload); tok.Wait() && tok.Error() != nil {
			t.Fatal(tok.Error())
		}
	}
	pub("status", status([2]string{"soil1", "SOIL_MOISTURE"}))
	waitFor(t, "sensor created", func() bool { return count(t, db, "SELECT count(*) FROM sensors") == 1 })
	pub("telemetry", telemetry("b1", time.Now(), map[string]any{"ch": "soil1", "raw": 2500}))
	waitFor(t, "reading stored", func() bool { return count(t, db, "SELECT count(*) FROM sensor_readings") == 1 })
	ov := owner.do("GET", base+"/iot/overview", nil, http.StatusOK)
	if ov["devices_online"].(float64) != 1 || ov["sensors"].([]any)[0].(map[string]any)["last_raw"] != "2500" {
		t.Fatalf("overview after MQTT: %v", ov)
	}
}

func startBroker(t *testing.T) string {
	t.Helper()
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	addr := l.Addr().String()
	l.Close()
	srv := mochi.New(&mochi.Options{Logger: slog.New(slog.NewTextHandler(io.Discard, nil))})
	if err := srv.AddHook(new(mochiauth.AllowHook), nil); err != nil {
		t.Fatal(err)
	}
	if err := srv.AddListener(listeners.NewTCP(listeners.Config{ID: "test", Address: addr})); err != nil {
		t.Fatal(err)
	}
	go func() { _ = srv.Serve() }()
	t.Cleanup(func() { _ = srv.Close() })
	return addr
}

func waitFor(t *testing.T, what string, ok func() bool) {
	t.Helper()
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if ok() {
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
	t.Fatalf("timeout waiting for %s", what)
}

func count(t *testing.T, db *pgxpool.Pool, q string) int {
	t.Helper()
	var n int
	if err := db.QueryRow(context.Background(), q).Scan(&n); err != nil {
		t.Fatal(fmt.Errorf("%s: %w", q, err))
	}
	return n
}
