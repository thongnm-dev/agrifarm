package server

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/gorilla/websocket"

	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
)

// fakePublisher ghi lại lệnh gửi xuống thiết bị thay cho broker MQTT.
type fakePublisher struct {
	mu      sync.Mutex
	msgs    []map[string]any
	configs []map[string]any // cấu hình luật tưới (retained), tách khỏi lệnh
	fail    bool
}

func (p *fakePublisher) Publish(topic string, payload []byte, retained bool) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.fail {
		return errors.New("broker down")
	}
	var m map[string]any
	_ = json.Unmarshal(payload, &m)
	m["_topic"] = topic
	if retained {
		p.configs = append(p.configs, m)
		return nil
	}
	p.msgs = append(p.msgs, m)
	return nil
}

func (p *fakePublisher) lastConfig() map[string]any {
	p.mu.Lock()
	defer p.mu.Unlock()
	if len(p.configs) == 0 {
		return nil
	}
	return p.configs[len(p.configs)-1]
}

func (p *fakePublisher) last() map[string]any {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.msgs[len(p.msgs)-1]
}

func errCode(m map[string]any) string { return m["error"].(map[string]any)["code"].(string) }

func TestIrrigationControl(t *testing.T) {
	pub := &fakePublisher{}
	h, db := setupOpts(t, nil, Options{Publisher: pub})
	ctx := context.Background()
	owner, _ := register(t, h, "0912000701")
	worker, _ := register(t, h, "0912000702")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại tưới"}, http.StatusCreated)
	if f["can_control_irrigation"] != true {
		t.Fatalf("owner must have irrigation permission: %v", f)
	}
	base := "/api/v1/farms/" + f["id"].(string)
	a := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	blk := owner.do("POST", base+"/orchards/"+a+"/blocks", map[string]any{"name": "Khu 1"}, http.StatusCreated)["id"].(string)

	// Công nhân trong trang trại, chưa có quyền điều khiển tưới.
	inv := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000702", "role": "WORKER"}, http.StatusCreated)
	worker.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)

	devs, _ := iot.Provision(ctx, db, 1, "")
	d := devs[0]
	dev := owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": d.Serial, "claim_code": d.ClaimCode, "orchard_id": a},
		http.StatusCreated)
	in := iot.NewIngestor(db)
	state := func(mode string, estop bool, outputs map[string]bool) {
		t.Helper()
		if err := in.HandleStatus(ctx, d.Serial, jsonBody(map[string]any{
			"online": true, "sample_sec": 300, "mode": mode, "estop": estop, "outputs": outputs,
			"sensors":   []map[string]string{{"ch": "soil1", "type": "SOIL_MOISTURE"}},
			"actuators": []map[string]string{{"ch": "pump1", "type": "PUMP"}, {"ch": "valve1", "type": "VALVE"}, {"ch": "valve2", "type": "VALVE"}},
		})); err != nil {
			t.Fatal(err)
		}
	}
	state("AUTO", false, map[string]bool{"pump1": false, "valve1": false, "valve2": false})
	devJSON := owner.do("GET", base+"/iot/devices/"+dev["id"].(string), nil, http.StatusOK)
	if devJSON["panel_mode"] != "AUTO" || devJSON["estop"] != false {
		t.Fatalf("device state: %v", devJSON)
	}
	if outs := devJSON["outputs"].([]any); len(outs) != 3 || find(t, outs, "ch", "pump1")["type"] != "PUMP" || find(t, outs, "ch", "pump1")["on"] != false {
		t.Fatalf("device outputs: %v", outs)
	}
	sensorID := owner.do("GET", base+"/iot/sensors", nil, http.StatusOK)["items"].([]any)[0].(map[string]any)["id"].(string)

	// Cấu hình bơm và vùng tưới.
	owner.do("POST", base+"/iot/pumps", map[string]any{"name": "Bơm giếng", "device_id": dev["id"], "channel": "valve1"},
		http.StatusUnprocessableEntity) // không phải đầu ra bơm
	pump := owner.do("POST", base+"/iot/pumps", map[string]any{"name": "Bơm giếng", "device_id": dev["id"], "channel": "pump1",
		"max_open_zones": 1, "max_run_min": 30}, http.StatusCreated)
	worker.do("POST", base+"/iot/pumps", map[string]any{"name": "X", "device_id": dev["id"], "channel": "pump1"}, http.StatusForbidden)
	owner.do("POST", base+"/iot/zones", map[string]any{"name": "Vùng 1", "orchard_id": a, "pump_id": pump["id"], "valve_channel": "valve1",
		"max_run_min": 45}, http.StatusUnprocessableEntity) // vượt giới hạn bơm 30 phút
	z1 := owner.do("POST", base+"/iot/zones", map[string]any{"name": "Vùng tưới 1", "orchard_id": a, "block_ids": []string{blk},
		"pump_id": pump["id"], "valve_channel": "valve1", "max_run_min": 15, "daily_max_min": 20, "daily_max_starts": 3,
		"sensor_ids": []string{sensorID}}, http.StatusCreated)
	z2 := owner.do("POST", base+"/iot/zones", map[string]any{"name": "Vùng tưới 2", "orchard_id": a, "pump_id": pump["id"],
		"valve_channel": "valve2"}, http.StatusCreated)
	e := owner.do("POST", base+"/iot/zones", map[string]any{"name": "Trùng van", "orchard_id": a, "pump_id": pump["id"],
		"valve_channel": "valve1"}, http.StatusConflict)
	if errCode(e) != "OUTPUT_IN_USE" {
		t.Fatalf("duplicate valve: %v", e)
	}
	z1ID, z2ID := z1["id"].(string), z2["id"].(string)
	if z1["can_start"] != true || len(z1["block_ids"].([]any)) != 1 || len(z1["sensor_ids"].([]any)) != 1 {
		t.Fatalf("zone 1: %v", z1)
	}

	// Quyền: công nhân chưa được cấp thì không bật được; chủ cấp rồi thì được.
	e = worker.do("POST", base+"/iot/zones/"+z1ID+"/start", nil, http.StatusForbidden)
	if errCode(e) != "NO_IRRIGATION_PERMISSION" {
		t.Fatalf("worker start: %v", e)
	}
	if worker.do("GET", base+"/iot/zones", nil, http.StatusOK)["can_control"] != false {
		t.Fatal("worker without permission must get can_control=false")
	}
	members := owner.do("GET", base+"/members", nil, http.StatusOK)["members"].([]any)
	workerMember := find(t, members, "role", "WORKER")
	owner.do("PUT", base+"/members/"+workerMember["id"].(string)+"/irrigation", map[string]any{"allowed": true}, http.StatusOK)
	if worker.do("GET", base+"/iot/zones", nil, http.StatusOK)["can_control"] != true {
		t.Fatal("worker with permission must get can_control=true")
	}

	// Tủ điện ở chế độ Tay: từ chối, không gửi lệnh.
	state("MANUAL", false, nil)
	if errCode(worker.do("POST", base+"/iot/zones/"+z1ID+"/start", nil, http.StatusConflict)) != "PANEL_NOT_AUTO" {
		t.Fatal("expected PANEL_NOT_AUTO")
	}
	state("AUTO", true, nil)
	if errCode(worker.do("POST", base+"/iot/zones/"+z1ID+"/start", nil, http.StatusConflict)) != "ESTOP_ACTIVE" {
		t.Fatal("expected ESTOP_ACTIVE")
	}
	state("AUTO", false, nil)
	worker.do("POST", base+"/iot/zones/"+z1ID+"/start", map[string]any{"duration_min": 16}, http.StatusUnprocessableEntity)
	if len(pub.msgs) != 0 {
		t.Fatalf("no command should be published yet: %v", pub.msgs)
	}

	// Bật vùng 1 (10 phút): lệnh chờ xác nhận, chưa phải "đang tưới".
	cmd := worker.do("POST", base+"/iot/zones/"+z1ID+"/start", map[string]any{"duration_min": 10}, http.StatusAccepted)
	m := pub.last()
	if m["_topic"] != "af/v1/"+d.Serial+"/cmd" || m["action"] != "START" || m["valve"] != "valve1" || m["pump"] != "pump1" ||
		m["duration_sec"].(float64) != 600 || m["ttl_sec"].(float64) != 30 || cmd["status"] != "PENDING" {
		t.Fatalf("start command: %v / %v", m, cmd)
	}
	zone := owner.do("GET", base+"/iot/zones/"+z1ID, nil, http.StatusOK)["zone"].(map[string]any)
	if zone["running"] != nil || zone["pending_command"] == nil || zone["can_start"] != false {
		t.Fatalf("zone should be pending, not running: %v", zone)
	}
	// Khóa liên động: bơm chỉ cấp cho 1 vùng cùng lúc, kể cả khi lệnh trước còn chờ xác nhận.
	e = owner.do("POST", base+"/iot/zones/"+z2ID+"/start", nil, http.StatusConflict)
	if errCode(e) != "INTERLOCK" {
		t.Fatalf("expected interlock: %v", e)
	}

	// Thiết bị xác nhận → bắt đầu nhật ký tưới.
	if err := in.HandleAck(ctx, d.Serial, jsonBody(map[string]any{"cmd_id": cmd["id"], "result": "ACCEPTED"})); err != nil {
		t.Fatal(err)
	}
	state("AUTO", false, map[string]bool{"pump1": true, "valve1": true, "valve2": false})
	got := owner.do("GET", base+"/iot/commands/"+cmd["id"].(string), nil, http.StatusOK)
	if got["status"] != "ACCEPTED" {
		t.Fatalf("command status: %v", got)
	}
	zone = owner.do("GET", base+"/iot/zones/"+z1ID, nil, http.StatusOK)["zone"].(map[string]any)
	if zone["running"] == nil || zone["valve_open"] != true || zone["pump_on"] != true || zone["starts_today"].(float64) != 1 {
		t.Fatalf("zone should be running: %v", zone)
	}
	if errCode(owner.do("POST", base+"/iot/zones/"+z1ID+"/start", nil, http.StatusConflict)) != "ZONE_RUNNING" {
		t.Fatal("expected ZONE_RUNNING")
	}

	// Dừng tưới: gửi STOP, thiết bị báo kết thúc kèm lượng nước.
	stop := owner.do("POST", base+"/iot/zones/"+z1ID+"/stop", nil, http.StatusAccepted)
	if m := pub.last(); m["action"] != "STOP" || m["valve"] != "valve1" {
		t.Fatalf("stop command: %v", m)
	}
	if err := in.HandleEvent(ctx, d.Serial, jsonBody(map[string]any{"type": "RUN_END", "valve": "valve1", "duration_sec": 600,
		"liters": 320, "reason": "STOPPED"})); err != nil {
		t.Fatal(err)
	}
	_ = in.HandleAck(ctx, d.Serial, jsonBody(map[string]any{"cmd_id": stop["id"], "result": "ACCEPTED"}))
	detail := owner.do("GET", base+"/iot/zones/"+z1ID, nil, http.StatusOK)
	runs := detail["runs"].([]any)
	run := runs[0].(map[string]any)
	if len(runs) != 1 || run["actual_sec"].(float64) != 600 || run["liters"] != "320" || run["end_reason"] != "STOPPED" ||
		run["started_by"] != "Chủ vườn" || run["source"] != "MANUAL" {
		t.Fatalf("run log: %v", runs)
	}
	// Giới hạn ngày: đã dùng 10/20 phút → còn 10 phút; xin 15 phút bị từ chối.
	state("AUTO", false, map[string]bool{"pump1": false, "valve1": false})
	e = owner.do("POST", base+"/iot/zones/"+z1ID+"/start", map[string]any{"duration_min": 15}, http.StatusConflict)
	if errCode(e) != "DAILY_LIMIT" || !strings.Contains(e["error"].(map[string]any)["message"].(string), "10 phút") {
		t.Fatalf("expected daily limit: %v", e)
	}

	// Thiết bị từ chối lệnh (ví dụ chạy khô).
	cmd = owner.do("POST", base+"/iot/zones/"+z2ID+"/start", map[string]any{"duration_min": 5}, http.StatusAccepted)
	_ = in.HandleAck(ctx, d.Serial, jsonBody(map[string]any{"cmd_id": cmd["id"], "result": "REJECTED", "reason": "DRY_RUN"}))
	got = owner.do("GET", base+"/iot/commands/"+cmd["id"].(string), nil, http.StatusOK)
	if got["status"] != "REJECTED" || got["reason"] != "DRY_RUN" {
		t.Fatalf("rejected command: %v", got)
	}
	// Lệnh không được xác nhận trong TTL thì hết hạn, không bao giờ được thực hiện muộn.
	cmd = owner.do("POST", base+"/iot/zones/"+z2ID+"/start", map[string]any{"duration_min": 5}, http.StatusAccepted)
	if _, err := db.Exec(ctx, `UPDATE irrigation_commands SET created_at=now()-interval '1 minute' WHERE id=$1`, cmd["id"]); err != nil {
		t.Fatal(err)
	}
	if got := owner.do("GET", base+"/iot/commands/"+cmd["id"].(string), nil, http.StatusOK); got["status"] != "EXPIRED" {
		t.Fatalf("expected EXPIRED: %v", got)
	}

	// Tưới bật tại tủ (công tắc Tay) vẫn vào nhật ký; trạng thái van đóng thì nhật ký được đóng theo.
	_ = in.HandleEvent(ctx, d.Serial, jsonBody(map[string]any{"type": "RUN_START", "valve": "valve2"}))
	state("MANUAL", false, map[string]bool{"pump1": false, "valve2": false})
	runs = owner.do("GET", base+"/iot/runs?zone_id="+z2ID, nil, http.StatusOK)["items"].([]any)
	if len(runs) != 1 || runs[0].(map[string]any)["source"] != "LOCAL" || runs[0].(map[string]any)["end_reason"] != "STATE_SYNC" {
		t.Fatalf("local run: %v", runs)
	}

	// Broker mất kết nối: lệnh bị từ chối ngay, không xếp hàng chờ.
	state("AUTO", false, nil)
	pub.fail = true
	if errCode(owner.do("POST", base+"/iot/zones/"+z2ID+"/start", nil, http.StatusServiceUnavailable)) != "IOT_UNAVAILABLE" {
		t.Fatal("expected IOT_UNAVAILABLE")
	}
	pub.fail = false
	owner.do("POST", base+"/iot/irrigation/stop-all", nil, http.StatusAccepted)
	if m := pub.last(); m["action"] != "STOP_ALL" {
		t.Fatalf("stop all: %v", m)
	}

	// Người xem không bao giờ được cấp quyền điều khiển.
	owner.do("PUT", base+"/members/"+workerMember["id"].(string)+"/role", map[string]any{"role": "VIEWER"}, http.StatusOK)
	members = owner.do("GET", base+"/members", nil, http.StatusOK)["members"].([]any)
	if find(t, members, "role", "VIEWER")["can_control_irrigation"] != false {
		t.Fatal("viewer must lose irrigation permission")
	}
	owner.do("PUT", base+"/members/"+workerMember["id"].(string)+"/irrigation", map[string]any{"allowed": true}, http.StatusUnprocessableEntity)

	// Không xóa được bơm còn vùng tưới; xóa vùng rồi xóa bơm.
	owner.do("POST", base+"/iot/pumps/"+pump["id"].(string)+"/delete", nil, http.StatusConflict)
	owner.do("POST", base+"/iot/zones/"+z1ID+"/delete", nil, http.StatusNoContent)
	owner.do("POST", base+"/iot/zones/"+z2ID+"/delete", nil, http.StatusNoContent)
	owner.do("POST", base+"/iot/pumps/"+pump["id"].(string)+"/delete", nil, http.StatusNoContent)
}

// TestIoTLiveWebSocket: số đo mới đến → kết nối WebSocket của trang trại nhận sự kiện.
func TestIoTLiveWebSocket(t *testing.T) {
	h, db := setupWith(t, nil)
	ctx := context.Background()
	owner, _ := register(t, h, "0912000703")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại live"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	devs, _ := iot.Provision(ctx, db, 1, "")
	owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": devs[0].Serial, "claim_code": devs[0].ClaimCode}, http.StatusCreated)

	srv := httptest.NewServer(h)
	defer srv.Close()
	url := "ws" + strings.TrimPrefix(srv.URL, "http") + base + "/iot/live"
	if _, resp, err := websocket.DefaultDialer.Dial(url, nil); err == nil || resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("live without token must be 401, got %v", resp)
	}
	ws, _, err := websocket.DefaultDialer.Dial(url, http.Header{"Authorization": {"Bearer " + owner.token}})
	if err != nil {
		t.Fatal(err)
	}
	defer ws.Close()
	_ = ws.SetReadDeadline(time.Now().Add(10 * time.Second))
	if _, msg, err := ws.ReadMessage(); err != nil || !strings.Contains(string(msg), "hello") {
		t.Fatalf("hello: %s %v", msg, err)
	}
	time.Sleep(300 * time.Millisecond) // chờ bộ lắng nghe LISTEN sẵn sàng
	if err := iot.NewIngestor(db).HandleStatus(ctx, devs[0].Serial, jsonBody(map[string]any{"online": true})); err != nil {
		t.Fatal(err)
	}
	_, msg, err := ws.ReadMessage()
	if err != nil || string(msg) != `{"kind":"state"}` {
		t.Fatalf("expected state event, got %s %v", msg, err)
	}
}
