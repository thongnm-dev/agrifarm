package auth

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const (
	maxFailedLogins   = 5
	failedLoginWindow = 15 * time.Minute
	minPasswordLen    = 8
)

var (
	ErrInvalidCredentials = httpx.NewError(http.StatusUnauthorized, "INVALID_CREDENTIALS", "Số điện thoại hoặc mật khẩu không đúng")
	ErrTooManyAttempts    = httpx.NewError(http.StatusTooManyRequests, "TOO_MANY_ATTEMPTS", "Bạn đã nhập sai quá nhiều lần, vui lòng thử lại sau 15 phút")
	ErrPhoneTaken         = httpx.Conflict("PHONE_TAKEN", "Số điện thoại đã được đăng ký")
	ErrInvalidRefresh     = httpx.NewError(http.StatusUnauthorized, "INVALID_REFRESH_TOKEN", "Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại")
)

type User struct {
	ID        uuid.UUID `json:"id"`
	Phone     string    `json:"phone"`
	FullName  string    `json:"full_name"`
	CreatedAt time.Time `json:"created_at"`
}

type Tokens struct {
	AccessToken      string    `json:"access_token"`
	AccessExpiresAt  time.Time `json:"access_expires_at"`
	RefreshToken     string    `json:"refresh_token"`
	RefreshExpiresAt time.Time `json:"refresh_expires_at"`
}

type Session struct {
	User   User   `json:"user"`
	Tokens Tokens `json:"tokens"`
}

type Service struct {
	db         *pgxpool.Pool
	issuer     *TokenIssuer
	refreshTTL time.Duration
	now        func() time.Time
}

func NewService(db *pgxpool.Pool, issuer *TokenIssuer, refreshTTL time.Duration) *Service {
	return &Service{db: db, issuer: issuer, refreshTTL: refreshTTL, now: time.Now}
}

type RegisterInput struct {
	Phone          string `json:"phone"`
	Password       string `json:"password"`
	FullName       string `json:"full_name"`
	PrivacyConsent bool   `json:"privacy_consent"`
}

func (s *Service) Register(ctx context.Context, in RegisterInput) (*Session, error) {
	phone, err := NormalizePhone(in.Phone)
	if err != nil {
		return nil, httpx.Validation("Số điện thoại không hợp lệ", map[string]string{"phone": "invalid"})
	}
	name := strings.TrimSpace(in.FullName)
	if name == "" {
		return nil, httpx.Validation("Vui lòng nhập họ tên", map[string]string{"full_name": "required"})
	}
	if len([]rune(in.Password)) < minPasswordLen {
		return nil, httpx.Validation("Mật khẩu cần ít nhất 8 ký tự", map[string]string{"password": "too_short"})
	}
	// Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15: cần đồng ý trước khi lưu dữ liệu.
	if !in.PrivacyConsent {
		return nil, httpx.Validation("Vui lòng đồng ý với chính sách quyền riêng tư", map[string]string{"privacy_consent": "required"})
	}
	hash, err := HashPassword(in.Password)
	if err != nil {
		return nil, err
	}
	u := User{ID: uuid.New(), Phone: phone, FullName: name}
	var sess *Session
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `INSERT INTO users (id, phone, password_hash, full_name, privacy_consent_at)
			VALUES ($1,$2,$3,$4,now()) RETURNING created_at`, u.ID, u.Phone, hash, u.FullName).Scan(&u.CreatedAt)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return ErrPhoneTaken
			}
			return err
		}
		tokens, err := s.issueTokens(ctx, tx, u.ID, uuid.New())
		if err != nil {
			return err
		}
		sess = &Session{User: u, Tokens: *tokens}
		return nil
	})
	return sess, err
}

type LoginInput struct {
	Phone    string `json:"phone"`
	Password string `json:"password"`
}

func (s *Service) Login(ctx context.Context, in LoginInput) (*Session, error) {
	phone, err := NormalizePhone(in.Phone)
	if err != nil {
		return nil, ErrInvalidCredentials
	}
	var failures int
	if err := s.db.QueryRow(ctx, `SELECT count(*) FROM login_attempts
		WHERE phone=$1 AND NOT succeeded AND attempted_at > $2`, phone, s.now().Add(-failedLoginWindow)).Scan(&failures); err != nil {
		return nil, err
	}
	if failures >= maxFailedLogins {
		return nil, ErrTooManyAttempts
	}

	var u User
	var hash string
	err = s.db.QueryRow(ctx, `SELECT id, phone, full_name, created_at, password_hash FROM users
		WHERE phone=$1 AND deleted_at IS NULL`, phone).Scan(&u.ID, &u.Phone, &u.FullName, &u.CreatedAt, &hash)
	ok := false
	switch {
	case errors.Is(err, pgx.ErrNoRows):
		// Vẫn băm để thời gian phản hồi không lộ việc số điện thoại có tồn tại hay không.
		_, _ = HashPassword(in.Password)
	case err != nil:
		return nil, err
	default:
		ok, err = VerifyPassword(in.Password, hash)
		if err != nil {
			return nil, err
		}
	}
	if _, err := s.db.Exec(ctx, `INSERT INTO login_attempts (phone, succeeded) VALUES ($1,$2)`, phone, ok); err != nil {
		return nil, err
	}
	if !ok {
		return nil, ErrInvalidCredentials
	}
	var sess *Session
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tokens, err := s.issueTokens(ctx, tx, u.ID, uuid.New())
		if err != nil {
			return err
		}
		sess = &Session{User: u, Tokens: *tokens}
		return nil
	})
	return sess, err
}

// Refresh xoay vòng refresh token. Nếu một token đã bị thay thế được dùng lại
// (dấu hiệu bị đánh cắp), toàn bộ họ token đó bị thu hồi.
func (s *Service) Refresh(ctx context.Context, plain string) (*Tokens, error) {
	var out *Tokens
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var id, userID, family uuid.UUID
		var expires time.Time
		var revoked *time.Time
		err := tx.QueryRow(ctx, `SELECT rt.id, rt.user_id, rt.family_id, rt.expires_at, rt.revoked_at
			FROM refresh_tokens rt JOIN users u ON u.id = rt.user_id
			WHERE rt.token_hash=$1 AND u.deleted_at IS NULL FOR UPDATE OF rt`, hashToken(plain)).
			Scan(&id, &userID, &family, &expires, &revoked)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrInvalidRefresh
		}
		if err != nil {
			return err
		}
		if revoked != nil {
			return errReuseDetected
		}
		if s.now().After(expires) {
			return ErrInvalidRefresh
		}
		tokens, err := s.issueTokens(ctx, tx, userID, family)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE refresh_tokens SET revoked_at=now(),
			replaced_by=(SELECT id FROM refresh_tokens WHERE token_hash=$2) WHERE id=$1`, id, hashToken(tokens.RefreshToken)); err != nil {
			return err
		}
		out = tokens
		return nil
	})
	if errors.Is(err, errReuseDetected) {
		// Transaction đã rollback; thu hồi họ token trong một lệnh riêng.
		_, _ = s.db.Exec(ctx, `UPDATE refresh_tokens SET revoked_at=now() WHERE family_id =
			(SELECT family_id FROM refresh_tokens WHERE token_hash=$1) AND revoked_at IS NULL`, hashToken(plain))
		return nil, ErrInvalidRefresh
	}
	return out, err
}

var errReuseDetected = errors.New("refresh token reuse detected")

// Logout thu hồi họ token của refresh token được gửi lên.
func (s *Service) Logout(ctx context.Context, plain string) error {
	_, err := s.db.Exec(ctx, `UPDATE refresh_tokens SET revoked_at=now() WHERE family_id =
		(SELECT family_id FROM refresh_tokens WHERE token_hash=$1) AND revoked_at IS NULL`, hashToken(plain))
	return err
}

func (s *Service) Me(ctx context.Context, userID uuid.UUID) (*User, error) {
	var u User
	err := s.db.QueryRow(ctx, `SELECT id, phone, full_name, created_at FROM users
		WHERE id=$1 AND deleted_at IS NULL`, userID).Scan(&u.ID, &u.Phone, &u.FullName, &u.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrUnauthorized
	}
	return &u, err
}

func (s *Service) issueTokens(ctx context.Context, tx pgx.Tx, userID, family uuid.UUID) (*Tokens, error) {
	access, accessExp, err := s.issuer.Issue(userID)
	if err != nil {
		return nil, err
	}
	plain, hash, err := newRefreshToken()
	if err != nil {
		return nil, err
	}
	refreshExp := s.now().Add(s.refreshTTL)
	if _, err := tx.Exec(ctx, `INSERT INTO refresh_tokens (id, user_id, family_id, token_hash, expires_at)
		VALUES ($1,$2,$3,$4,$5)`, uuid.New(), userID, family, hash, refreshExp); err != nil {
		return nil, err
	}
	return &Tokens{AccessToken: access, AccessExpiresAt: accessExp, RefreshToken: plain, RefreshExpiresAt: refreshExp}, nil
}
