package activity

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/activities", h.list)
	g.POST("/activities", h.create)
	g.GET("/activities/:activityId", h.get)
	g.PUT("/activities/:activityId", h.update)
	g.POST("/activities/:activityId/confirm", h.confirm)
	g.POST("/activities/:activityId/cancel", h.cancel)
}

func param(c *gin.Context) (uuid.UUID, bool) {
	v, err := uuid.Parse(c.Param("activityId"))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return v, true
}

// hideMoney: công nhân không thấy số tiền (ADR mục 5).
func hideMoney(m *farm.Membership, items []Activity) {
	if m.Role.Can(farm.PermViewFinance) {
		return
	}
	for i := range items {
		a := &items[i]
		a.MaterialCostVND, a.LaborCostVND, a.TotalCostVND = nil, nil, nil
		for j := range a.Products {
			a.Products[j].CostVND = nil
		}
		for j := range a.Labors {
			a.Labors[j].RateVND, a.Labors[j].AmountVND = decimal.Zero, decimal.Zero
		}
	}
}

func (h *Handler) one(c *gin.Context, m *farm.Membership, status int, a *Activity, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	items := []Activity{*a}
	hideMoney(m, items)
	c.JSON(status, items[0])
}

func (h *Handler) list(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	f := ListFilter{TypeCode: c.Query("type"), From: c.Query("from"), To: c.Query("to"), Status: c.Query("status"), Cursor: c.Query("cursor")}
	if v := c.Query("orchard_id"); v != "" {
		id, err := uuid.Parse(v)
		if err != nil {
			httpx.Abort(c, httpx.Validation("orchard_id không hợp lệ", nil))
			return
		}
		f.OrchardID = &id
	}
	f.Limit, _ = strconv.Atoi(c.Query("limit"))
	page, err := h.svc.List(c, m.FarmID, f)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	hideMoney(m, page.Items)
	c.JSON(http.StatusOK, page)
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
	a, err := h.svc.Get(c, m.FarmID, id)
	h.one(c, m, http.StatusOK, a, err)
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
	// Công nhân chỉ ghi được bản nháp.
	if in.Confirm && !m.Role.Can(farm.PermConfirm) {
		httpx.Abort(c, httpx.ErrForbidden)
		return
	}
	a, err := h.svc.Save(c, m.FarmID, auth.UserID(c), in)
	h.one(c, m, http.StatusCreated, a, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermWriteDraft)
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
	if in.Confirm && !m.Role.Can(farm.PermConfirm) {
		httpx.Abort(c, httpx.ErrForbidden)
		return
	}
	a, err := h.svc.Update(c, m.FarmID, id, in)
	h.one(c, m, http.StatusOK, a, err)
}

func (h *Handler) confirm(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c)
	if !ok {
		return
	}
	a, err := h.svc.Confirm(c, m.FarmID, id)
	h.one(c, m, http.StatusOK, a, err)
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
	var in CancelInput
	_ = c.ShouldBindJSON(&in)
	a, err := h.svc.Cancel(c, m.FarmID, id, in)
	h.one(c, m, http.StatusOK, a, err)
}
