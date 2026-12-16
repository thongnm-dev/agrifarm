// Package farm quản lý trang trại, thành viên và phân quyền theo trang trại.
package farm

import (
	"context"
	"errors"
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Role string

const (
	RoleOwner   Role = "OWNER"
	RoleManager Role = "MANAGER"
	RoleWorker  Role = "WORKER"
	RoleViewer  Role = "VIEWER"
)

// Permission là quyền thao tác ở mức trang trại (ADR mục 5, bảng vai trò).
type Permission int

const (
	PermRead        Permission = iota // xem dữ liệu canh tác
	PermWriteDraft                    // ghi bản nháp
	PermConfirm                       // xác nhận bản ghi, quản lý vườn
	PermViewFinance                   // xem số tiền
	PermManageFarm                    // thành viên, gộp danh mục, khóa sổ
)

func (r Role) Can(p Permission) bool {
	switch r {
	case RoleOwner:
		return true
	case RoleManager:
		return p != PermManageFarm
	case RoleWorker:
		return p == PermRead || p == PermWriteDraft
	case RoleViewer:
		return p == PermRead || p == PermViewFinance
	}
	return false
}

type Membership struct {
	FarmID uuid.UUID
	UserID uuid.UUID
	Role   Role
	// CanIrrigate: được bật/tắt bơm và đổi cấu hình tưới. Chủ trang trại luôn có.
	CanIrrigate bool
}

const membershipKey = "farm.membership"

// RequireMember là middleware cho các route có tham số :farmId. Mọi truy vấn phía sau
// đều lọc theo farm_id này, nên client không thể đọc/ghi dữ liệu của trang trại khác (IDOR).
func RequireMember(db *pgxpool.Pool) gin.HandlerFunc {
	return func(c *gin.Context) {
		farmID, err := uuid.Parse(c.Param("farmId"))
		if err != nil {
			httpx.Abort(c, httpx.ErrNotFound)
			return
		}
		m, err := LoadMembership(c, db, farmID, auth.UserID(c))
		if err != nil {
			httpx.Abort(c, err)
			return
		}
		c.Set(membershipKey, m)
		c.Next()
	}
}

func LoadMembership(ctx context.Context, db *pgxpool.Pool, farmID, userID uuid.UUID) (*Membership, error) {
	m := Membership{FarmID: farmID, UserID: userID}
	err := db.QueryRow(ctx, `SELECT fm.role, fm.can_control_irrigation OR fm.role='OWNER'
		FROM farm_members fm JOIN farms f ON f.id = fm.farm_id
		WHERE fm.farm_id=$1 AND fm.user_id=$2 AND fm.deleted_at IS NULL AND f.deleted_at IS NULL`,
		farmID, userID).Scan(&m.Role, &m.CanIrrigate)
	if errors.Is(err, pgx.ErrNoRows) {
		// Trả 404 thay vì 403 để không lộ sự tồn tại của trang trại.
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &m, nil
}

// Current trả về membership đã được RequireMember nạp.
func Current(c *gin.Context) *Membership {
	v, _ := c.Get(membershipKey)
	m, _ := v.(*Membership)
	return m
}

// Require kiểm tra quyền; ghi lỗi 403 và trả false nếu thiếu quyền.
func Require(c *gin.Context, p Permission) (*Membership, bool) {
	m := Current(c)
	if m == nil || !m.Role.Can(p) {
		httpx.Abort(c, httpx.ErrForbidden)
		return nil, false
	}
	return m, true
}

// RequireIrrigation kiểm tra quyền điều khiển tưới (quyền riêng, không theo vai trò).
// Người xem/kế toán không bao giờ điều khiển được, kể cả khi cờ đang bật.
func RequireIrrigation(c *gin.Context) (*Membership, bool) {
	m := Current(c)
	if m == nil || !m.CanIrrigate || m.Role == RoleViewer {
		httpx.Abort(c, httpx.NewError(http.StatusForbidden, "NO_IRRIGATION_PERMISSION",
			"Bạn chưa được chủ trang trại cấp quyền điều khiển tưới"))
		return nil, false
	}
	return m, true
}
