package finance

import (
	"context"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/finance/categories", h.categories)
	g.GET("/finance/transactions", h.list)
	g.POST("/finance/transactions", h.create)
	g.GET("/finance/transactions/:txnId", h.get)
	g.PUT("/finance/transactions/:txnId", h.update)
	g.POST("/finance/transactions/:txnId/confirm", h.confirm)
	g.POST("/finance/transactions/:txnId/cancel", h.cancel)
	g.GET("/finance/summary", h.summary)
	g.GET("/finance/report", h.report)
	g.GET("/finance/cashflow", h.cashflow)
	g.GET("/finance/seasons", h.seasons)
	g.GET("/finance/seasons/:cycleId", h.season)
	g.GET("/finance/allocation", h.allocation)
	g.PUT("/finance/allocation", h.updateAllocation)
	g.GET("/dashboard", h.dashboard)
	g.GET("/reports/orchards", h.compareOrchards)
	g.GET("/reports/materials", scoped(h, h.svc.Materials))
	g.GET("/reports/labor", scoped(h, h.svc.Labor))
	g.GET("/reports/sales", scoped(h, h.svc.Sales))
	g.GET("/analytics/seasons", h.seasonAnalytics)
	g.GET("/analytics/trends", h.trends)
}

// trends: chuỗi theo tháng, so cùng kỳ và bất thường (Phase 5).
func (h *Handler) trends(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	orchard, ok := optUUID(c, "orchard_id")
	if !ok {
		return
	}
	months := 0
	if v := c.Query("months"); v != "" {
		n, err := strconv.Atoi(v)
		if err != nil {
			httpx.Abort(c, httpx.Validation("months không hợp lệ", map[string]string{"months": "invalid"}))
			return
		}
		months = n
	}
	r, err := h.svc.Trends(c, m.FarmID, orchard, months)
	respond(c, http.StatusOK, r, err)
}

// seasonAnalytics: so sánh nhiều mùa vụ (Phase 5), tùy chọn lọc một vườn.
func (h *Handler) seasonAnalytics(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	orchard, ok := optUUID(c, "orchard_id")
	if !ok {
		return
	}
	limit := 0
	if v := c.Query("limit"); v != "" {
		n, err := strconv.Atoi(v)
		if err != nil || n < 1 {
			httpx.Abort(c, httpx.Validation("limit không hợp lệ", map[string]string{"limit": "invalid"}))
			return
		}
		limit = n
	}
	r, err := h.svc.SeasonAnalytics(c, m.FarmID, orchard, limit)
	respond(c, http.StatusOK, r, err)
}

// scoped bọc một báo cáo theo kỳ: cần quyền xem tài chính, nhận period/from/to/orchard_id.
func scoped[T any](h *Handler, fn func(context.Context, uuid.UUID, *Scope) (T, error)) gin.HandlerFunc {
	return func(c *gin.Context) {
		m, ok := farm.Require(c, farm.PermViewFinance)
		if !ok {
			return
		}
		sc, ok := h.scope(c, m)
		if !ok {
			return
		}
		r, err := fn(c, m.FarmID, sc)
		respond(c, http.StatusOK, r, err)
	}
}

// compareOrchards: mỗi vườn theo cùng kiểu kỳ (không lọc theo vườn).
func (h *Handler) compareOrchards(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	r, err := h.svc.CompareOrchards(c, m.FarmID, c.Query("period"), c.Query("from"), c.Query("to"))
	respond(c, http.StatusOK, r, err)
}

func (h *Handler) cashflow(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	sc, ok := h.scope(c, m)
	if !ok {
		return
	}
	r, err := h.svc.CashFlow(c, m.FarmID, sc)
	respond(c, http.StatusOK, r, err)
}

func (h *Handler) seasons(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	orchard, ok := optUUID(c, "orchard_id")
	if !ok {
		return
	}
	items, err := h.svc.Seasons(c, m.FarmID, orchard)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) season(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	id, err := uuid.Parse(c.Param("cycleId"))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return
	}
	r, err := h.svc.SeasonReport(c, m.FarmID, id)
	respond(c, http.StatusOK, r, err)
}

func (h *Handler) allocation(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	st, err := h.svc.AllocationSettings(c, m.FarmID)
	respond(c, http.StatusOK, st, err)
}

// updateAllocation: đổi cách phân bổ làm đổi số báo cáo nên chỉ chủ trang trại được làm.
func (h *Handler) updateAllocation(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	var in AllocationInput
	if !httpx.Bind(c, &in) {
		return
	}
	st, err := h.svc.UpdateAllocation(c, m.FarmID, m.UserID, in)
	respond(c, http.StatusOK, st, err)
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

func txnParam(c *gin.Context) (uuid.UUID, bool) {
	v, err := uuid.Parse(c.Param("txnId"))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return v, true
}

func (h *Handler) scope(c *gin.Context, m *farm.Membership) (*Scope, bool) {
	orchard, ok := optUUID(c, "orchard_id")
	if !ok {
		return nil, false
	}
	sc, err := h.svc.ResolveScope(c, m.FarmID, orchard, c.Query("period"), c.Query("from"), c.Query("to"))
	if err != nil {
		httpx.Abort(c, err)
		return nil, false
	}
	return sc, true
}

func respond[T any](c *gin.Context, status int, v T, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(status, v)
}

func (h *Handler) categories(c *gin.Context) {
	if _, ok := farm.Require(c, farm.PermRead); !ok {
		return
	}
	c.JSON(http.StatusOK, gin.H{"items": Categories})
}

// Thu chi chỉ dành cho vai trò được xem số tiền (ADR mục 5).
func (h *Handler) list(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	f := ListFilter{Kind: c.Query("kind"), Status: c.Query("status"), Cursor: c.Query("cursor")}
	if f.OrchardID, ok = optUUID(c, "orchard_id"); !ok {
		return
	}
	if c.Query("period") != "" {
		if f.Scope, ok = h.scope(c, m); !ok {
			return
		}
	}
	f.Limit, _ = strconv.Atoi(c.Query("limit"))
	p, err := h.svc.List(c, m.FarmID, f)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) get(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	id, ok := txnParam(c)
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
	t, err := h.svc.Save(c, m.FarmID, auth.UserID(c), in)
	respond(c, http.StatusCreated, t, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := txnParam(c)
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

func (h *Handler) confirm(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := txnParam(c)
	if !ok {
		return
	}
	t, err := h.svc.Confirm(c, m.FarmID, id)
	respond(c, http.StatusOK, t, err)
}

func (h *Handler) cancel(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := txnParam(c)
	if !ok {
		return
	}
	var in CancelInput
	_ = c.ShouldBindJSON(&in)
	t, err := h.svc.Cancel(c, m.FarmID, id, in)
	respond(c, http.StatusOK, t, err)
}

func (h *Handler) summary(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	sc, ok := h.scope(c, m)
	if !ok {
		return
	}
	s, err := h.svc.Summary(c, m.FarmID, sc)
	respond(c, http.StatusOK, s, err)
}

func (h *Handler) report(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	sc, ok := h.scope(c, m)
	if !ok {
		return
	}
	r, err := h.svc.Report(c, m.FarmID, sc)
	respond(c, http.StatusOK, r, err)
}

func (h *Handler) dashboard(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	sc, ok := h.scope(c, m)
	if !ok {
		return
	}
	d, err := h.svc.Dashboard(c, m.FarmID, sc, c.Query("chart"), m.Role.Can(farm.PermViewFinance))
	respond(c, http.StatusOK, d, err)
}
