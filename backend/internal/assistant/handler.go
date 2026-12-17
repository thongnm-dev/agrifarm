package assistant

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

// Trợ lý xem số tiền nên cần quyền xem tài chính; bật/tắt và chọn nhà cung cấp (đồng ý gửi dữ liệu) chỉ chủ trang trại.
func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/assistant", h.status)
	g.PUT("/assistant/settings", h.settings)
	g.GET("/assistant/checks", h.checks)
	g.POST("/assistant/ask", h.ask)
	g.GET("/assistant/history", h.history)
}

func respond(c *gin.Context, v any, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, v)
}

func (h *Handler) status(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	st, err := h.svc.Status(c, m.FarmID)
	respond(c, st, err)
}

func (h *Handler) settings(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	var in struct {
		Enabled  *bool  `json:"enabled"`
		Provider string `json:"provider"`
	}
	if !httpx.Bind(c, &in) {
		return
	}
	if in.Enabled == nil {
		httpx.Abort(c, httpx.Validation("Thiếu enabled", map[string]string{"enabled": "required"}))
		return
	}
	st, err := h.svc.SetEnabled(c, m.FarmID, m.UserID, *in.Enabled, in.Provider)
	respond(c, st, err)
}

func (h *Handler) checks(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	var orchard *uuid.UUID
	if v := c.Query("orchard_id"); v != "" {
		id, err := uuid.Parse(v)
		if err != nil {
			httpx.Abort(c, httpx.Validation("orchard_id không hợp lệ", map[string]string{"orchard_id": "invalid"}))
			return
		}
		orchard = &id
	}
	items, err := h.svc.Checks(c, m.FarmID, orchard)
	respond(c, gin.H{"items": items}, err)
}

func (h *Handler) ask(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	var in AskInput
	if !httpx.Bind(c, &in) {
		return
	}
	conv, err := h.svc.Ask(c, m.FarmID, m.UserID, in)
	respond(c, conv, err)
}

func (h *Handler) history(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	items, err := h.svc.History(c, m.FarmID)
	respond(c, gin.H{"items": items}, err)
}
