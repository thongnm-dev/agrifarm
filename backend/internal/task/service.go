// Package task quản lý việc cần làm và nhắc việc (Phase 2): "Công việc sắp tới" trên Tổng quan,
// "Nhắc nhở hôm nay" ở danh sách vườn, "Ghi nhận" từ việc mở form hoạt động đúng loại.
package task

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const (
	StatusOpen      = "OPEN"
	StatusDone      = "DONE"
	StatusCancelled = "CANCELLED"
)

var (
	ErrNotOpen = httpx.Conflict("TASK_NOT_OPEN", "Việc này đã xong hoặc đã hủy")
	// ErrNotAssignee: công nhân chỉ đánh dấu xong việc giao cho mình hoặc việc chưa giao cho ai.
	ErrNotAssignee = httpx.NewError(http.StatusForbidden, "TASK_NOT_ASSIGNED",
		"Việc này đã giao cho người khác")
)

type Task struct {
	ID               uuid.UUID  `json:"id"`
	FarmID           uuid.UUID  `json:"farm_id"`
	OrchardID        *uuid.UUID `json:"orchard_id"`
	OrchardName      *string    `json:"orchard_name"`
	Title            string     `json:"title"`
	ActivityTypeCode *string    `json:"activity_type_code"`
	ActivityTypeName *string    `json:"activity_type_name"`
	DueOn            string     `json:"due_on"`
	DueTime          *string    `json:"due_time"` // "HH:MM" giờ địa phương
	RepeatDays       *int       `json:"repeat_days"`
	AssigneeID       *uuid.UUID `json:"assignee_id"`
	AssigneeName     *string    `json:"assignee_name"`
	Notes            *string    `json:"notes"`
	Status           string     `json:"status"`
	DoneAt           *time.Time `json:"done_at"`
	DoneByName       *string    `json:"done_by_name"`
	ActivityID       *uuid.UUID `json:"activity_id"`
	NextTaskID       *uuid.UUID `json:"next_task_id"`
	Version          int64      `json:"version"`
	CreatedAt        time.Time  `json:"created_at"`
	UpdatedAt        time.Time  `json:"updated_at"`
}

type Input struct {
	ID               *uuid.UUID `json:"id"`
	OrchardID        *uuid.UUID `json:"orchard_id"`
	Title            string     `json:"title"`
	ActivityTypeCode *string    `json:"activity_type_code"`
	DueOn            string     `json:"due_on"`
	DueTime          *string    `json:"due_time"`
	RepeatDays       *int       `json:"repeat_days"`
	AssigneeID       *uuid.UUID `json:"assignee_id"`
	Notes            *string    `json:"notes"`
	Version          int64      `json:"version"`
}

type CompleteInput struct {
	ActivityID *uuid.UUID `json:"activity_id"`
}

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

const selectSQL = `SELECT t.id, t.farm_id, t.orchard_id, o.name, t.title, t.activity_type_code, at.name,
	t.due_on::text, to_char(t.due_time, 'HH24:MI'), t.repeat_days, t.assignee_id, ua.full_name, t.notes, t.status,
	t.done_at, ud.full_name, t.activity_id, t.next_task_id, t.version, t.created_at, t.updated_at
FROM farm_tasks t
LEFT JOIN orchards o ON o.id = t.orchard_id
LEFT JOIN activity_types at ON at.farm_id = t.farm_id AND at.code = t.activity_type_code AND at.deleted_at IS NULL
LEFT JOIN users ua ON ua.id = t.assignee_id
LEFT JOIN users ud ON ud.id = t.done_by
`

func scan(r pgx.Row) (*Task, error) {
	var t Task
	err := r.Scan(&t.ID, &t.FarmID, &t.OrchardID, &t.OrchardName, &t.Title, &t.ActivityTypeCode, &t.ActivityTypeName,
		&t.DueOn, &t.DueTime, &t.RepeatDays, &t.AssigneeID, &t.AssigneeName, &t.Notes, &t.Status,
		&t.DoneAt, &t.DoneByName, &t.ActivityID, &t.NextTaskID, &t.Version, &t.CreatedAt, &t.UpdatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	return &t, err
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*Task, error) {
	return scan(s.db.QueryRow(ctx, selectSQL+`WHERE t.farm_id=$1 AND t.id=$2 AND t.deleted_at IS NULL`, farmID, id))
}

type ListFilter struct {
	Status    string
	From, To  string
	OrchardID *uuid.UUID
	Limit     int
}

func (s *Service) List(ctx context.Context, farmID uuid.UUID, f ListFilter) ([]Task, error) {
	if f.Limit <= 0 || f.Limit > 500 {
		f.Limit = 200
	}
	order := `t.due_on, t.due_time NULLS LAST, t.created_at`
	if f.Status == StatusDone || f.Status == StatusCancelled {
		order = `t.due_on DESC, t.done_at DESC NULLS LAST`
	}
	rows, err := s.db.Query(ctx, selectSQL+`WHERE t.farm_id=$1 AND t.deleted_at IS NULL
  AND ($2 = '' OR t.status = $2)
  AND ($3 = '' OR t.due_on >= $3::date)
  AND ($4 = '' OR t.due_on <= $4::date)
  AND ($5::uuid IS NULL OR t.orchard_id = $5)
ORDER BY `+order+` LIMIT $6`, farmID, f.Status, f.From, f.To, f.OrchardID, f.Limit)
	if err != nil {
		return nil, err
	}
	out := []Task{}
	for rows.Next() {
		t, err := scan(rows)
		if err != nil {
			rows.Close()
			return nil, err
		}
		out = append(out, *t)
	}
	return out, rows.Err()
}

func (in *Input) validate(ctx context.Context, q dbutil.Queryer, farmID uuid.UUID) error {
	in.Title = strings.TrimSpace(in.Title)
	in.ActivityTypeCode = dbutil.NZ(in.ActivityTypeCode)
	in.Notes = dbutil.NZ(in.Notes)
	in.DueTime = dbutil.NZ(in.DueTime)
	errs := map[string]string{}
	if in.Title == "" {
		errs["title"] = "required"
	} else if len([]rune(in.Title)) > 200 {
		errs["title"] = "too_long"
	}
	if !dbutil.ValidDate(in.DueOn) {
		errs["due_on"] = "invalid_date"
	}
	if in.DueTime != nil {
		if _, err := time.Parse("15:04", *in.DueTime); err != nil {
			errs["due_time"] = "invalid_time"
		}
	}
	if in.RepeatDays != nil && (*in.RepeatDays < 1 || *in.RepeatDays > 365) {
		errs["repeat_days"] = "range_1_365"
	}
	if len(errs) > 0 {
		return httpx.Validation("Thông tin việc chưa hợp lệ", errs)
	}
	if in.OrchardID != nil {
		if err := dbutil.EnsureInFarm(ctx, q, "orchards", farmID, *in.OrchardID, "orchard_id"); err != nil {
			return err
		}
	}
	if in.ActivityTypeCode != nil {
		var ok bool
		if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM activity_types WHERE farm_id=$1 AND code=$2 AND deleted_at IS NULL)`,
			farmID, *in.ActivityTypeCode).Scan(&ok); err != nil {
			return err
		}
		if !ok {
			return httpx.Validation("Loại hoạt động không có trong danh mục", map[string]string{"activity_type_code": "not_found"})
		}
	}
	if in.AssigneeID != nil {
		var ok bool
		if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM farm_members WHERE farm_id=$1 AND user_id=$2
			AND deleted_at IS NULL AND role <> 'VIEWER')`, farmID, *in.AssigneeID).Scan(&ok); err != nil {
			return err
		}
		if !ok {
			return httpx.Validation("Người được giao phải là thành viên làm việc của trang trại",
				map[string]string{"assignee_id": "not_member"})
		}
	}
	return nil
}

func (s *Service) Create(ctx context.Context, farmID, userID uuid.UUID, in Input) (*Task, error) {
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
		existed, err := dbutil.ClaimID(ctx, s.db, "farm_tasks", farmID, id)
		if err != nil {
			return nil, err
		}
		if existed {
			return s.Get(ctx, farmID, id)
		}
	}
	if err := in.validate(ctx, s.db, farmID); err != nil {
		return nil, err
	}
	_, err := s.db.Exec(ctx, `INSERT INTO farm_tasks (id, farm_id, orchard_id, title, activity_type_code, due_on, due_time,
	repeat_days, assignee_id, notes, created_by) VALUES ($1,$2,$3,$4,$5,$6::date,$7::time,$8,$9,$10,$11)`,
		id, farmID, in.OrchardID, in.Title, in.ActivityTypeCode, in.DueOn, in.DueTime, in.RepeatDays, in.AssigneeID,
		in.Notes, userID)
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// Update sửa việc đang mở; so khớp version (ADR-016).
func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in Input) (*Task, error) {
	if err := in.validate(ctx, s.db, farmID); err != nil {
		return nil, err
	}
	cur, err := s.Get(ctx, farmID, id)
	if err != nil {
		return nil, err
	}
	if cur.Status != StatusOpen {
		return nil, ErrNotOpen
	}
	tag, err := s.db.Exec(ctx, `UPDATE farm_tasks SET orchard_id=$4, title=$5, activity_type_code=$6, due_on=$7::date,
	due_time=$8::time, repeat_days=$9, assignee_id=$10, notes=$11
WHERE farm_id=$1 AND id=$2 AND version=$3 AND status='OPEN' AND deleted_at IS NULL`,
		farmID, id, in.Version, in.OrchardID, in.Title, in.ActivityTypeCode, in.DueOn, in.DueTime, in.RepeatDays,
		in.AssigneeID, in.Notes)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		return nil, dbutil.ErrVersion
	}
	return s.Get(ctx, farmID, id)
}

// nextID là id của việc lặp lại kế tiếp, suy ra từ id việc hiện tại để gửi lại thao tác "xong" không tạo trùng.
func nextID(id uuid.UUID) uuid.UUID { return uuid.NewSHA1(id, []byte("next")) }

// Complete đánh dấu việc đã xong, gắn hoạt động đã ghi nhận (nếu có).
// Việc lặp lại sinh việc mới hạn = ngày hoàn thành + repeat_days, cùng giờ, vườn, người làm.
// Gọi lại khi việc đã xong trả về bản hiện tại (thao tác đồng bộ có thể gửi lại).
func (s *Service) Complete(ctx context.Context, farmID, userID uuid.UUID, workerOnly bool, id uuid.UUID, in CompleteInput) (*Task, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var assignee *uuid.UUID
		var repeat *int
		err := tx.QueryRow(ctx, `SELECT status, assignee_id, repeat_days FROM farm_tasks
WHERE farm_id=$1 AND id=$2 AND deleted_at IS NULL FOR UPDATE`, farmID, id).Scan(&status, &assignee, &repeat)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status == StatusDone {
			return nil
		}
		if status != StatusOpen {
			return ErrNotOpen
		}
		if workerOnly && assignee != nil && *assignee != userID {
			return ErrNotAssignee
		}
		act := in.ActivityID
		if act != nil {
			// Hoạt động có thể đã bị từ chối khi đồng bộ: vẫn đánh dấu xong, chỉ bỏ liên kết.
			if dbutil.EnsureInFarm(ctx, tx, "farm_activities", farmID, *act, "activity_id") != nil {
				act = nil
			}
		}
		var next *uuid.UUID
		if repeat != nil {
			n := nextID(id)
			next = &n
			if _, err := tx.Exec(ctx, `INSERT INTO farm_tasks (id, farm_id, orchard_id, title, activity_type_code, due_on,
	due_time, repeat_days, assignee_id, notes, created_by)
SELECT $3, farm_id, orchard_id, title, activity_type_code, $4::date + repeat_days, due_time, repeat_days, assignee_id,
	notes, $5
FROM farm_tasks WHERE farm_id=$1 AND id=$2
ON CONFLICT (id) DO NOTHING`, farmID, id, n, dbutil.Today(s.now()), userID); err != nil {
				return err
			}
		}
		_, err = tx.Exec(ctx, `UPDATE farm_tasks SET status='DONE', done_at=now(), done_by=$3, activity_id=$4, next_task_id=$5
WHERE farm_id=$1 AND id=$2`, farmID, id, userID, act, next)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// Cancel hủy việc đang mở (dừng luôn chuỗi lặp lại). Hủy lại việc đã hủy không báo lỗi.
func (s *Service) Cancel(ctx context.Context, farmID, id uuid.UUID) (*Task, error) {
	cur, err := s.Get(ctx, farmID, id)
	if err != nil {
		return nil, err
	}
	switch cur.Status {
	case StatusCancelled:
		return cur, nil
	case StatusDone:
		return nil, ErrNotOpen
	}
	if _, err := s.db.Exec(ctx, `UPDATE farm_tasks SET status='CANCELLED' WHERE farm_id=$1 AND id=$2 AND status='OPEN'`,
		farmID, id); err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}
