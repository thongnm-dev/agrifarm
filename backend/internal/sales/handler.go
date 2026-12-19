package sales

import (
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

// Phiếu bán là chứng từ tiền: chỉ vai trò được xem số tiền mới đọc, chỉ vai trò được xác nhận mới ghi.
func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/buyers", h.buyers)
	g.POST("/buyers", h.createBuyer)
	g.PUT("/buyers/:buyerId", h.updateBuyer)
	g.GET("/sales", h.list)
	g.POST("/sales", h.create)
	g.GET("/sales/:saleId", h.get)
	g.PUT("/sales/:saleId", h.update)
	g.POST("/sales/:saleId/confirm", h.confirm)
	g.POST("/sales/:saleId/cancel", h.cancel)
	g.POST("/sales/:saleId/payments", h.addPayment)
	g.DELETE("/sales/:saleId/payments/:paymentId", h.deletePayment)
	// Cùng thao tác qua POST để app gửi được trong hàng đợi đồng bộ (/sync/push chỉ nhận POST/PUT).
	g.POST("/sales/:saleId/payments/:paymentId/delete", h.deletePayment)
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

func (h *Handler) buyers(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	b, err := h.svc.Buyers(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": b}, err)
}

func (h *Handler) createBuyer(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in BuyerInput
	if !httpx.Bind(c, &in) {
		return
	}
	b, err := h.svc.CreateBuyer(c, m.FarmID, in)
	respond(c, http.StatusCreated, b, err)
}

func (h *Handler) updateBuyer(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "buyerId")
	if !ok {
		return
	}
	var in BuyerInput
	if !httpx.Bind(c, &in) {
		return
	}
	b, err := h.svc.UpdateBuyer(c, m.FarmID, id, in)
	respond(c, http.StatusOK, b, err)
}

func (h *Handler) list(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	f := ListFilter{Status: c.Query("status"), Cursor: c.Query("cursor"), Unpaid: c.Query("unpaid") == "1"}
	if f.OrchardID, ok = optUUID(c, "orchard_id"); !ok {
		return
	}
	if f.BuyerID, ok = optUUID(c, "buyer_id"); !ok {
		return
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
	id, ok := uuidParam(c, "saleId")
	if !ok {
		return
	}
	v, err := h.svc.Get(c, m.FarmID, id)
	respond(c, http.StatusOK, v, err)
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
	v, err := h.svc.Save(c, m.FarmID, auth.UserID(c), in)
	respond(c, http.StatusCreated, v, err)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "saleId")
	if !ok {
		return
	}
	var in Input
	if !httpx.Bind(c, &in) {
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
	id, ok := uuidParam(c, "saleId")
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
	id, ok := uuidParam(c, "saleId")
	if !ok {
		return
	}
	var in CancelInput
	_ = c.ShouldBindJSON(&in)
	v, err := h.svc.Cancel(c, m.FarmID, id, in)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) addPayment(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "saleId")
	if !ok {
		return
	}
	var in PaymentInput
	if !httpx.Bind(c, &in) {
		return
	}
	v, err := h.svc.AddPayment(c, m.FarmID, id, in)
	respond(c, http.StatusCreated, v, err)
}

func (h *Handler) deletePayment(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "saleId")
	if !ok {
		return
	}
	pid, ok := uuidParam(c, "paymentId")
	if !ok {
		return
	}
	v, err := h.svc.DeletePayment(c, m.FarmID, id, pid)
	respond(c, http.StatusOK, v, err)
}
