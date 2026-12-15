package farm

import (
	"net/http"

	"github.com/gin-gonic/gin"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

// Register gắn route: /farms ở nhóm đã xác thực, /farms/:farmId ở nhóm đã kiểm tra thành viên.
func (h *Handler) Register(authed *gin.RouterGroup, farmScoped *gin.RouterGroup) {
	authed.GET("/farms", h.list)
	authed.POST("/farms", h.create)
	farmScoped.GET("", h.get)
	farmScoped.PATCH("", h.update)
	farmScoped.GET("/catalog", h.catalog)
}

func (h *Handler) list(c *gin.Context) {
	farms, err := h.svc.ListForUser(c, auth.UserID(c))
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, gin.H{"items": farms})
}

func (h *Handler) create(c *gin.Context) {
	var in CreateInput
	if !httpx.Bind(c, &in) {
		return
	}
	f, err := h.svc.Create(c, auth.UserID(c), in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusCreated, f)
}

func (h *Handler) get(c *gin.Context) {
	m, ok := Require(c, PermRead)
	if !ok {
		return
	}
	f, err := h.svc.Get(c, m)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, f)
}

func (h *Handler) update(c *gin.Context) {
	m, ok := Require(c, PermManageFarm)
	if !ok {
		return
	}
	var in UpdateInput
	if !httpx.Bind(c, &in) {
		return
	}
	f, err := h.svc.Update(c, m, in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, f)
}

func (h *Handler) catalog(c *gin.Context) {
	m, ok := Require(c, PermRead)
	if !ok {
		return
	}
	cat, err := h.svc.Catalog(c, m.FarmID)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, cat)
}
