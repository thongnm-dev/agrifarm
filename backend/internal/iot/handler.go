package iot

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct {
	svc *Service
	hub *Hub
}

func NewHandler(svc *Service, hub *Hub) *Handler { return &Handler{svc: svc, hub: hub} }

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
	g.GET("/iot/live", h.live)

	// Điều khiển tưới (WF-14): xem cho mọi thành viên; cấu hình và bật/dừng cần quyền điều khiển tưới.
	g.GET("/iot/pumps", h.listPumps)
	g.POST("/iot/pumps", h.createPump)
	g.PUT("/iot/pumps/:pumpId", h.updatePump)
	g.POST("/iot/pumps/:pumpId/delete", h.deletePump)
	g.GET("/iot/zones", h.listZones)
	g.POST("/iot/zones", h.createZone)
	g.GET("/iot/zones/:zoneId", h.getZone)
	g.PUT("/iot/zones/:zoneId", h.updateZone)
	g.POST("/iot/zones/:zoneId/delete", h.deleteZone)
	g.POST("/iot/zones/:zoneId/start", h.startZone)
	g.POST("/iot/zones/:zoneId/stop", h.stopZone)
	g.GET("/iot/zones/:zoneId/rule", h.getRule)
	g.PUT("/iot/zones/:zoneId/rule", h.saveRule)
	g.POST("/iot/zones/:zoneId/rule/resume", h.resumeRule)
	g.POST("/iot/irrigation/stop-all", h.stopAll)
	g.GET("/iot/commands/:commandId", h.getCommand)
	g.GET("/iot/runs", h.listRuns)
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

func (h *Handler) listPumps(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.ListPumps(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) createPump(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	var in PumpInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.CreatePump(c, m.FarmID, m.UserID, in)
	respond(c, http.StatusCreated, p, err)
}

func (h *Handler) updatePump(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "pumpId")
	if !ok {
		return
	}
	var in PumpInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.UpdatePump(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) deletePump(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "pumpId")
	if !ok {
		return
	}
	if err := h.svc.DeletePump(c, m.FarmID, m.UserID, id); err != nil {
		httpx.Abort(c, err)
		return
	}
	c.Status(http.StatusNoContent)
}

func (h *Handler) listZones(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.ListZones(c, m.FarmID)
	// can_control: app dùng để hiện nút bật/tắt và cấu hình (server vẫn kiểm tra lại).
	respond(c, http.StatusOK, gin.H{"items": items, "can_control": m.CanIrrigate && m.Role != farm.RoleViewer}, err)
}

func (h *Handler) getZone(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	z, err := h.svc.GetZone(c, m.FarmID, id)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	runs, err := h.svc.ListRuns(c, m.FarmID, &id, 20)
	respond(c, http.StatusOK, gin.H{"zone": z, "runs": runs}, err)
}

func (h *Handler) createZone(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	var in ZoneInput
	if !httpx.Bind(c, &in) {
		return
	}
	z, err := h.svc.CreateZone(c, m.FarmID, m.UserID, in)
	respond(c, http.StatusCreated, z, err)
}

func (h *Handler) updateZone(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	var in ZoneInput
	if !httpx.Bind(c, &in) {
		return
	}
	z, err := h.svc.UpdateZone(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, z, err)
}

func (h *Handler) deleteZone(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	if err := h.svc.DeleteZone(c, m.FarmID, m.UserID, id); err != nil {
		httpx.Abort(c, err)
		return
	}
	c.Status(http.StatusNoContent)
}

func (h *Handler) getRule(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	v, err := h.svc.GetRule(c, m.FarmID, id)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) saveRule(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	var in RuleInput
	if !httpx.Bind(c, &in) {
		return
	}
	v, err := h.svc.SaveRule(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) resumeRule(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	v, err := h.svc.ResumeRule(c, m.FarmID, m.UserID, id)
	respond(c, http.StatusOK, v, err)
}

func (h *Handler) startZone(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	var in StartInput
	if c.Request.ContentLength > 0 && !httpx.Bind(c, &in) {
		return
	}
	cmd, err := h.svc.StartZone(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusAccepted, cmd, err)
}

func (h *Handler) stopZone(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	id, ok := param(c, "zoneId")
	if !ok {
		return
	}
	cmd, err := h.svc.StopZone(c, m.FarmID, m.UserID, id)
	respond(c, http.StatusAccepted, cmd, err)
}

func (h *Handler) stopAll(c *gin.Context) {
	m, ok := farm.RequireIrrigation(c)
	if !ok {
		return
	}
	cmds, err := h.svc.StopAll(c, m.FarmID, m.UserID)
	respond(c, http.StatusAccepted, gin.H{"items": cmds}, err)
}

func (h *Handler) getCommand(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "commandId")
	if !ok {
		return
	}
	cmd, err := h.svc.GetCommand(c, m.FarmID, id)
	respond(c, http.StatusOK, cmd, err)
}

func (h *Handler) listRuns(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	zoneID, ok := optQueryUUID(c, "zone_id")
	if !ok {
		return
	}
	limit, _ := strconv.Atoi(c.Query("limit")) // 0 hoặc sai → mặc định 50, tối đa 200
	items, err := h.svc.ListRuns(c, m.FarmID, zoneID, limit)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}
