package server

import (
	"context"
	"net/http"
	"strings"
	"testing"
	"time"

	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
)

// configZone trả cấu hình của một van trong bản cấu hình gửi xuống bộ điều khiển.
func configZone(cfg map[string]any, valve string) map[string]any {
	if cfg == nil {
		return nil
	}
	for _, z := range cfg["zones"].([]any) {
		if m := z.(map[string]any); m["valve"] == valve {
			return m
		}
	}
	return nil
}

// eventually chờ vòng đối soát luật tưới (chạy nền) đạt điều kiện.
func eventually(t *testing.T, what string, cond func() bool) {
	t.Helper()
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		if cond() {
			return
		}
		time.Sleep(20 * time.Millisecond)
	}
	t.Fatalf("timeout waiting for %s", what)
}

func TestIrrigationRules(t *testing.T) {
	pub := &fakePublisher{}
	h, db := setupOpts(t, nil, Options{Publisher: pub, RuleLoopEvery: 50 * time.Millisecond})
	ctx := context.Background()
	owner, _ := register(t, h, "0912000801")
	worker, _ := register(t, h, "0912000802")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại luật tưới"}, http.StatusCreated)
	farmID := f["id"].(string)
	base := "/api/v1/farms/" + farmID
	a := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	blk := owner.do("POST", base+"/orchards/"+a+"/blocks", map[string]any{"name": "Khu 1"}, http.StatusCreated)["id"].(string)
	inv := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000802", "role": "WORKER"}, http.StatusCreated)
	worker.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)

	devs, _ := iot.Provision(ctx, db, 1, "")
	d := devs[0]
	owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": d.Serial, "claim_code": d.ClaimCode, "orchard_id": a},
		http.StatusCreated)
	in := iot.NewIngestor(db)
	status := func(extra map[string]any) {
		t.Helper()
		msg := map[string]any{
			"online": true, "sample_sec": 300, "mode": "AUTO", "estop": false,
			"outputs":   map[string]bool{"pump1": false, "valve1": false, "valve2": false},
			"sensors":   []map[string]string{{"ch": "soil1", "type": "SOIL_MOISTURE"}, {"ch": "soil2", "type": "SOIL_MOISTURE"}},
			"actuators": []map[string]string{{"ch": "pump1", "type": "PUMP"}, {"ch": "valve1", "type": "VALVE"}, {"ch": "valve2", "type": "VALVE"}},
		}
		for k, v := range extra {
			msg[k] = v
		}
		if err := in.HandleStatus(ctx, d.Serial, jsonBody(msg)); err != nil {
			t.Fatal(err)
		}
	}
	event := func(ev map[string]any) {
		t.Helper()
		if err := in.HandleEvent(ctx, d.Serial, jsonBody(ev)); err != nil {
			t.Fatal(err)
		}
	}
	status(nil)
	sensors := owner.do("GET", base+"/iot/sensors", nil, http.StatusOK)["items"].([]any)
	soil1 := sensorBy(t, sensors, "soil1")["id"].(string)
	soil2 := sensorBy(t, sensors, "soil2")["id"].(string)

	pump := owner.do("POST", base+"/iot/pumps", map[string]any{"name": "Bơm giếng", "device_id": dev(t, owner, base), "channel": "pump1"},
		http.StatusCreated)
	zone := owner.do("POST", base+"/iot/zones", map[string]any{"name": "Vùng 1", "orchard_id": a, "block_ids": []string{blk},
		"pump_id": pump["id"], "valve_channel": "valve1", "max_run_min": 15, "sensor_ids": []string{soil1, soil2}}, http.StatusCreated)
	zoneID := zone["id"].(string)
	ruleURL := base + "/iot/zones/" + zoneID + "/rule"

	// Chưa có luật; mặc định không cho tưới tự động trong 2 giai đoạn xiết nước.
	v := owner.do("GET", ruleURL, nil, http.StatusOK)
	if v["state"] != "NONE" || v["rule"] != nil || v["usable_sensors"].(float64) != 0 {
		t.Fatalf("initial rule view: %v", v)
	}
	defaults := v["default_stages"].([]any)
	for _, s := range defaults {
		if s == "FLOWER_INDUCTION" || s == "FLOWERING_PREPARATION" {
			t.Fatalf("water-stress stage in defaults: %v", defaults)
		}
	}
	if len(defaults) != len(v["stages"].([]any))-2 {
		t.Fatalf("defaults: %v of %v", defaults, v["stages"])
	}

	rule := map[string]any{"enabled": true, "start_below": "25", "stop_above": "35", "run_min": 10,
		"windows": []map[string]string{{"from": "5:00", "to": "09:00"}}}
	// Bật luật khi cảm biến chưa hiệu chuẩn: từ chối (bộ điều khiển phải tự tính VWC).
	e := owner.do("PUT", ruleURL, rule, http.StatusUnprocessableEntity)
	if !strings.Contains(e["error"].(map[string]any)["message"].(string), "hiệu chuẩn") {
		t.Fatalf("no sensor: %v", e)
	}
	cal := map[string]any{"raw_dry": "3000", "vwc_dry": "5", "raw_wet": "1300", "vwc_wet": "45"}
	owner.do("POST", base+"/iot/sensors/"+soil1+"/calibration", cal, http.StatusOK)

	// Kiểm tra cấu hình (ADR-009 quy tắc 4).
	bad := func(field string, val any) {
		t.Helper()
		r := map[string]any{}
		for k, x := range rule {
			r[k] = x
		}
		r[field] = val
		owner.do("PUT", ruleURL, r, http.StatusUnprocessableEntity)
	}
	bad("stop_above", "25")                                             // bắt đầu phải < dừng
	bad("run_min", 16)                                                  // vượt giới hạn của vùng
	bad("windows", []map[string]string{{"from": "7:00", "to": "7:00"}}) // khung giờ rỗng
	bad("allowed_stages", []string{"NOT_A_STAGE"})
	worker.do("PUT", ruleURL, rule, http.StatusForbidden)

	v = owner.do("PUT", ruleURL, rule, http.StatusOK)
	r := v["rule"].(map[string]any)
	if v["state"] != "PENDING" || v["usable_sensors"].(float64) != 1 || r["run_sec"].(float64) != 600 ||
		r["min_gap_sec"].(float64) != 3600 || r["no_rise_sec"].(float64) != 1200 {
		t.Fatalf("saved rule: %v", v)
	}
	if w := r["windows"].([]any)[0].(map[string]any); w["from"] != "05:00" || w["to"] != "09:00" {
		t.Fatalf("windows normalised: %v", w)
	}
	ver := r["config_version"].(float64)

	// Cấu hình có luật được gửi xuống (retained) với đúng phiên bản; chỉ cảm biến đã hiệu chuẩn.
	eventually(t, "config with rule", func() bool {
		c := pub.lastConfig()
		return c != nil && c["version"].(float64) == ver && configZone(c, "valve1")["auto"] != nil
	})
	cfg := pub.lastConfig()
	if cfg["_topic"] != "af/v1/"+d.Serial+"/config" || cfg["tz_offset_min"].(float64) != 420 {
		t.Fatalf("config: %v", cfg)
	}
	auto := configZone(cfg, "valve1")["auto"].(map[string]any)
	if auto["start_below"] != "25" || auto["stop_above"] != "35" || auto["run_sec"].(float64) != 600 ||
		auto["stale_sec"].(float64) != 900 || len(auto["sensors"].([]any)) != 1 {
		t.Fatalf("auto config: %v", auto)
	}
	if s := auto["sensors"].([]any)[0].(map[string]any); s["ch"] != "soil1" || s["raw_dry"] != "3000" || s["vwc_wet"] != "45" {
		t.Fatalf("sensor calibration in config: %v", s)
	}
	if p := cfg["pumps"].([]any)[0].(map[string]any); p["ch"] != "pump1" || p["max_open"].(float64) != 1 {
		t.Fatalf("pump config: %v", p)
	}

	// Chỉ "đang áp dụng" khi bộ điều khiển xác nhận đúng phiên bản.
	status(map[string]any{"config_version": int(ver)})
	if v := owner.do("GET", ruleURL, nil, http.StatusOK); v["state"] != "ACTIVE" {
		t.Fatalf("after ack: %v", v["state"])
	}
	z := find(t, owner.do("GET", base+"/iot/zones", nil, http.StatusOK)["items"].([]any), "id", zoneID)
	if z["rule"].(map[string]any)["state"] != "ACTIVE" {
		t.Fatalf("zone rule summary: %v", z["rule"])
	}

	// Lần tưới do luật bật được ghi nguồn AUTO.
	event(map[string]any{"type": "RUN_START", "valve": "valve1", "auto": true, "duration_sec": 600})
	event(map[string]any{"type": "RUN_END", "valve": "valve1", "duration_sec": 420, "liters": 210, "reason": "MOISTURE_REACHED"})
	runs := owner.do("GET", base+"/iot/runs?zone_id="+zoneID, nil, http.StatusOK)["items"].([]any)
	if run := runs[0].(map[string]any); run["source"] != "AUTO" || run["planned_sec"].(float64) != 600 ||
		run["end_reason"] != "MOISTURE_REACHED" || run["actual_sec"].(float64) != 420 {
		t.Fatalf("auto run: %v", run)
	}
	var ruleOnRun *string
	_ = db.QueryRow(ctx, `SELECT rule_id::text FROM irrigation_runs WHERE zone_id=$1`, zoneID).Scan(&ruleOnRun)
	if ruleOnRun == nil || *ruleOnRun != r["id"] {
		t.Fatalf("run rule id: %v", ruleOnRun)
	}

	// Vườn chuyển sang "Kích thích ra hoa": luật tự tạm dừng, cấu hình gửi lại không còn tưới tự động.
	tpl := func(code string) string {
		var id string
		if err := db.QueryRow(ctx, `SELECT id FROM growth_stage_templates WHERE farm_id=$1 AND code=$2`, farmID, code).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}
	today := time.Now().In(dbutil.VNLocation).Format("2006-01-02")
	cy := owner.do("POST", base+"/orchards/"+a+"/crop-cycles", map[string]any{"name": "Vụ 2026", "start_date": "2026-06-01",
		"initial_stage_template_id": tpl("FRUIT_DEVELOPMENT")}, http.StatusCreated)
	// Giai đoạn bắt đầu từ ngày mai chưa có hiệu lực.
	tomorrow := time.Now().In(dbutil.VNLocation).AddDate(0, 0, 1).Format("2006-01-02")
	owner.do("POST", base+"/crop-cycles/"+cy["id"].(string)+"/stages", map[string]any{"template_id": tpl("FLOWERING_PREPARATION"),
		"block_id": blk, "started_on": tomorrow}, http.StatusCreated)
	time.Sleep(200 * time.Millisecond)
	if v := owner.do("GET", ruleURL, nil, http.StatusOK); v["state"] != "ACTIVE" {
		t.Fatalf("future stage must not pause: %v", v["state"])
	}
	owner.do("POST", base+"/crop-cycles/"+cy["id"].(string)+"/stages", map[string]any{"template_id": tpl("FLOWER_INDUCTION"),
		"started_on": today}, http.StatusCreated)
	eventually(t, "stage pause", func() bool {
		return owner.do("GET", ruleURL, nil, http.StatusOK)["state"] == "PAUSED"
	})
	v = owner.do("GET", ruleURL, nil, http.StatusOK)
	r = v["rule"].(map[string]any)
	if r["paused_reason"] != "STAGE" || r["paused_stage"] != "FLOWER_INDUCTION" || r["paused_stage_name"] != "Kích thích ra hoa" ||
		!strings.Contains(r["paused_detail"].(string), "Kích thích ra hoa") {
		t.Fatalf("paused rule: %v", r)
	}
	if cur := v["current_stages"].([]any); len(cur) != 1 || cur[0].(map[string]any)["code"] != "FLOWER_INDUCTION" {
		t.Fatalf("current stages: %v", cur)
	}
	eventually(t, "config without auto", func() bool {
		c := pub.lastConfig()
		return c["version"].(float64) == r["config_version"].(float64) && configZone(c, "valve1")["auto"] == nil
	})

	// Bật lại phải chủ động, và chỉ khi người dùng cho phép giai đoạn đó.
	if errCode(owner.do("POST", ruleURL+"/resume", nil, http.StatusConflict)) != "STAGE_NOT_ALLOWED" {
		t.Fatal("resume during flower induction must be refused")
	}
	stages := append(append([]any{}, defaults...), "FLOWER_INDUCTION")
	rule["allowed_stages"] = stages
	if v := owner.do("PUT", ruleURL, rule, http.StatusOK); v["state"] != "PAUSED" {
		t.Fatalf("saving must not clear the pause: %v", v["state"])
	}
	v = owner.do("POST", ruleURL+"/resume", nil, http.StatusOK)
	if v["state"] != "PENDING" || v["rule"].(map[string]any)["paused_reason"] != nil {
		t.Fatalf("resumed: %v", v)
	}
	time.Sleep(200 * time.Millisecond) // vòng đối soát không được tạm dừng lại
	if v := owner.do("GET", ruleURL, nil, http.StatusOK); v["state"] != "PENDING" {
		t.Fatalf("allowed stage must stay resumed: %v", v["state"])
	}

	// Tưới mà độ ẩm không tăng: bộ điều khiển báo, luật tạm dừng với lý do cảm biến.
	event(map[string]any{"type": "RULE_FAULT", "valve": "valve1", "reason": "NO_RISE"})
	r = owner.do("GET", ruleURL, nil, http.StatusOK)["rule"].(map[string]any)
	if r["paused_reason"] != "SENSOR_FAULT" || !strings.Contains(r["paused_detail"].(string), "20 phút") {
		t.Fatalf("fault pause: %v", r)
	}
	owner.do("POST", ruleURL+"/resume", nil, http.StatusOK)

	// Thiết bị báo phiên bản cũ (mất cấu hình): gửi lại.
	eventually(t, "config sent", func() bool {
		var sent, want int
		_ = db.QueryRow(ctx, `SELECT config_sent_version, config_version FROM devices WHERE serial=$1`, d.Serial).Scan(&sent, &want)
		return sent == want
	})
	before := len(pub.configs)
	status(map[string]any{"config_version": 1})
	eventually(t, "config re-sent", func() bool {
		pub.mu.Lock()
		defer pub.mu.Unlock()
		return len(pub.configs) > before
	})

	// Tắt luật; xóa vùng thì luật cũng bị xóa và cấu hình bỏ van đó.
	rule["enabled"] = false
	if v := owner.do("PUT", ruleURL, rule, http.StatusOK); v["state"] != "OFF" {
		t.Fatalf("disabled: %v", v["state"])
	}
	owner.do("POST", base+"/iot/zones/"+zoneID+"/delete", nil, http.StatusNoContent)
	owner.do("GET", ruleURL, nil, http.StatusNotFound)
	eventually(t, "config without zone", func() bool {
		c := pub.lastConfig()
		return configZone(c, "valve1") == nil
	})
}

func dev(t *testing.T, c *client, base string) string {
	t.Helper()
	return c.do("GET", base+"/iot/devices", nil, http.StatusOK)["items"].([]any)[0].(map[string]any)["id"].(string)
}
