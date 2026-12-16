package export

import (
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/finance"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct {
	svc *Service
	fin *finance.Service
}

func NewHandler(svc *Service, fin *finance.Service) *Handler { return &Handler{svc: svc, fin: fin} }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/exports/diary", h.diary)
	g.GET("/exports/finance-report", h.financeReport)
	g.GET("/exports/extended-report", h.extendedReport)
}

var contentTypes = map[string]string{
	"pdf":  "application/pdf",
	"xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
}

func send(c *gin.Context, doc *Document, file string) {
	format := c.DefaultQuery("format", "pdf")
	ct, ok := contentTypes[format]
	if !ok {
		httpx.Abort(c, httpx.Validation("Định dạng không hợp lệ", map[string]string{"format": "pdf|xlsx"}))
		return
	}
	var b []byte
	var err error
	if format == "pdf" {
		b, err = doc.PDF()
	} else {
		b, err = doc.XLSX()
	}
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.Header("Content-Disposition", `attachment; filename="`+file+"."+format+`"`)
	c.Data(http.StatusOK, ct, b)
}

func optID(c *gin.Context, key string) (*uuid.UUID, bool) {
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

// diary: nhật ký không có số tiền nên mọi thành viên đều xuất được (cùng dữ liệu họ xem trong app).
func (h *Handler) diary(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	orchard, ok := optID(c, "orchard_id")
	if !ok {
		return
	}
	if orchard == nil {
		httpx.Abort(c, httpx.Validation("Chọn vườn", map[string]string{"orchard_id": "required"}))
		return
	}
	cycle, ok := optID(c, "crop_cycle_id")
	if !ok {
		return
	}
	doc, file, err := h.svc.Diary(c, m.FarmID, DiaryInput{OrchardID: *orchard, CycleID: cycle, From: c.Query("from"), To: c.Query("to")})
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	send(c, doc, file)
}

func (h *Handler) financeReport(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	orchard, ok := optID(c, "orchard_id")
	if !ok {
		return
	}
	sc, err := h.fin.ResolveScope(c, m.FarmID, orchard, c.Query("period"), c.Query("from"), c.Query("to"))
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	var farmName, scopeName string
	if err := h.svc.db.QueryRow(c, `SELECT f.name, COALESCE((SELECT name FROM orchards WHERE id=$2 AND farm_id=f.id), 'Tất cả vườn')
		FROM farms f WHERE f.id=$1`, m.FarmID, orchard).Scan(&farmName, &scopeName); err != nil {
		httpx.Abort(c, err)
		return
	}
	doc, file, err := FinanceReport(c, h.fin, farmName, scopeName, m.FarmID, sc)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	send(c, doc, file)
}

// extendedReport: báo cáo mở rộng cả trang trại, hoặc một vườn khi có orchard_id (Phase 5).
func (h *Handler) extendedReport(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	orchard, ok := optID(c, "orchard_id")
	if !ok {
		return
	}
	sc, err := h.fin.ResolveScope(c, m.FarmID, orchard, c.Query("period"), c.Query("from"), c.Query("to"))
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	var farmName, scopeName string
	if err := h.svc.db.QueryRow(c, `SELECT f.name, COALESCE((SELECT name FROM orchards WHERE id=$2 AND farm_id=f.id), 'Tất cả vườn')
		FROM farms f WHERE f.id=$1`, m.FarmID, orchard).Scan(&farmName, &scopeName); err != nil {
		httpx.Abort(c, err)
		return
	}
	doc, file, err := ExtendedReport(c, h.fin, farmName, scopeName, m.FarmID, sc)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	send(c, doc, file)
}
