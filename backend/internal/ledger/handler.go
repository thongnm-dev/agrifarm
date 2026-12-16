package ledger

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

// Register gắn route dưới /farms/:farmId. Sổ công nợ là số tiền: chỉ vai trò được xem tài chính mới đọc,
// quản lý trở lên mới ghi thu/trả.
func (h *Handler) Register(g *gin.RouterGroup) {
	for _, side := range []Side{Receivables, Payables} {
		base := "/ledgers/" + string(side)
		g.GET(base, h.summary(side))
		g.GET(base+"/:partyId", h.detail(side))
		g.POST(base+"/:partyId/payments", h.pay(side))
	}
}

func partyParam(c *gin.Context) (*uuid.UUID, bool) {
	v := c.Param("partyId")
	if v == NoParty {
		return nil, true
	}
	id, err := uuid.Parse(v)
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return nil, false
	}
	return &id, true
}

func respond(c *gin.Context, status int, v any, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(status, v)
}

func (h *Handler) summary(side Side) gin.HandlerFunc {
	return func(c *gin.Context) {
		m, ok := farm.Require(c, farm.PermViewFinance)
		if !ok {
			return
		}
		out, err := h.svc.Summary(c, m.FarmID, side)
		respond(c, http.StatusOK, out, err)
	}
}

func (h *Handler) detail(side Side) gin.HandlerFunc {
	return func(c *gin.Context) {
		m, ok := farm.Require(c, farm.PermViewFinance)
		if !ok {
			return
		}
		party, ok := partyParam(c)
		if !ok {
			return
		}
		out, err := h.svc.Detail(c, m.FarmID, side, party)
		respond(c, http.StatusOK, out, err)
	}
}

func (h *Handler) pay(side Side) gin.HandlerFunc {
	return func(c *gin.Context) {
		m, ok := farm.Require(c, farm.PermConfirm)
		if !ok {
			return
		}
		party, ok := partyParam(c)
		if !ok {
			return
		}
		var in PayInput
		if !httpx.Bind(c, &in) {
			return
		}
		out, err := h.svc.Pay(c, m.FarmID, side, party, in)
		respond(c, http.StatusCreated, out, err)
	}
}
