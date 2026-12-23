package auth

import (
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const userIDKey = "auth.user_id"

type Handler struct {
	svc    *Service
	issuer *TokenIssuer
}

func NewHandler(svc *Service, issuer *TokenIssuer) *Handler {
	return &Handler{svc: svc, issuer: issuer}
}

func (h *Handler) RegisterPublic(r *gin.RouterGroup) {
	g := r.Group("/auth")
	g.POST("/register", h.register)
	g.POST("/login", h.login)
	g.POST("/refresh", h.refresh)
	g.POST("/logout", h.logout)
	g.POST("/password/otp", h.requestReset)
	g.POST("/password/reset", h.resetPassword)
}

func (h *Handler) RegisterPrivate(r *gin.RouterGroup) {
	r.GET("/me", h.me)
	r.POST("/me/password", h.changePassword)
}

func (h *Handler) register(c *gin.Context) {
	var in RegisterInput
	if !httpx.Bind(c, &in) {
		return
	}
	sess, err := h.svc.Register(c, in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusCreated, sess)
}

func (h *Handler) login(c *gin.Context) {
	var in LoginInput
	if !httpx.Bind(c, &in) {
		return
	}
	sess, err := h.svc.Login(c, in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, sess)
}

func (h *Handler) requestReset(c *gin.Context) {
	var in OTPInput
	if !httpx.Bind(c, &in) {
		return
	}
	out, err := h.svc.RequestReset(c, in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusAccepted, out)
}

func (h *Handler) resetPassword(c *gin.Context) {
	var in ResetPasswordInput
	if !httpx.Bind(c, &in) {
		return
	}
	sess, err := h.svc.ResetPassword(c, in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, sess)
}

func (h *Handler) changePassword(c *gin.Context) {
	var in ChangePasswordInput
	if !httpx.Bind(c, &in) {
		return
	}
	sess, err := h.svc.ChangePassword(c, UserID(c), in)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, sess)
}

type refreshInput struct {
	RefreshToken string `json:"refresh_token" binding:"required"`
}

func (h *Handler) refresh(c *gin.Context) {
	var in refreshInput
	if !httpx.Bind(c, &in) {
		return
	}
	tokens, err := h.svc.Refresh(c, in.RefreshToken)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, tokens)
}

func (h *Handler) logout(c *gin.Context) {
	var in refreshInput
	if !httpx.Bind(c, &in) {
		return
	}
	if err := h.svc.Logout(c, in.RefreshToken); err != nil {
		httpx.Abort(c, err)
		return
	}
	c.Status(http.StatusNoContent)
}

func (h *Handler) me(c *gin.Context) {
	u, err := h.svc.Me(c, UserID(c))
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, u)
}

// Middleware yêu cầu header "Authorization: Bearer <access token>".
func (h *Handler) Middleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		raw, ok := strings.CutPrefix(c.GetHeader("Authorization"), "Bearer ")
		if !ok || raw == "" {
			httpx.Abort(c, httpx.ErrUnauthorized)
			return
		}
		id, err := h.issuer.Parse(raw)
		if err != nil {
			httpx.Abort(c, httpx.ErrUnauthorized)
			return
		}
		c.Set(userIDKey, id)
		c.Next()
	}
}

// UserID trả về người dùng đã xác thực của request.
func UserID(c *gin.Context) uuid.UUID {
	v, _ := c.Get(userIDKey)
	id, _ := v.(uuid.UUID)
	return id
}
