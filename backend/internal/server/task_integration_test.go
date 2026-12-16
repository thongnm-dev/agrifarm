package server

import (
	"net/http"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/syncapi"
)

func TestTasks(t *testing.T) {
	syncapi.SettleWindow = 0
	t.Cleanup(func() { syncapi.SettleWindow = 5e9 })
	h := setup(t)
	owner, _ := register(t, h, "0912000801")
	worker, wsess := register(t, h, "0912000802")
	worker2, _ := register(t, h, "0912000803")
	f := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại việc"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	inv := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000802", "role": "WORKER"}, http.StatusCreated)
	worker.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	inv2 := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000803", "role": "WORKER"}, http.StatusCreated)
	worker2.do("POST", "/api/v1/invitations/"+inv2["id"].(string)+"/accept", nil, http.StatusOK)
	workerID := wsess["user"].(map[string]any)["id"].(string)

	a := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	today := dbutil.Today(time.Now())
	tomorrow := time.Now().In(dbutil.VNLocation).AddDate(0, 0, 1).Format(time.DateOnly)

	// Kiểm tra dữ liệu.
	owner.do("POST", base+"/tasks", map[string]any{"title": " ", "due_on": "2026-13-01"}, http.StatusUnprocessableEntity)
	owner.do("POST", base+"/tasks", map[string]any{"title": "X", "due_on": today, "due_time": "25:00"}, http.StatusUnprocessableEntity)
	owner.do("POST", base+"/tasks", map[string]any{"title": "X", "due_on": today, "activity_type_code": "NOPE"}, http.StatusUnprocessableEntity)
	owner.do("POST", base+"/tasks", map[string]any{"title": "X", "due_on": today, "assignee_id": uuid.NewString()}, http.StatusUnprocessableEntity)
	worker.do("POST", base+"/tasks", map[string]any{"title": "X", "due_on": today}, http.StatusForbidden)

	sprayID := uuid.NewString()
	spray := owner.do("POST", base+"/tasks", map[string]any{"id": sprayID, "title": "Phun thuốc phòng bệnh", "orchard_id": a,
		"activity_type_code": "SPRAY", "due_on": today, "due_time": "16:00", "repeat_days": 14}, http.StatusCreated)
	if spray["orchard_name"] != "Vườn A" || spray["activity_type_name"] == nil || spray["due_time"] != "16:00" {
		t.Fatalf("unexpected task %v", spray)
	}
	// Gửi lại thao tác tạo: trả bản đã có.
	again := owner.do("POST", base+"/tasks", map[string]any{"id": sprayID, "title": "Khác", "due_on": today}, http.StatusCreated)
	expect(t, "idempotent create", again["title"], "Phun thuốc phòng bệnh")
	other := owner.do("POST", base+"/tasks", map[string]any{"title": "Bón phân nuôi trái", "due_on": tomorrow,
		"assignee_id": workerID}, http.StatusCreated)
	otherID := other["id"].(string)
	expect(t, "assignee name", other["assignee_name"], "Chủ vườn")

	open := owner.do("GET", base+"/tasks?status=OPEN", nil, http.StatusOK)["items"].([]any)
	if len(open) != 2 || open[0].(map[string]any)["id"] != sprayID {
		t.Fatalf("open tasks ordered by due: %v", open)
	}
	if n := len(worker.do("GET", base+"/tasks?orchard_id="+a, nil, http.StatusOK)["items"].([]any)); n != 1 {
		t.Fatalf("orchard filter: %d", n)
	}

	// Sửa có kiểm tra version.
	owner.do("PUT", base+"/tasks/"+otherID, map[string]any{"title": "Bón phân", "due_on": tomorrow, "version": 1}, http.StatusConflict)
	upd := owner.do("PUT", base+"/tasks/"+otherID, map[string]any{"title": "Bón phân", "due_on": tomorrow, "assignee_id": workerID,
		"version": other["version"]}, http.StatusOK)
	expect(t, "updated", upd["title"], "Bón phân")

	// Công nhân khác không đánh dấu xong việc đã giao cho người khác.
	worker2.do("POST", base+"/tasks/"+otherID+"/complete", nil, http.StatusForbidden)
	done := worker.do("POST", base+"/tasks/"+otherID+"/complete", nil, http.StatusOK)
	expect(t, "done", done["status"], "DONE")
	if done["next_task_id"] != nil {
		t.Fatalf("non-repeating task must not spawn: %v", done)
	}
	owner.do("PUT", base+"/tasks/"+otherID, map[string]any{"title": "Y", "due_on": today, "version": done["version"]}, http.StatusConflict)
	owner.do("POST", base+"/tasks/"+otherID+"/cancel", nil, http.StatusConflict)

	// Ghi nhận từ việc qua đồng bộ: tạo hoạt động rồi đánh dấu xong cùng một lần đẩy.
	cat := owner.do("GET", base+"/catalog", nil, http.StatusOK)
	sprayType := find(t, cat["activity_types"].([]any), "code", "SPRAY")["id"].(string)
	actID := uuid.NewString()
	res := worker.do("POST", base+"/sync/push", map[string]any{"schema_version": syncapi.MinSchemaVersion, "ops": []any{
		map[string]any{"op_id": uuid.NewString(), "method": "POST", "path": "/activities", "body": map[string]any{
			"id": actID, "activity_type_id": sprayType, "performed_on": today, "targets": []any{map[string]any{"orchard_id": a}}}},
		map[string]any{"op_id": uuid.NewString(), "method": "POST", "path": "/tasks/" + sprayID + "/complete",
			"body": map[string]any{"activity_id": actID}},
	}}, http.StatusOK)["results"].([]any)
	for _, r := range res {
		expect(t, "push applied", r.(map[string]any)["status"], "applied")
	}
	got := owner.do("GET", base+"/tasks/"+sprayID, nil, http.StatusOK)
	expect(t, "activity linked", got["activity_id"], actID)
	nextID, _ := got["next_task_id"].(string)
	if nextID == "" {
		t.Fatalf("repeating task should spawn next: %v", got)
	}
	next := owner.do("GET", base+"/tasks/"+nextID, nil, http.StatusOK)
	want := time.Now().In(dbutil.VNLocation).AddDate(0, 0, 14).Format(time.DateOnly)
	if next["due_on"] != want || next["status"] != "OPEN" || next["due_time"] != "16:00" || next["orchard_id"] != a {
		t.Fatalf("next occurrence %v, want due %s", next, want)
	}
	// Gửi lại "xong" không tạo việc trùng.
	worker.do("POST", base+"/tasks/"+sprayID+"/complete", nil, http.StatusOK)
	if n := len(owner.do("GET", base+"/tasks?status=OPEN", nil, http.StatusOK)["items"].([]any)); n != 1 {
		t.Fatalf("expected only the next occurrence open, got %d", n)
	}

	// Hủy việc lặp lại.
	c := owner.do("POST", base+"/tasks/"+nextID+"/cancel", nil, http.StatusOK)
	expect(t, "cancelled", c["status"], "CANCELLED")
	worker.do("POST", base+"/tasks/"+nextID+"/complete", nil, http.StatusConflict)

	// Kéo đồng bộ có các việc.
	pull := worker.do("GET", base+"/sync/pull?cursor=0&schema_version=3", nil, http.StatusOK)
	tasks := 0
	for _, ch := range pull["changes"].([]any) {
		if ch.(map[string]any)["type"] == "task" {
			tasks++
		}
	}
	if tasks != 3 {
		t.Fatalf("expected 3 task changes in pull, got %d", tasks)
	}
}
