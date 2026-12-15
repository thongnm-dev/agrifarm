package server

import (
	"net/http"
	"strconv"
	"testing"

	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/syncapi"
)

func TestSyncPushPull(t *testing.T) {
	h := setup(t)
	syncapi.SettleWindow = 0
	t.Cleanup(func() { syncapi.SettleWindow = 5e9 })
	c, _ := register(t, h, "0912000222")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)

	orchardID := uuid.NewString()
	blockID := uuid.NewString()
	op1, op2 := uuid.NewString(), uuid.NewString()
	push := func(ops ...map[string]any) []map[string]any {
		t.Helper()
		res := c.do("POST", base+"/sync/push", map[string]any{"schema_version": syncapi.MinSchemaVersion, "ops": ops}, http.StatusOK)
		var out []map[string]any
		for _, r := range res["results"].([]any) {
			out = append(out, r.(map[string]any))
		}
		return out
	}

	// Máy cũ bị từ chối.
	c.do("POST", base+"/sync/push", map[string]any{"schema_version": 1, "ops": []any{}}, http.StatusUpgradeRequired)

	// Hai thao tác offline theo thứ tự: tạo vườn rồi tạo khu vực trong vườn đó.
	res := push(
		map[string]any{"op_id": op1, "method": "POST", "path": "/orchards", "body": map[string]any{"id": orchardID, "name": "Vườn A", "area_ha": "2"}},
		map[string]any{"op_id": op2, "method": "POST", "path": "/orchards/" + orchardID + "/blocks",
			"body": map[string]any{"id": blockID, "name": "Khu 1", "tree_count": 100, "bearing_count": 80}},
	)
	expect(t, "op1", res[0]["status"], "applied")
	expect(t, "op2", res[1]["status"], "applied")
	version := int64(res[0]["row"].(map[string]any)["version"].(float64))

	// Gửi lại cùng op_id (mất phản hồi): không ghi lần hai.
	again := push(map[string]any{"op_id": op1, "method": "POST", "path": "/orchards", "body": map[string]any{"id": orchardID, "name": "Đổi tên"}})
	expect(t, "replay status", again[0]["status"], "applied")
	if again[0]["replayed"] != true {
		t.Fatalf("expected replayed result, got %v", again[0])
	}

	// Sửa có điều kiện: version đúng thì ghi; version cũ thì xung đột kèm bản trên server.
	cur := c.do("GET", base+"/orchards/"+orchardID, nil, http.StatusOK)
	v := int64(cur["version"].(float64))
	if v < version {
		t.Fatalf("version went backwards: %d < %d", v, version)
	}
	ok := push(map[string]any{"op_id": uuid.NewString(), "method": "PUT", "path": "/orchards/" + orchardID, "base_version": v,
		"body": map[string]any{"name": "Vườn A1", "area_ha": "2"}})
	expect(t, "update", ok[0]["status"], "applied")
	conflict := push(map[string]any{"op_id": uuid.NewString(), "method": "PUT", "path": "/orchards/" + orchardID, "base_version": v,
		"body": map[string]any{"name": "Vườn A2", "area_ha": "2"}})
	expect(t, "stale update", conflict[0]["status"], "conflict")
	expect(t, "server row in conflict", conflict[0]["row"].(map[string]any)["name"], "Vườn A1")

	// Dữ liệu sai bị từ chối; đường dẫn ngoài trang trại bị chặn.
	bad := push(
		map[string]any{"op_id": uuid.NewString(), "method": "POST", "path": "/orchards", "body": map[string]any{"name": ""}},
		map[string]any{"op_id": uuid.NewString(), "method": "POST", "path": "/../auth/login", "body": map[string]any{}},
		map[string]any{"op_id": uuid.NewString(), "method": "POST", "path": "/sync/push", "body": map[string]any{}},
	)
	for i, r := range bad {
		expect(t, "bad op "+strconv.Itoa(i), r["status"], "rejected")
	}

	// Kéo từ đầu: có danh mục, vườn, khu vực; con trỏ tiến và lần kéo sau không còn gì.
	pull := c.do("GET", base+"/sync/pull?cursor=0&schema_version=3", nil, http.StatusOK)
	types := map[string]map[string]any{}
	for _, ch := range pull["changes"].([]any) {
		m := ch.(map[string]any)
		types[m["type"].(string)] = m
	}
	for _, want := range []string{"catalog", "orchard", "orchard_block"} {
		if types[want] == nil {
			t.Fatalf("pull missing %s: %v", want, pull["changes"])
		}
	}
	expect(t, "pulled orchard", types["orchard"]["data"].(map[string]any)["name"], "Vườn A1")
	if types["orchard"]["data"].(map[string]any)["tree_count"].(float64) != 100 {
		t.Fatalf("orchard should carry block tree counts")
	}
	first := pull["changes"].([]any)[0].(map[string]any)
	expect(t, "catalog first", first["type"], "catalog")
	cursor := strconv.FormatInt(int64(pull["next_cursor"].(float64)), 10)
	empty := c.do("GET", base+"/sync/pull?cursor="+cursor, nil, http.StatusOK)
	if n := len(empty["changes"].([]any)); n != 0 {
		t.Fatalf("expected no changes after cursor, got %d", n)
	}

	// Thay đổi ở bản ghi con (số cây) làm vườn và khu vực xuất hiện lại.
	c.do("POST", base+"/orchards/"+orchardID+"/blocks/"+blockID+"/tree-counts",
		map[string]any{"effective_date": "2026-12-01", "tree_count": 95, "bearing_count": 80, "reason": "5 cây chết"}, http.StatusCreated)
	delta := c.do("GET", base+"/sync/pull?cursor="+cursor, nil, http.StatusOK)
	got := map[string]bool{}
	for _, ch := range delta["changes"].([]any) {
		got[ch.(map[string]any)["type"].(string)] = true
	}
	if !got["orchard"] || !got["orchard_block"] || len(got) != 2 {
		t.Fatalf("tree count change should resurface orchard and block only, got %v", got)
	}

	// Phân trang: limit=1 vẫn đi hết.
	seen, cur2 := 0, "0"
	for i := 0; i < 20; i++ {
		p := c.do("GET", base+"/sync/pull?limit=1&cursor="+cur2, nil, http.StatusOK)
		seen += len(p["changes"].([]any))
		cur2 = strconv.FormatInt(int64(p["next_cursor"].(float64)), 10)
		if p["has_more"] != true {
			break
		}
	}
	if seen < 3 {
		t.Fatalf("paged pull saw only %d changes", seen)
	}
}
