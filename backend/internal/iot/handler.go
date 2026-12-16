package iot

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

// Register gắn route dưới /farms/:farmId. Xem dữ liệu: mọi thành viên; thêm/gỡ thiết bị,
// đặt ngưỡng và hiệu chuẩn: chủ trang trại.
func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/iot/overview", h.overview)
	g.GET("/iot/devices", h.listDevices)
	g.POST("/iot/devices/claim", h.claim)
	g.GET("/iot/devices/:deviceId", h.getDevice)
	g.PUT("/iot/devices/:deviceId", h.updateDevice)
	g.POST("/iot/devices/:deviceId/remove", h.removeDevice)
	g.GET("/iot/sensors", h.listSensors)
	g.GET("/iot/sensors/:sensorId", h.getSensor)
	g.PUT("/iot/sensors/:sensorId", h.updateSensor)
	g.POST("/iot/sensors/:sensorId/calibration", h.calibrate)
	g.GET("/iot/sensors/:sensorId/readings", h.readings)
}

func param(c *gin.Context, name string) (uuid.UUID, bool) {
	id, err := uuid.Parse(c.Param(name))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return id, true
}

func optQueryUUID(c *gin.Context, name string) (*uuid.UUID, bool) {
	v := c.Query(name)
	if v == "" {
		return nil, true
	}
	id, err := uuid.Parse(v)
	if err != nil {
		httpx.Abort(c, httpx.Validation("Tham số không hợp lệ", map[string]string{name: "invalid"}))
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

func (h *Handler) overview(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	orchardID, ok := optQueryUUID(c, "orchard_id")
	if !ok {
		return
	}
	ov, err := h.svc.Overview(c, m.FarmID, orchardID)
	respond(c, http.StatusOK, ov, err)
}

func (h *Handler) listDevices(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.ListDevices(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) claim(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	var in ClaimInput
	if !httpx.Bind(c, &in) {
		return
	}
	d, err := h.svc.Claim(c, m.FarmID, m.UserID, in)
	respond(c, http.StatusCreated, d, err)
}

func (h *Handler) getDevice(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "deviceId")
	if !ok {
		return
	}
	d, err := h.svc.GetDevice(c, m.FarmID, id)
	respond(c, http.StatusOK, d, err)
}

func (h *Handler) updateDevice(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	id, ok := param(c, "deviceId")
	if !ok {
		return
	}
	var in DeviceInput
	if !httpx.Bind(c, &in) {
		return
	}
	d, err := h.svc.UpdateDevice(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, d, err)
}

func (h *Handler) removeDevice(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	id, ok := param(c, "deviceId")
	if !ok {
		return
	}
	if err := h.svc.RemoveDevice(c, m.FarmID, m.UserID, id); err != nil {
		httpx.Abort(c, err)
		return
	}
	c.Status(http.StatusNoContent)
}

func (h *Handler) listSensors(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	orchardID, ok := optQueryUUID(c, "orchard_id")
	if !ok {
		return
	}
	items, err := h.svc.ListSensors(c, m.FarmID, orchardID)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) getSensor(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "sensorId")
	if !ok {
		return
	}
	s, err := h.svc.GetSensor(c, m.FarmID, id)
	respond(c, http.StatusOK, s, err)
}

func (h *Handler) updateSensor(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	id, ok := param(c, "sensorId")
	if !ok {
		return
	}
	var in SensorInput
	if !httpx.Bind(c, &in) {
		return
	}
	s, err := h.svc.UpdateSensor(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, s, err)
}

func (h *Handler) calibrate(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	id, ok := param(c, "sensorId")
	if !ok {
		return
	}
	var in CalibrationInput
	if !httpx.Bind(c, &in) {
		return
	}
	s, err := h.svc.Calibrate(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, s, err)
}

func (h *Handler) readings(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "sensorId")
	if !ok {
		return
	}
	hist, err := h.svc.Readings(c, m.FarmID, id, c.Query("period"))
	respond(c, http.StatusOK, hist, err)
}
