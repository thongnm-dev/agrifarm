package task

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

// Register gắn route dưới /farms/:farmId.
// Tạo, sửa, hủy việc: quản lý trở lên. Đánh dấu xong: ai ghi được nhật ký (công nhân chỉ việc của mình hoặc chưa giao).
func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/tasks", h.list)
	g.POST("/tasks", h.create)
	g.GET("/tasks/:taskId", h.get)
	g.PUT("/tasks/:taskId", h.update)
	g.POST("/tasks/:taskId/complete", h.complete)
	g.POST("/tasks/:taskId/cancel", h.cancel)
}

func param(c *gin.Context) (uuid.UUID, bool) {
	v, err := uuid.Parse(c.Param("taskId"))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return v, true
}

func respond(c *gin.Context, status int, v any, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(status, v)
}

func (h *Handler) list(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	f := ListFilter{Status: c.Query("status"), From: c.Query("from"), To: c.Query("to")}
	switch f.Status {
	case "", StatusOpen, StatusDone, StatusCancelled:
	default:
		httpx.Abort(c, httpx.Validation("Trạng thái không hợp lệ", map[string]string{"status": "invalid"}))
		return
	}
	for _, d := range []string{f.From, f.To} {
		if d != "" && !dbutil.ValidDate(d) {
			httpx.Abort(c, httpx.Validation("Ngày không hợp lệ", map[string]string{"from": "invalid_date"}))
			return
		}
	}
	if v := c.Query("orchard_id"); v != "" {
		id, err := uuid.Parse(v)
		if err != nil {
			httpx.Abort(c, httpx.Validation("Vườn không hợp lệ", map[string]string{"orchard_id": "invalid"}))
			return
		}
		f.OrchardID = &id
	}
	items, err := h.svc.List(c, m.FarmID, f)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) get(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c)
	if !ok {
		return
	}
	t, err := h.svc.Get(c, m.FarmID, id)
	respond(c, http.StatusOK, t, err)
}

func (h *Handler) create(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in Input
	if !httpx.Bind(c, &in) {
		return
	}
	t, err := h.svc.Create(c, m.FarmID, m.UserID, in)
	respond(c, http.StatusCreated, t, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c)
	if !ok {
		return
	}
	var in Input
	if !httpx.Bind(c, &in) {
		return
	}
	t, err := h.svc.Update(c, m.FarmID, id, in)
	respond(c, http.StatusOK, t, err)
}

func (h *Handler) complete(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermWriteDraft)
	if !ok {
		return
	}
	id, ok := param(c)
	if !ok {
		return
	}
	var in CompleteInput
	if c.Request.ContentLength > 0 && !httpx.Bind(c, &in) {
		return
	}
	t, err := h.svc.Complete(c, m.FarmID, m.UserID, !m.Role.Can(farm.PermConfirm), id, in)
	respond(c, http.StatusOK, t, err)
}

func (h *Handler) cancel(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c)
	if !ok {
		return
	}
	t, err := h.svc.Cancel(c, m.FarmID, id)
	respond(c, http.StatusOK, t, err)
}
