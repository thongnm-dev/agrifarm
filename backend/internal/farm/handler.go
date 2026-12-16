package farm

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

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

	authed.GET("/invitations", h.myInvitations)
	authed.POST("/invitations/:invitationId/accept", h.respond(true))
	authed.POST("/invitations/:invitationId/decline", h.respond(false))
	farmScoped.GET("/members", h.listMembers)
	farmScoped.POST("/members/invitations", h.invite)
	farmScoped.POST("/members/invitations/:invitationId/revoke", h.revoke)
	farmScoped.PUT("/members/:memberId/role", h.changeRole)
	farmScoped.POST("/members/:memberId/remove", h.removeMember)
	farmScoped.PUT("/members/:memberId/irrigation", h.setIrrigation)
	farmScoped.POST("/leave", h.leave)
}

func uuidParam(c *gin.Context, name string) (uuid.UUID, bool) {
	id, err := uuid.Parse(c.Param(name))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return id, false
	}
	return id, true
}

func reply(c *gin.Context, status int, v any, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	if v == nil {
		c.Status(http.StatusNoContent)
		return
	}
	c.JSON(status, v)
}

func (h *Handler) myInvitations(c *gin.Context) {
	items, err := h.svc.MyInvitations(c, auth.UserID(c))
	reply(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) respond(accept bool) gin.HandlerFunc {
	return func(c *gin.Context) {
		id, ok := uuidParam(c, "invitationId")
		if !ok {
			return
		}
		f, err := h.svc.RespondInvitation(c, auth.UserID(c), id, accept)
		if err == nil && f == nil {
			reply(c, http.StatusOK, gin.H{"status": "DECLINED"}, nil)
			return
		}
		reply(c, http.StatusOK, f, err)
	}
}

func (h *Handler) listMembers(c *gin.Context) {
	m, ok := Require(c, PermRead)
	if !ok {
		return
	}
	l, err := h.svc.ListMembers(c, m)
	reply(c, http.StatusOK, l, err)
}

func (h *Handler) invite(c *gin.Context) {
	m, ok := Require(c, PermManageFarm)
	if !ok {
		return
	}
	var in InviteInput
	if !httpx.Bind(c, &in) {
		return
	}
	inv, err := h.svc.Invite(c, m, in)
	reply(c, http.StatusCreated, inv, err)
}

func (h *Handler) revoke(c *gin.Context) {
	m, ok := Require(c, PermManageFarm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "invitationId")
	if !ok {
		return
	}
	reply(c, 0, nil, h.svc.RevokeInvitation(c, m, id))
}

func (h *Handler) changeRole(c *gin.Context) {
	m, ok := Require(c, PermManageFarm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "memberId")
	if !ok {
		return
	}
	var in RoleInput
	if !httpx.Bind(c, &in) {
		return
	}
	if err := h.svc.ChangeRole(c, m, id, in); err != nil {
		httpx.Abort(c, err)
		return
	}
	l, err := h.svc.ListMembers(c, m)
	reply(c, http.StatusOK, l, err)
}

func (h *Handler) removeMember(c *gin.Context) {
	m, ok := Require(c, PermManageFarm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "memberId")
	if !ok {
		return
	}
	reply(c, 0, nil, h.svc.RemoveMember(c, m, id))
}

func (h *Handler) leave(c *gin.Context) {
	m, ok := Require(c, PermRead)
	if !ok {
		return
	}
	reply(c, 0, nil, h.svc.Leave(c, m))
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

func (h *Handler) setIrrigation(c *gin.Context) {
	m, ok := Require(c, PermManageFarm)
	if !ok {
		return
	}
	id, ok := uuidParam(c, "memberId")
	if !ok {
		return
	}
	var in IrrigationInput
	if !httpx.Bind(c, &in) {
		return
	}
	if err := h.svc.SetIrrigation(c, m, id, in); err != nil {
		httpx.Abort(c, err)
		return
	}
	l, err := h.svc.ListMembers(c, m)
	reply(c, http.StatusOK, l, err)
}
