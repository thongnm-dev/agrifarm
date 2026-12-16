// Package syncapi là giao thức đồng bộ của ADR-016:
//   - POST /farms/:farmId/sync/push: đẩy hàng đợi thao tác. Mỗi thao tác là một lời gọi REST của module
//     (đường dẫn tương đối với trang trại) kèm op_id làm idempotency key và base_version khi sửa.
//     Thao tác được thực thi qua chính router của API nên dùng chung phân quyền, kiểm tra dữ liệu
//     và quy tắc nghiệp vụ với các endpoint REST.
//   - GET /farms/:farmId/sync/pull: kéo thay đổi theo con trỏ version (sequence chung sync_version_seq),
//     gom theo bản ghi gốc (vườn, mùa vụ, sản phẩm, hoạt động, ...) và trả về bản đầy đủ như REST,
//     kể cả tombstone khi bản ghi đã bị xóa.
package syncapi

import (
	"bytes"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// MinSchemaVersion là phiên bản CSDL trên máy thấp nhất còn được đồng bộ (ADR-016).
const MinSchemaVersion = 3

const (
	maxOps       = 200
	defaultLimit = 100
	maxLimit     = 500
)

// SettleWindow: dòng vừa ghi trong khoảng này có thể thuộc transaction chưa commit xong của request khác
// (version cấp lúc ghi, không phải lúc commit), nên con trỏ không vượt qua chúng để không bỏ sót.
var SettleWindow = 5 * time.Second

var ErrUpgradeRequired = httpx.NewError(http.StatusUpgradeRequired, "UPGRADE_REQUIRED", "Vui lòng cập nhật ứng dụng để tiếp tục đồng bộ")

type Handler struct {
	db     *pgxpool.Pool
	router http.Handler
}

// NewHandler nhận router của API để thực thi các thao tác; router được gán sau khi lắp xong.
func NewHandler(db *pgxpool.Pool) *Handler { return &Handler{db: db} }

func (h *Handler) SetRouter(r http.Handler) { h.router = r }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.POST("/sync/push", h.push)
	g.GET("/sync/pull", h.pull)
}

// ---------------------------------------------------------------------------
// Push
// ---------------------------------------------------------------------------

type Op struct {
	OpID        string          `json:"op_id"`
	Method      string          `json:"method"`
	Path        string          `json:"path"`
	Body        json.RawMessage `json:"body"`
	BaseVersion *int64          `json:"base_version"`
}

type PushRequest struct {
	SchemaVersion int  `json:"schema_version"`
	Ops           []Op `json:"ops"`
}

// OpResult: applied (đã ghi), conflict (bản trên server đã đổi, kèm bản hiện tại), rejected (dữ liệu
// hoặc quyền không hợp lệ, không thử lại), retry (lỗi tạm thời ở server, đẩy lại sau).
type OpResult struct {
	OpID   string          `json:"op_id"`
	Status string          `json:"status"`
	Code   int             `json:"http_status"`
	Row    json.RawMessage `json:"row,omitempty"`
	Error  json.RawMessage `json:"error,omitempty"`
	Replay bool            `json:"replayed,omitempty"`
}

var pathRe = regexp.MustCompile(`^(/[a-z0-9-]+)+$`)

func (h *Handler) push(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	var req PushRequest
	if !httpx.Bind(c, &req) {
		return
	}
	if req.SchemaVersion < MinSchemaVersion {
		httpx.Abort(c, ErrUpgradeRequired)
		return
	}
	if len(req.Ops) > maxOps {
		httpx.Abort(c, httpx.Validation("Quá nhiều thao tác trong một lần đẩy", map[string]string{"ops": "too_many"}))
		return
	}
	userID := auth.UserID(c)
	results := make([]OpResult, 0, len(req.Ops))
	for _, op := range req.Ops {
		res, err := h.apply(c, m, userID, op)
		if err != nil {
			httpx.Abort(c, err)
			return
		}
		results = append(results, res)
		// Lỗi tạm thời: dừng để giữ thứ tự, các thao tác sau được đẩy lại lần sau.
		if res.Status == "retry" {
			break
		}
	}
	c.JSON(http.StatusOK, gin.H{"results": results})
}

func (h *Handler) apply(c *gin.Context, m *farm.Membership, userID uuid.UUID, op Op) (OpResult, error) {
	res := OpResult{OpID: op.OpID}
	reject := func(code, msg string) (OpResult, error) {
		res.Status, res.Code = "rejected", http.StatusUnprocessableEntity
		res.Error, _ = json.Marshal(gin.H{"code": code, "message": msg})
		return res, nil
	}
	if _, err := uuid.Parse(op.OpID); err != nil {
		return reject("INVALID_OP_ID", "op_id phải là UUID")
	}
	op.Method = strings.ToUpper(op.Method)
	if op.Method != http.MethodPost && op.Method != http.MethodPut {
		return reject("INVALID_METHOD", "Chỉ hỗ trợ POST và PUT")
	}
	if !pathRe.MatchString(op.Path) || strings.HasPrefix(op.Path, "/sync") {
		return reject("INVALID_PATH", "Đường dẫn thao tác không hợp lệ")
	}

	// Thao tác đã xử lý (máy gửi lại sau khi mất phản hồi): trả kết quả cũ, không ghi lần nữa.
	var stored []byte
	err := h.db.QueryRow(c, `SELECT response_body FROM idempotency_keys WHERE user_id=$1 AND key=$2`, userID, op.OpID).Scan(&stored)
	if err == nil {
		if err := json.Unmarshal(stored, &res); err != nil {
			return res, err
		}
		res.Replay = true
		return res, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return res, err
	}

	body := op.Body
	if len(body) == 0 || string(body) == "null" {
		body = []byte("{}")
	}
	if op.BaseVersion != nil {
		// Ghi có điều kiện: các endpoint sửa so khớp "version" với bản hiện tại (ADR-016).
		var obj map[string]any
		if err := json.Unmarshal(body, &obj); err != nil {
			return reject("INVALID_BODY", "Nội dung thao tác không phải JSON object")
		}
		obj["version"] = *op.BaseVersion
		body, _ = json.Marshal(obj)
	}
	base := "/api/v1/farms/" + m.FarmID.String()
	code, out := h.call(c, op.Method, base+op.Path, body)
	res.Code = code
	switch {
	case code >= 200 && code < 300:
		res.Status, res.Row = "applied", out
	case code == http.StatusConflict:
		res.Status, res.Error = "conflict", out
		// Kèm bản hiện tại trên server để người dùng so sánh (WF-18).
		if op.Method == http.MethodPut {
			if gc, row := h.call(c, http.MethodGet, base+op.Path, nil); gc == http.StatusOK {
				res.Row = row
			}
		}
	case code >= 500 || code == http.StatusUnauthorized || code == http.StatusTooManyRequests:
		res.Status, res.Error = "retry", out
		return res, nil
	default:
		res.Status, res.Error = "rejected", out
	}
	saved, _ := json.Marshal(res)
	if _, err := h.db.Exec(c, `INSERT INTO idempotency_keys (key, user_id, response_code, response_body) VALUES ($1,$2,$3,$4)
		ON CONFLICT DO NOTHING`, op.OpID, userID, code, saved); err != nil {
		return res, err
	}
	return res, nil
}

// call thực thi một request trong cùng tiến trình, với token của người gọi.
func (h *Handler) call(c *gin.Context, method, path string, body []byte) (int, json.RawMessage) {
	req, err := http.NewRequestWithContext(c.Request.Context(), method, path, bytes.NewReader(body))
	if err != nil {
		return http.StatusInternalServerError, nil
	}
	req.Header.Set("Authorization", c.GetHeader("Authorization"))
	req.Header.Set("Content-Type", "application/json")
	if v := c.GetHeader("X-App-Version"); v != "" {
		req.Header.Set("X-App-Version", v)
	}
	rec := httptest.NewRecorder()
	h.router.ServeHTTP(rec, req)
	out := rec.Body.Bytes()
	if !json.Valid(out) {
		out = nil
	}
	return rec.Code, out
}

// ---------------------------------------------------------------------------
// Pull
// ---------------------------------------------------------------------------

type Change struct {
	Type    string          `json:"type"`
	ID      uuid.UUID       `json:"id"`
	Version int64           `json:"version"`
	Deleted bool            `json:"deleted,omitempty"`
	Data    json.RawMessage `json:"data,omitempty"`
}

// changeSQL liệt kê bản ghi gốc có thay đổi (ở chính nó hoặc ở bản ghi con) sau con trỏ.
const changeSQL = `
WITH c(kind, root_id, parent_id, version, updated_at) AS (
	SELECT 'orchard', id, NULL::uuid, version, updated_at FROM orchards WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'orchard', orchard_id, NULL, version, updated_at FROM orchard_blocks WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'orchard_block', id, orchard_id, version, updated_at FROM orchard_blocks WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'orchard_block', t.block_id, b.orchard_id, t.version, t.updated_at FROM block_tree_counts t
		JOIN orchard_blocks b ON b.id=t.block_id WHERE t.farm_id=$1 AND t.version>$2
	UNION ALL SELECT 'orchard', b.orchard_id, NULL, t.version, t.updated_at FROM block_tree_counts t
		JOIN orchard_blocks b ON b.id=t.block_id WHERE t.farm_id=$1 AND t.version>$2
	UNION ALL SELECT 'orchard', orchard_id, NULL, version, updated_at FROM crop_cycles WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'crop_cycle', id, NULL, version, updated_at FROM crop_cycles WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'crop_cycle', crop_cycle_id, NULL, version, updated_at FROM growth_stages WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'product', id, NULL, version, updated_at FROM products WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'product', product_id, NULL, version, updated_at FROM unit_conversions WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'product', product_id, NULL, version, updated_at FROM pesticide_infos WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'product', product_id, NULL, version, updated_at FROM inventory_transactions WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'activity', id, NULL, version, updated_at FROM farm_activities WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'activity', activity_id, NULL, version, updated_at FROM activity_targets WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'activity', activity_id, NULL, version, updated_at FROM activity_products WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'activity', activity_id, NULL, version, updated_at FROM activity_labors WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'activity', ap.activity_id, NULL, it.version, it.updated_at FROM inventory_transactions it
		JOIN activity_products ap ON ap.id=it.source_id WHERE it.source_type='activity_product' AND it.farm_id=$1 AND it.version>$2
	UNION ALL SELECT 'activity', f.source_id, NULL, f.version, f.updated_at FROM financial_transactions f
		WHERE f.source_type='activity' AND f.farm_id=$1 AND f.version>$2
	UNION ALL SELECT 'activity', ap.activity_id, NULL, f.version, f.updated_at FROM financial_transactions f
		JOIN inventory_transactions it ON it.id=f.source_id JOIN activity_products ap ON ap.id=it.source_id
		WHERE f.source_type='inventory_txn' AND it.source_type='activity_product' AND f.farm_id=$1 AND f.version>$2
	UNION ALL SELECT 'finance_txn', id, NULL, version, updated_at FROM financial_transactions
		WHERE source_type='manual' AND farm_id=$1 AND version>$2
	UNION ALL SELECT 'harvest', id, NULL, version, updated_at FROM harvests WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'harvest', harvest_id, NULL, version, updated_at FROM harvest_items WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'sale', id, NULL, version, updated_at FROM sales WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'sale', sale_id, NULL, version, updated_at FROM sale_items WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'sale', sale_id, NULL, version, updated_at FROM payments WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'sale', sale_id, NULL, version, updated_at FROM harvests WHERE sale_id IS NOT NULL AND farm_id=$1 AND version>$2
	UNION ALL SELECT 'task', id, NULL, version, updated_at FROM farm_tasks WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'buyers', farm_id, NULL, version, updated_at FROM buyers WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'suppliers', farm_id, NULL, version, updated_at FROM suppliers WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'warehouses', farm_id, NULL, version, updated_at FROM warehouses WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'catalog', farm_id, NULL, version, updated_at FROM growth_stage_templates WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'catalog', farm_id, NULL, version, updated_at FROM activity_types WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'catalog', farm_id, NULL, version, updated_at FROM product_categories WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'catalog', farm_id, NULL, version, updated_at FROM harvest_grades WHERE farm_id=$1 AND version>$2
	UNION ALL SELECT 'catalog', farm_id, NULL, version, updated_at FROM units WHERE farm_id=$1 AND version>$2
)
SELECT kind, root_id, max(parent_id::text), max(version), bool_or(updated_at > now() - $4::interval)
FROM c WHERE root_id IS NOT NULL GROUP BY kind, root_id ORDER BY max(version) FETCH FIRST $3 ROWS WITH TIES`

// Thứ tự áp dụng trên máy: danh mục trước, rồi bản ghi cha trước bản ghi tham chiếu tới nó.
var typeOrder = map[string]int{
	"catalog": 0, "buyers": 1, "suppliers": 1, "warehouses": 1, "orchard": 2, "orchard_block": 3, "crop_cycle": 4, "product": 5,
	"activity": 6, "harvest": 7, "sale": 8, "finance_txn": 9, "task": 10,
}

func (h *Handler) pull(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	if v := c.Query("schema_version"); v != "" {
		if n, err := strconv.Atoi(v); err != nil || n < MinSchemaVersion {
			httpx.Abort(c, ErrUpgradeRequired)
			return
		}
	}
	cursor, _ := strconv.ParseInt(c.DefaultQuery("cursor", "0"), 10, 64)
	if cursor < 0 {
		cursor = 0
	}
	limit, _ := strconv.Atoi(c.Query("limit"))
	if limit <= 0 {
		limit = defaultLimit
	}
	limit = min(limit, maxLimit)
	changes, next, more, err := h.changes(c, m, cursor, limit)
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, gin.H{"changes": changes, "next_cursor": next, "has_more": more})
}

type candidate struct {
	kind    string
	id      uuid.UUID
	parent  *string
	version int64
	recent  bool
}

func (h *Handler) changes(c *gin.Context, m *farm.Membership, cursor int64, limit int) ([]Change, int64, bool, error) {
	rows, err := h.db.Query(c, changeSQL, m.FarmID, cursor, limit, SettleWindow.String())
	if err != nil {
		return nil, 0, false, err
	}
	var cands []candidate
	for rows.Next() {
		var cd candidate
		if err := rows.Scan(&cd.kind, &cd.id, &cd.parent, &cd.version, &cd.recent); err != nil {
			rows.Close()
			return nil, 0, false, err
		}
		cands = append(cands, cd)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, 0, false, err
	}
	next := cursor
	settled := true
	for _, cd := range cands {
		if cd.recent {
			// Dừng con trỏ ngay trước dòng còn "nóng" đầu tiên; lần kéo sau gửi lại phần này.
			settled = false
			break
		}
		next = cd.version
	}
	if settled && len(cands) > 0 {
		next = cands[len(cands)-1].version
	}
	out := make([]Change, 0, len(cands))
	for _, cd := range cands {
		ch, keep := h.hydrate(c, m, cd)
		if keep {
			out = append(out, ch)
		}
	}
	sortChanges(out)
	// WITH TIES: các bản ghi gốc cùng version luôn nằm chung một trang, nên con trỏ không cắt ngang chúng.
	return out, next, len(cands) >= limit, nil
}

func sortChanges(out []Change) {
	// Ổn định theo loại (cha trước con), trong cùng loại giữ thứ tự version.
	for i := 1; i < len(out); i++ {
		for j := i; j > 0 && typeOrder[out[j].Type] < typeOrder[out[j-1].Type]; j-- {
			out[j], out[j-1] = out[j-1], out[j]
		}
	}
}

// hydrate đọc bản đầy đủ qua endpoint REST của module (cùng phân quyền, ẩn số tiền với công nhân).
func (h *Handler) hydrate(c *gin.Context, m *farm.Membership, cd candidate) (Change, bool) {
	ch := Change{Type: cd.kind, ID: cd.id, Version: cd.version}
	var path string
	switch cd.kind {
	case "orchard":
		path = "/orchards/" + cd.id.String()
	case "orchard_block":
		if cd.parent == nil {
			return ch, false
		}
		path = "/orchards/" + *cd.parent + "/blocks/" + cd.id.String()
	case "crop_cycle":
		path = "/crop-cycles/" + cd.id.String()
	case "product":
		path = "/products/" + cd.id.String()
	case "activity":
		path = "/activities/" + cd.id.String()
	case "harvest":
		path = "/harvests/" + cd.id.String()
	case "sale":
		path = "/sales/" + cd.id.String()
	case "finance_txn":
		path = "/finance/transactions/" + cd.id.String()
	case "task":
		path = "/tasks/" + cd.id.String()
	case "buyers":
		path = "/buyers"
	case "suppliers":
		path = "/suppliers"
	case "warehouses":
		path = "/warehouses"
	case "catalog":
		path = "/catalog"
	default:
		return ch, false
	}
	code, body := h.call(c, http.MethodGet, "/api/v1/farms/"+m.FarmID.String()+path, nil)
	switch {
	case code == http.StatusOK:
		ch.Data = body
		return ch, true
	case code == http.StatusNotFound:
		ch.Deleted = true // tombstone
		return ch, true
	default:
		// 403: vai trò không được xem loại dữ liệu này (vd. công nhân với phiếu bán).
		return ch, false
	}
}
