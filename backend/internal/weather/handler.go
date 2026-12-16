package weather

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

// Register gắn route dưới /farms/:farmId.
func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/weather/overview", h.overview)
	g.GET("/weather/orchards/:orchardId", h.orchard)
	g.GET("/weather/advisory-rule", h.getRule)
	g.PUT("/weather/advisory-rule", h.saveRule)
}

func respond(c *gin.Context, v any, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, v)
}

func (h *Handler) overview(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	v, err := h.svc.Overview(c, m.FarmID)
	respond(c, v, err)
}

func (h *Handler) orchard(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, err := uuid.Parse(c.Param("orchardId"))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return
	}
	v, err := h.svc.Orchard(c, m.FarmID, id)
	respond(c, v, err)
}

func (h *Handler) getRule(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	v, err := h.svc.GetRule(c, m.FarmID)
	respond(c, v, err)
}

func (h *Handler) saveRule(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in Rule
	if !httpx.Bind(c, &in) {
		return
	}
	v, err := h.svc.SaveRule(c, m.FarmID, m.UserID, in)
	respond(c, v, err)
}
