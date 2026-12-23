// Package account xử lý việc người dùng xóa tài khoản của mình (ADR mục 5, Luật 91/2025/QH15).
package account

import (
	"context"
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// DeletedName thay tên người đã xóa tài khoản trong nhật ký của trang trại khác.
const DeletedName = "Tài khoản đã xóa"

type Service struct {
	db   *pgxpool.Pool
	auth *auth.Service
}

func NewService(db *pgxpool.Pool, a *auth.Service) *Service { return &Service{db: db, auth: a} }

// FarmImpact cho biết điều gì xảy ra với một trang trại khi xóa tài khoản.
type FarmImpact struct {
	ID   uuid.UUID `json:"id"`
	Name string    `json:"name"`
	Role string    `json:"role"`
	// OtherMembers: số người khác đang dùng trang trại. Chủ trang trại phải xử lý họ trước.
	OtherMembers int `json:"other_members"`
	// AutoRules: số vùng đang bật tưới tự động. Luật chạy ngay trên bộ điều khiển, nếu xóa trang trại khi
	// luật còn bật thì máy bơm vẫn tự chạy mà không ai tắt được từ app.
	AutoRules int `json:"auto_rules"`
}

func (f FarmImpact) blocks() bool {
	return f.Role == "OWNER" && (f.OtherMembers > 0 || f.AutoRules > 0)
}

type Preview struct {
	Farms     []FarmImpact `json:"farms"`
	CanDelete bool         `json:"can_delete"`
}

type querier interface {
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
}

func preview(ctx context.Context, q querier, userID uuid.UUID) (*Preview, error) {
	rows, err := q.Query(ctx, `SELECT f.id, f.name, m.role,
			(SELECT count(*) FROM farm_members o WHERE o.farm_id=f.id AND o.user_id<>$1 AND o.deleted_at IS NULL),
			(SELECT count(*) FROM irrigation_rules r WHERE r.farm_id=f.id AND r.enabled AND r.deleted_at IS NULL)
		FROM farm_members m JOIN farms f ON f.id=m.farm_id
		WHERE m.user_id=$1 AND m.deleted_at IS NULL AND f.deleted_at IS NULL ORDER BY f.name`, userID)
	if err != nil {
		return nil, err
	}
	farms, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (FarmImpact, error) {
		var x FarmImpact
		err := r.Scan(&x.ID, &x.Name, &x.Role, &x.OtherMembers, &x.AutoRules)
		return x, err
	})
	if err != nil {
		return nil, err
	}
	p := &Preview{Farms: farms, CanDelete: true}
	if p.Farms == nil {
		p.Farms = []FarmImpact{}
	}
	for _, f := range farms {
		p.CanDelete = p.CanDelete && !f.blocks()
	}
	return p, nil
}

func (s *Service) Preview(ctx context.Context, userID uuid.UUID) (*Preview, error) {
	return preview(ctx, s.db, userID)
}

// Delete xóa tài khoản và mọi trang trại chỉ có một mình người dùng. Bản ghi người dùng đã tạo ở trang trại
// của người khác được giữ lại nhưng không còn tên và số điện thoại.
func (s *Service) Delete(ctx context.Context, userID uuid.UUID, password string) error {
	if err := s.auth.ConfirmPassword(ctx, userID, password); err != nil {
		return err
	}
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var phone string
		if err := tx.QueryRow(ctx, `SELECT phone FROM users WHERE id=$1 AND deleted_at IS NULL FOR UPDATE`, userID).Scan(&phone); err != nil {
			return err
		}
		// Khóa trang trại trước khi đếm thành viên: lời mời được chấp nhận cùng lúc phải đợi.
		if _, err := tx.Exec(ctx, `SELECT 1 FROM farms WHERE owner_id=$1 ORDER BY id FOR UPDATE`, userID); err != nil {
			return err
		}
		p, err := preview(ctx, tx, userID)
		if err != nil {
			return err
		}
		if !p.CanDelete {
			e := httpx.Conflict("ACCOUNT_IN_USE", "Chưa xóa được: trang trại của bạn còn thành viên khác hoặc còn bật tưới tự động")
			e.Details = p
			return e
		}
		rows, err := tx.Query(ctx, `SELECT id FROM farms WHERE owner_id=$1`, userID)
		if err != nil {
			return err
		}
		owned, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
		if err != nil {
			return err
		}
		if err := deleteFarms(ctx, tx, owned); err != nil {
			return err
		}
		return anonymize(ctx, tx, userID, phone)
	})
}

// farmTables: mọi bảng có farm_id, bảng con đứng trước bảng cha. Bảng mới phải được thêm vào đây
// (TestFarmTablesComplete kiểm tra).
var farmTables = []string{
	"ai_conversations", "farm_ai_settings", "spray_advisory_rules", "farm_tasks", "audit_logs", "farm_invitations",
	"iot_alerts", "sensor_readings", "irrigation_runs", "irrigation_commands", "irrigation_rules", "device_events",
	"sensors", "irrigation_zones", "pumps",
	"cost_allocation_shares", "cost_allocations", "supplier_payments", "payments", "inventory_transactions", "financial_transactions",
	"activity_products", "activity_labors", "activity_targets", "farm_activities",
	"harvest_items", "harvests", "sale_items", "sales", "buyers", "harvest_grades",
	"purchase_items", "purchases", "purchase_order_items", "purchase_orders", "suppliers", "product_lots", "warehouses",
	"unit_conversions", "pesticide_infos", "products", "product_categories", "units", "activity_types",
	"growth_stages", "crop_cycles", "growth_stage_templates", "block_tree_counts", "orchard_blocks", "varieties",
	"orchards", "attachments", "farm_members",
}

// FarmTables trả thứ tự xóa để test đối chiếu với CSDL.
func FarmTables() []string { return farmTables }

func deleteFarms(ctx context.Context, tx pgx.Tx, ids []uuid.UUID) error {
	if len(ids) == 0 {
		return nil
	}
	stmts := []string{
		// Thiết bị là hàng đã bán: gỡ khỏi trang trại để kích hoạt lại được, như khi người dùng tự gỡ.
		`UPDATE devices SET farm_id=NULL, name=NULL, orchard_id=NULL, block_id=NULL, claimed_at=NULL, updated_at=now() WHERE farm_id = ANY($1)`,
		`DELETE FROM sensor_calibrations WHERE sensor_id IN (SELECT id FROM sensors WHERE farm_id = ANY($1))`,
		`DELETE FROM irrigation_zone_blocks WHERE zone_id IN (SELECT id FROM irrigation_zones WHERE farm_id = ANY($1))`,
	}
	for _, t := range farmTables {
		stmts = append(stmts, `DELETE FROM `+t+` WHERE farm_id = ANY($1)`)
	}
	stmts = append(stmts, `DELETE FROM farms WHERE id = ANY($1)`)
	for _, q := range stmts {
		if _, err := tx.Exec(ctx, q, ids); err != nil {
			return err
		}
	}
	return nil
}

// anonymize xóa thông tin cá nhân của người dùng, giữ dòng users vì trang trại khác còn tham chiếu.
// Số điện thoại được giải phóng để đăng ký lại từ đầu.
func anonymize(ctx context.Context, tx pgx.Tx, userID uuid.UUID, phone string) error {
	byUser := []string{
		`DELETE FROM refresh_tokens WHERE user_id=$1`,
		`DELETE FROM idempotency_keys WHERE user_id=$1`,
		`DELETE FROM ai_conversations WHERE user_id=$1`,
		`UPDATE farm_tasks SET assignee_id=NULL WHERE assignee_id=$1 AND done_by IS NULL`,
		`UPDATE farm_members SET deleted_at=now() WHERE user_id=$1 AND deleted_at IS NULL`,
	}
	for _, q := range byUser {
		if _, err := tx.Exec(ctx, q, userID); err != nil {
			return err
		}
	}
	byPhone := []string{
		`DELETE FROM password_resets WHERE phone=$1`,
		`DELETE FROM login_attempts WHERE phone=$1`,
		`DELETE FROM farm_invitations WHERE phone=$1`,
		`UPDATE audit_logs SET payload = payload - 'phone' WHERE payload->>'phone'=$1`,
	}
	for _, q := range byPhone {
		if _, err := tx.Exec(ctx, q, phone); err != nil {
			return err
		}
	}
	_, err := tx.Exec(ctx, `UPDATE users SET phone='deleted:' || id::text, full_name=$2, password_hash='', deleted_at=now(), updated_at=now()
		WHERE id=$1`, userID, DeletedName)
	return err
}

type Handler struct{ svc *Service }

func NewHandler(s *Service) *Handler { return &Handler{svc: s} }

func (h *Handler) Register(r *gin.RouterGroup) {
	r.GET("/me/deletion", h.preview)
	r.POST("/me/deletion", h.delete)
}

func (h *Handler) preview(c *gin.Context) {
	p, err := h.svc.Preview(c, auth.UserID(c))
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(http.StatusOK, p)
}

type deleteInput struct {
	Password string `json:"password"`
}

func (h *Handler) delete(c *gin.Context) {
	var in deleteInput
	if !httpx.Bind(c, &in) {
		return
	}
	if err := h.svc.Delete(c, auth.UserID(c), in.Password); err != nil {
		httpx.Abort(c, err)
		return
	}
	c.Status(http.StatusNoContent)
}
