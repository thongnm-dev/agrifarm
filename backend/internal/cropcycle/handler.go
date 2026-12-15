package cropcycle

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/orchards/:orchardId/crop-cycles", h.list)
	g.POST("/orchards/:orchardId/crop-cycles", h.create)
	g.GET("/crop-cycles/:cycleId", h.get)
	g.PUT("/crop-cycles/:cycleId", h.update)
	g.POST("/crop-cycles/:cycleId/close", h.close)
	g.POST("/crop-cycles/:cycleId/stages", h.addStage)
}

func id(c *gin.Context, name string) (uuid.UUID, bool) {
	v, err := uuid.Parse(c.Param(name))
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
	oid, ok := id(c, "orchardId")
	if !ok {
		return
	}
	items, err := h.svc.ListForOrchard(c, m.FarmID, oid)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) create(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	oid, ok := id(c, "orchardId")
	if !ok {
		return
	}
	var in CycleInput
	if !httpx.Bind(c, &in) {
		return
	}
	cc, err := h.svc.Create(c, m.FarmID, oid, in)
	respond(c, http.StatusCreated, cc, err)
}

func (h *Handler) get(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	cid, ok := id(c, "cycleId")
	if !ok {
		return
	}
	cc, err := h.svc.Get(c, m.FarmID, cid)
	respond(c, http.StatusOK, cc, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	cid, ok := id(c, "cycleId")
	if !ok {
		return
	}
	var in CycleInput
	if !httpx.Bind(c, &in) {
		return
	}
	cc, err := h.svc.Update(c, m.FarmID, cid, in)
	respond(c, http.StatusOK, cc, err)
}

// close: chỉ chủ vườn được chốt mùa vụ (WF-06).
func (h *Handler) close(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	cid, ok := id(c, "cycleId")
	if !ok {
		return
	}
	var in CloseInput
	if !httpx.Bind(c, &in) {
		return
	}
	cc, err := h.svc.Close(c, m.FarmID, cid, in)
	respond(c, http.StatusOK, cc, err)
}

func (h *Handler) addStage(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	cid, ok := id(c, "cycleId")
	if !ok {
		return
	}
	var in StageInput
	if !httpx.Bind(c, &in) {
		return
	}
	st, err := h.svc.AddStage(c, m.FarmID, cid, in)
	respond(c, http.StatusCreated, st, err)
}
