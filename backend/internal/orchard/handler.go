package orchard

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
	g.GET("/orchards", h.list)
	g.POST("/orchards", h.create)
	g.GET("/orchards/:orchardId", h.get)
	g.PUT("/orchards/:orchardId", h.update)
	g.POST("/orchards/:orchardId/archive", h.archive)
	g.GET("/orchards/:orchardId/blocks", h.listBlocks)
	g.POST("/orchards/:orchardId/blocks", h.createBlock)
	g.GET("/orchards/:orchardId/blocks/:blockId", h.getBlock)
	g.PUT("/orchards/:orchardId/blocks/:blockId", h.updateBlock)
	g.GET("/orchards/:orchardId/blocks/:blockId/tree-counts", h.listTreeCounts)
	g.POST("/orchards/:orchardId/blocks/:blockId/tree-counts", h.addTreeCount)
	g.GET("/varieties", h.listVarieties)
	g.POST("/varieties", h.createVariety)
}

func param(c *gin.Context, name string) (uuid.UUID, bool) {
	id, err := uuid.Parse(c.Param(name))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return id, true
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
	items, err := h.svc.List(c, m.FarmID, c.Query("include_archived") == "true")
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) get(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "orchardId")
	if !ok {
		return
	}
	o, err := h.svc.Get(c, m.FarmID, id)
	respond(c, http.StatusOK, o, err)
}

func (h *Handler) create(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in OrchardInput
	if !httpx.Bind(c, &in) {
		return
	}
	o, err := h.svc.Create(c, m.FarmID, in)
	respond(c, http.StatusCreated, o, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "orchardId")
	if !ok {
		return
	}
	var in OrchardInput
	if !httpx.Bind(c, &in) {
		return
	}
	o, err := h.svc.Update(c, m.FarmID, id, in)
	respond(c, http.StatusOK, o, err)
}

func (h *Handler) archive(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "orchardId")
	if !ok {
		return
	}
	o, err := h.svc.Archive(c, m.FarmID, id)
	respond(c, http.StatusOK, o, err)
}

func (h *Handler) listBlocks(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	oid, ok := param(c, "orchardId")
	if !ok {
		return
	}
	items, err := h.svc.ListBlocks(c, m.FarmID, oid)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) getBlock(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	oid, ok := param(c, "orchardId")
	if !ok {
		return
	}
	bid, ok := param(c, "blockId")
	if !ok {
		return
	}
	b, err := h.svc.GetBlock(c, m.FarmID, oid, bid)
	respond(c, http.StatusOK, b, err)
}

func (h *Handler) createBlock(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	oid, ok := param(c, "orchardId")
	if !ok {
		return
	}
	var in BlockInput
	if !httpx.Bind(c, &in) {
		return
	}
	b, err := h.svc.CreateBlock(c, m.FarmID, oid, in)
	respond(c, http.StatusCreated, b, err)
}

func (h *Handler) updateBlock(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	oid, ok := param(c, "orchardId")
	if !ok {
		return
	}
	bid, ok := param(c, "blockId")
	if !ok {
		return
	}
	var in BlockInput
	if !httpx.Bind(c, &in) {
		return
	}
	b, err := h.svc.UpdateBlock(c, m.FarmID, oid, bid, in)
	respond(c, http.StatusOK, b, err)
}

func (h *Handler) listTreeCounts(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	oid, ok := param(c, "orchardId")
	if !ok {
		return
	}
	bid, ok := param(c, "blockId")
	if !ok {
		return
	}
	items, err := h.svc.ListTreeCounts(c, m.FarmID, oid, bid)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) addTreeCount(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	oid, ok := param(c, "orchardId")
	if !ok {
		return
	}
	bid, ok := param(c, "blockId")
	if !ok {
		return
	}
	var in TreeCountInput
	if !httpx.Bind(c, &in) {
		return
	}
	tc, err := h.svc.AddTreeCount(c, m.FarmID, oid, bid, in)
	respond(c, http.StatusCreated, tc, err)
}

func (h *Handler) listVarieties(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.ListVarieties(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) createVariety(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in VarietyInput
	if !httpx.Bind(c, &in) {
		return
	}
	v, err := h.svc.CreateVariety(c, m.FarmID, in)
	respond(c, http.StatusCreated, v, err)
}
