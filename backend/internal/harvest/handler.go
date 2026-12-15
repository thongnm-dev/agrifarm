package harvest

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/harvests", h.list)
	g.POST("/harvests", h.create)
	g.GET("/harvests/:harvestId", h.get)
	g.PUT("/harvests/:harvestId", h.update)
	g.POST("/harvests/:harvestId/confirm", h.confirm)
	g.POST("/harvests/:harvestId/cancel", h.cancel)
	g.GET("/orchards/:orchardId/phi-warnings", h.phi)
	g.GET("/crop-cycles/:cycleId/yield", h.yield)
}

func uuidParam(c *gin.Context, name string) (uuid.UUID, bool) {
	v, err := uuid.Parse(c.Param(name))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return v, true
}

func optUUID(c *gin.Context, key string) (*uuid.UUID, bool) {
	v := c.Query(key)
	if v == "" {
		return nil, true
	}
	id, err := uuid.Parse(v)
	if err != nil {
		httpx.Abort(c, httpx.Validation(key+" không hợp lệ", map[string]string{key: "invalid"}))
		return nil, false
	}
	return &id, true
}

func respond[T any](c *gin.Context, status int, v T, err error) {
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
	f := ListFilter{Status: c.Query("status"), Cursor: c.Query("cursor"), Unsold: c.Query("unsold") == "1"}
	if f.OrchardID, ok = optUUID(c, "orchard_id"); !ok {
		return
	}
	if f.CropCycleID, ok = optUUID(c, "crop_cycle_id"); !ok {
		return
	}
	f.Limit, _ = strconv.Atoi(c.Query("limit"))
	p, err := h.svc.List(c, m.FarmID, f)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) get(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "harvestId")
	if !ok {
		return
	}
	v, err := h.svc.Get(c, m.FarmID, id)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) create(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermWriteDraft)
	if !ok {
		return
	}
	var in Input
	if !httpx.Bind(c, &in) {
		return
	}
	if in.Confirm && !m.Role.Can(farm.PermConfirm) {
		httpx.Abort(c, httpx.ErrForbidden)
		return
	}
	v, err := h.svc.Save(c, m.FarmID, auth.UserID(c), in)
	respond(c, http.StatusCreated, v, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermWriteDraft)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "harvestId")
	if !ok {
		return
	}
	var in Input
	if !httpx.Bind(c, &in) {
		return
	}
	if in.Confirm && !m.Role.Can(farm.PermConfirm) {
		httpx.Abort(c, httpx.ErrForbidden)
		return
	}
	v, err := h.svc.Update(c, m.FarmID, id, in)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) confirm(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "harvestId")
	if !ok {
		return
	}
	v, err := h.svc.Confirm(c, m.FarmID, id)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) cancel(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "harvestId")
	if !ok {
		return
	}
	var in CancelInput
	_ = c.ShouldBindJSON(&in)
	v, err := h.svc.Cancel(c, m.FarmID, id, in)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) phi(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	orchard, ok := uuidParam(c, "orchardId")
	if !ok {
		return
	}
	block, ok := optUUID(c, "block_id")
	if !ok {
		return
	}
	on := c.Query("date")
	if on == "" {
		on = dbutil.Today(h.svc.now())
	}
	if !dbutil.ValidDate(on) {
		httpx.Abort(c, httpx.Validation("Ngày không hợp lệ", map[string]string{"date": "invalid_date"}))
		return
	}
	if err := dbutil.EnsureInFarm(c, h.svc.db, "orchards", m.FarmID, orchard, "orchard_id"); err != nil {
		httpx.Abort(c, err)
		return
	}
	w, err := h.svc.PHIWarnings(c, m.FarmID, orchard, block, on)
	respond(c, http.StatusOK, gin.H{"items": w}, err)
}

func (h *Handler) yield(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "cycleId")
	if !ok {
		return
	}
	y, err := h.svc.Yield(c, m.FarmID, id)
	respond(c, http.StatusOK, y, err)
}
