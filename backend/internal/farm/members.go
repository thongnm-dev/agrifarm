package farm

import (
	"context"
	"encoding/json"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Member là một người trong trang trại (WF Thành viên và phân quyền).
type Member struct {
	ID          uuid.UUID `json:"id"`
	UserID      uuid.UUID `json:"user_id"`
	FullName    string    `json:"full_name"`
	Phone       string    `json:"phone"`
	Role        Role      `json:"role"`
	CanIrrigate bool      `json:"can_control_irrigation"`
	IsMe        bool      `json:"is_me"`
	JoinedAt    time.Time `json:"joined_at"`
	Version     int64     `json:"version"`
}

// Invitation là lời mời đang chờ, gửi theo số điện thoại.
type Invitation struct {
	ID          uuid.UUID  `json:"id"`
	FarmID      uuid.UUID  `json:"farm_id"`
	FarmName    string     `json:"farm_name,omitempty"`
	Phone       string     `json:"phone"`
	FullName    *string    `json:"full_name"`
	Role        Role       `json:"role"`
	Status      string     `json:"status"`
	InvitedBy   string     `json:"invited_by"`
	CreatedAt   time.Time  `json:"created_at"`
	RespondedAt *time.Time `json:"responded_at,omitempty"`
}

type MemberList struct {
	Members     []Member     `json:"members"`
	Invitations []Invitation `json:"invitations"`
}

var (
	ErrAlreadyMember = httpx.Conflict("ALREADY_MEMBER", "Số điện thoại này đã là thành viên của trang trại")
	ErrOwnerFixed    = httpx.Conflict("OWNER_FIXED", "Không thể đổi vai trò hoặc xóa chủ trang trại")
	ErrSelfChange    = httpx.Conflict("SELF_CHANGE", "Bạn không thể tự đổi vai trò của mình")
	ErrInviteClosed  = httpx.Conflict("INVITATION_CLOSED", "Lời mời đã được xử lý hoặc đã bị thu hồi")
)

// assignableRole: chủ trang trại chỉ có một và không được mời thêm.
func assignableRole(r Role) bool { return r == RoleManager || r == RoleWorker || r == RoleViewer }

var errRole = httpx.Validation("Vai trò không hợp lệ", map[string]string{"role": "invalid"})

func audit(ctx context.Context, tx pgx.Tx, farmID, userID uuid.UUID, action, entity string, id uuid.UUID, payload any) error {
	b, _ := json.Marshal(payload)
	_, err := tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
		VALUES ($1,$2,$3,$4,$5,$6)`, farmID, userID, action, entity, id, b)
	return err
}

func (s *Service) ListMembers(ctx context.Context, m *Membership) (*MemberList, error) {
	rows, err := s.db.Query(ctx, `SELECT fm.id, fm.user_id, u.full_name, u.phone, fm.role, fm.can_control_irrigation OR fm.role='OWNER',
		fm.created_at, fm.version
		FROM farm_members fm JOIN users u ON u.id = fm.user_id
		WHERE fm.farm_id=$1 AND fm.deleted_at IS NULL
		ORDER BY CASE fm.role WHEN 'OWNER' THEN 0 WHEN 'MANAGER' THEN 1 WHEN 'WORKER' THEN 2 ELSE 3 END, u.full_name`, m.FarmID)
	if err != nil {
		return nil, err
	}
	members, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Member, error) {
		var x Member
		err := r.Scan(&x.ID, &x.UserID, &x.FullName, &x.Phone, &x.Role, &x.CanIrrigate, &x.JoinedAt, &x.Version)
		x.IsMe = x.UserID == m.UserID
		return x, err
	})
	if err != nil {
		return nil, err
	}
	invs, err := s.queryInvitations(ctx, `WHERE i.farm_id=$1 AND i.status='PENDING' ORDER BY i.created_at`, m.FarmID)
	if err != nil {
		return nil, err
	}
	// Công nhân và người xem không cần số điện thoại của người khác.
	if !m.Role.Can(PermConfirm) {
		for i := range members {
			if !members[i].IsMe {
				members[i].Phone = ""
			}
		}
		invs = []Invitation{}
	}
	return &MemberList{Members: members, Invitations: invs}, nil
}

func (s *Service) queryInvitations(ctx context.Context, where string, args ...any) ([]Invitation, error) {
	rows, err := s.db.Query(ctx, `SELECT i.id, i.farm_id, f.name, i.phone, i.full_name, i.role, i.status, u.full_name,
		i.created_at, i.responded_at
		FROM farm_invitations i JOIN farms f ON f.id = i.farm_id JOIN users u ON u.id = i.invited_by `+where, args...)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Invitation, error) {
		var x Invitation
		err := r.Scan(&x.ID, &x.FarmID, &x.FarmName, &x.Phone, &x.FullName, &x.Role, &x.Status, &x.InvitedBy,
			&x.CreatedAt, &x.RespondedAt)
		return x, err
	})
}

type InviteInput struct {
	ID       uuid.UUID `json:"id"`
	Phone    string    `json:"phone"`
	FullName string    `json:"full_name"`
	Role     Role      `json:"role"`
}

// Invite tạo lời mời. Mời lại cùng số khi lời mời cũ còn chờ thì cập nhật vai trò.
func (s *Service) Invite(ctx context.Context, m *Membership, in InviteInput) (*Invitation, error) {
	phone, err := auth.NormalizePhone(in.Phone)
	if err != nil {
		return nil, httpx.Validation("Số điện thoại không hợp lệ", map[string]string{"phone": "invalid"})
	}
	if !assignableRole(in.Role) {
		return nil, errRole
	}
	if in.ID == uuid.Nil {
		in.ID = uuid.New()
	}
	var name *string
	if n := strings.TrimSpace(in.FullName); n != "" {
		name = &n
	}
	var id uuid.UUID
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var member bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM farm_members fm JOIN users u ON u.id=fm.user_id
			WHERE fm.farm_id=$1 AND u.phone=$2 AND fm.deleted_at IS NULL)`, m.FarmID, phone).Scan(&member); err != nil {
			return err
		}
		if member {
			return ErrAlreadyMember
		}
		err := tx.QueryRow(ctx, `INSERT INTO farm_invitations (id, farm_id, phone, full_name, role, invited_by)
			VALUES ($1,$2,$3,$4,$5,$6)
			ON CONFLICT (farm_id, phone) WHERE status='PENDING'
			DO UPDATE SET role=EXCLUDED.role, full_name=COALESCE(EXCLUDED.full_name, farm_invitations.full_name), updated_at=now()
			RETURNING id`, in.ID, m.FarmID, phone, name, in.Role, m.UserID).Scan(&id)
		if err != nil {
			return err
		}
		return audit(ctx, tx, m.FarmID, m.UserID, "INVITE", "farm_invitation", id, map[string]any{"phone": phone, "role": in.Role})
	})
	if err != nil {
		return nil, err
	}
	invs, err := s.queryInvitations(ctx, `WHERE i.id=$1`, id)
	if err != nil || len(invs) == 0 {
		return nil, err
	}
	return &invs[0], nil
}

func (s *Service) RevokeInvitation(ctx context.Context, m *Membership, id uuid.UUID) error {
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE farm_invitations SET status='REVOKED', responded_at=now(), updated_at=now()
			WHERE id=$1 AND farm_id=$2 AND status='PENDING'`, id, m.FarmID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return ErrInviteClosed
		}
		return audit(ctx, tx, m.FarmID, m.UserID, "REVOKE", "farm_invitation", id, nil)
	})
}

type RoleInput struct {
	Role    Role  `json:"role"`
	Version int64 `json:"version"`
}

func (s *Service) lockMember(ctx context.Context, tx pgx.Tx, m *Membership, memberID uuid.UUID) (uuid.UUID, Role, int64, error) {
	var userID uuid.UUID
	var role Role
	var version int64
	err := tx.QueryRow(ctx, `SELECT user_id, role, version FROM farm_members
		WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`, memberID, m.FarmID).Scan(&userID, &role, &version)
	if errors.Is(err, pgx.ErrNoRows) {
		return userID, role, version, httpx.ErrNotFound
	}
	if err != nil {
		return userID, role, version, err
	}
	if role == RoleOwner {
		return userID, role, version, ErrOwnerFixed
	}
	if userID == m.UserID {
		return userID, role, version, ErrSelfChange
	}
	return userID, role, version, nil
}

func (s *Service) ChangeRole(ctx context.Context, m *Membership, memberID uuid.UUID, in RoleInput) error {
	if !assignableRole(in.Role) {
		return errRole
	}
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		_, old, version, err := s.lockMember(ctx, tx, m, memberID)
		if err != nil {
			return err
		}
		if in.Version != 0 && in.Version != version {
			return httpx.Conflict("VERSION_CONFLICT", "Dữ liệu đã bị thay đổi, vui lòng tải lại")
		}
		if _, err := tx.Exec(ctx, `UPDATE farm_members SET role=$2,
			can_control_irrigation = can_control_irrigation AND $2 <> 'VIEWER' WHERE id=$1`, memberID, in.Role); err != nil {
			return err
		}
		return audit(ctx, tx, m.FarmID, m.UserID, "CHANGE_ROLE", "farm_member", memberID, map[string]any{"from": old, "to": in.Role})
	})
}

type IrrigationInput struct {
	Allowed bool `json:"allowed"`
}

// SetIrrigation cấp/thu quyền điều khiển tưới cho một thành viên (không áp dụng cho người xem).
func (s *Service) SetIrrigation(ctx context.Context, m *Membership, memberID uuid.UUID, in IrrigationInput) error {
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		_, role, _, err := s.lockMember(ctx, tx, m, memberID)
		if err != nil {
			return err
		}
		if in.Allowed && role == RoleViewer {
			return httpx.Validation("Người xem không được cấp quyền điều khiển tưới", map[string]string{"role": "viewer"})
		}
		if _, err := tx.Exec(ctx, `UPDATE farm_members SET can_control_irrigation=$2 WHERE id=$1`, memberID, in.Allowed); err != nil {
			return err
		}
		return audit(ctx, tx, m.FarmID, m.UserID, "SET_IRRIGATION", "farm_member", memberID, in)
	})
}

// RemoveMember gỡ người khỏi trang trại. Quyền mất ngay ở request kế tiếp vì
// mọi route đều kiểm tra thành viên; dữ liệu họ đã ghi vẫn giữ nguyên.
func (s *Service) RemoveMember(ctx context.Context, m *Membership, memberID uuid.UUID) error {
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, _, _, err := s.lockMember(ctx, tx, m, memberID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE farm_members SET deleted_at=now() WHERE id=$1`, memberID); err != nil {
			return err
		}
		return audit(ctx, tx, m.FarmID, m.UserID, "REMOVE", "farm_member", memberID, nil)
	})
}

// Leave: thành viên tự rời trang trại. Chủ trang trại không rời được.
func (s *Service) Leave(ctx context.Context, m *Membership) error {
	if m.Role == RoleOwner {
		return ErrOwnerFixed
	}
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var id uuid.UUID
		err := tx.QueryRow(ctx, `UPDATE farm_members SET deleted_at=now()
			WHERE farm_id=$1 AND user_id=$2 AND deleted_at IS NULL RETURNING id`, m.FarmID, m.UserID).Scan(&id)
		if err != nil {
			return err
		}
		return audit(ctx, tx, m.FarmID, m.UserID, "LEAVE", "farm_member", id, nil)
	})
}

func (s *Service) userPhone(ctx context.Context, userID uuid.UUID) (string, error) {
	var phone string
	err := s.db.QueryRow(ctx, `SELECT phone FROM users WHERE id=$1 AND deleted_at IS NULL`, userID).Scan(&phone)
	return phone, err
}

// MyInvitations: lời mời đang chờ gửi tới số điện thoại của người dùng.
func (s *Service) MyInvitations(ctx context.Context, userID uuid.UUID) ([]Invitation, error) {
	phone, err := s.userPhone(ctx, userID)
	if err != nil {
		return nil, err
	}
	return s.queryInvitations(ctx, `WHERE i.phone=$1 AND i.status='PENDING' AND f.deleted_at IS NULL ORDER BY i.created_at`, phone)
}

// RespondInvitation chấp nhận hoặc từ chối. Chỉ người có đúng số điện thoại mới xử lý được.
func (s *Service) RespondInvitation(ctx context.Context, userID, id uuid.UUID, accept bool) (*Farm, error) {
	phone, err := s.userPhone(ctx, userID)
	if err != nil {
		return nil, err
	}
	var farm *Farm
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var farmID uuid.UUID
		var role Role
		var status, invPhone string
		err := tx.QueryRow(ctx, `SELECT farm_id, role, status, phone FROM farm_invitations WHERE id=$1 FOR UPDATE`, id).
			Scan(&farmID, &role, &status, &invPhone)
		if errors.Is(err, pgx.ErrNoRows) || (err == nil && invPhone != phone) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status != "PENDING" {
			return ErrInviteClosed
		}
		next := "DECLINED"
		if accept {
			next = "ACCEPTED"
		}
		if _, err := tx.Exec(ctx, `UPDATE farm_invitations SET status=$2, responded_at=now(), updated_at=now() WHERE id=$1`,
			id, next); err != nil {
			return err
		}
		if !accept {
			return audit(ctx, tx, farmID, userID, "DECLINE", "farm_invitation", id, nil)
		}
		// Từng là thành viên rồi bị gỡ: khôi phục dòng cũ (UNIQUE farm_id, user_id).
		var memberID uuid.UUID
		err = tx.QueryRow(ctx, `INSERT INTO farm_members (id, farm_id, user_id, role) VALUES ($1,$2,$3,$4)
			ON CONFLICT (farm_id, user_id) DO UPDATE SET role=EXCLUDED.role, deleted_at=NULL
			WHERE farm_members.deleted_at IS NOT NULL
			RETURNING id`, uuid.New(), farmID, userID, role).Scan(&memberID)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrAlreadyMember
		}
		if err != nil {
			return err
		}
		if err := audit(ctx, tx, farmID, userID, "ACCEPT", "farm_invitation", id, map[string]any{"member_id": memberID}); err != nil {
			return err
		}
		f := Farm{Role: role}
		err = tx.QueryRow(ctx, `SELECT id, name, currency, timezone, version, created_at, updated_at FROM farms WHERE id=$1`, farmID).
			Scan(&f.ID, &f.Name, &f.Currency, &f.Timezone, &f.Version, &f.CreatedAt, &f.UpdatedAt)
		farm = &f
		return err
	})
	return farm, err
}
