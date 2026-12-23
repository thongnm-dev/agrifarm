package auth

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"errors"
	"fmt"
	"log/slog"
	"math/big"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const (
	otpTTL         = 5 * time.Minute
	otpResendAfter = time.Minute
	otpWindow      = 24 * time.Hour
	otpMaxPerPhone = 5
	otpMaxAttempts = 5
	otpSendTimeout = 30 * time.Second
)

var (
	// Không dùng 401: app hiểu 401 là phiên hết hạn.
	ErrWrongPassword  = httpx.NewError(http.StatusUnprocessableEntity, "WRONG_PASSWORD", "Mật khẩu hiện tại không đúng")
	ErrOTPUnavailable = httpx.NewError(http.StatusServiceUnavailable, "OTP_UNAVAILABLE", "Hiện chưa gửi được mã xác nhận, vui lòng thử lại sau")
	ErrOTPTooSoon     = httpx.NewError(http.StatusTooManyRequests, "OTP_TOO_SOON", "Vừa gửi mã xong, vui lòng đợi 1 phút rồi gửi lại")
	ErrOTPLimit       = httpx.NewError(http.StatusTooManyRequests, "OTP_LIMIT", "Số này đã nhận quá nhiều mã trong ngày, vui lòng thử lại vào ngày mai")
	ErrOTPInvalid     = httpx.NewError(http.StatusUnprocessableEntity, "OTP_INVALID", "Mã không đúng hoặc đã hết hạn. Hãy kiểm tra lại hoặc gửi mã mới")
)

// WithCodeSender bật đặt lại mật khẩu bằng OTP. secret dùng để băm mã trước khi lưu.
func (s *Service) WithCodeSender(sender CodeSender, secret []byte, log *slog.Logger) *Service {
	s.sender, s.otpSecret, s.log = sender, secret, log
	return s
}

func checkNewPassword(p string) error {
	if len([]rune(p)) < minPasswordLen {
		return httpx.Validation("Mật khẩu cần ít nhất 8 ký tự", map[string]string{"new_password": "too_short"})
	}
	return nil
}

func (s *Service) tooManyFailures(ctx context.Context, phone string) error {
	var failures int
	if err := s.db.QueryRow(ctx, `SELECT count(*) FROM login_attempts
		WHERE phone=$1 AND NOT succeeded AND attempted_at > $2`, phone, s.now().Add(-failedLoginWindow)).Scan(&failures); err != nil {
		return err
	}
	if failures >= maxFailedLogins {
		return ErrTooManyAttempts
	}
	return nil
}

// ConfirmPassword hỏi lại mật khẩu trước thao tác nhạy cảm. Nhập sai được tính chung với đăng nhập sai.
func (s *Service) ConfirmPassword(ctx context.Context, userID uuid.UUID, password string) error {
	var phone, hash string
	err := s.db.QueryRow(ctx, `SELECT phone, password_hash FROM users WHERE id=$1 AND deleted_at IS NULL`, userID).Scan(&phone, &hash)
	if errors.Is(err, pgx.ErrNoRows) {
		return httpx.ErrUnauthorized
	}
	if err != nil {
		return err
	}
	if err := s.tooManyFailures(ctx, phone); err != nil {
		return err
	}
	ok, err := VerifyPassword(password, hash)
	if err != nil {
		return err
	}
	if !ok {
		if _, err := s.db.Exec(ctx, `INSERT INTO login_attempts (phone, succeeded) VALUES ($1,false)`, phone); err != nil {
			return err
		}
		return ErrWrongPassword
	}
	return nil
}

type ChangePasswordInput struct {
	CurrentPassword string `json:"current_password"`
	NewPassword     string `json:"new_password"`
}

// ChangePassword đổi mật khẩu khi đang đăng nhập. Mọi máy khác bị đăng xuất, máy này nhận phiên mới.
func (s *Service) ChangePassword(ctx context.Context, userID uuid.UUID, in ChangePasswordInput) (*Session, error) {
	if err := checkNewPassword(in.NewPassword); err != nil {
		return nil, err
	}
	if err := s.ConfirmPassword(ctx, userID, in.CurrentPassword); err != nil {
		return nil, err
	}
	if in.NewPassword == in.CurrentPassword {
		return nil, httpx.Validation("Mật khẩu mới phải khác mật khẩu hiện tại", map[string]string{"new_password": "same"})
	}
	hash, err := HashPassword(in.NewPassword)
	if err != nil {
		return nil, err
	}
	var sess *Session
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		sess, err = s.setPassword(ctx, tx, userID, hash)
		return err
	})
	return sess, err
}

// setPassword lưu mật khẩu mới, thu hồi mọi phiên cũ, bỏ các lần nhập sai và cấp phiên mới.
func (s *Service) setPassword(ctx context.Context, tx pgx.Tx, userID uuid.UUID, hash string) (*Session, error) {
	var u User
	err := tx.QueryRow(ctx, `UPDATE users SET password_hash=$2, updated_at=now() WHERE id=$1 AND deleted_at IS NULL
		RETURNING id, phone, full_name, created_at`, userID, hash).Scan(&u.ID, &u.Phone, &u.FullName, &u.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrUnauthorized
	}
	if err != nil {
		return nil, err
	}
	if _, err := tx.Exec(ctx, `UPDATE refresh_tokens SET revoked_at=now() WHERE user_id=$1 AND revoked_at IS NULL`, u.ID); err != nil {
		return nil, err
	}
	if _, err := tx.Exec(ctx, `DELETE FROM login_attempts WHERE phone=$1 AND NOT succeeded`, u.Phone); err != nil {
		return nil, err
	}
	// Mã đã gửi trước đó không còn dùng được sau khi đổi mật khẩu.
	if _, err := tx.Exec(ctx, `UPDATE password_resets SET used_at=now() WHERE phone=$1 AND used_at IS NULL`, u.Phone); err != nil {
		return nil, err
	}
	tokens, err := s.issueTokens(ctx, tx, u.ID, uuid.New())
	if err != nil {
		return nil, err
	}
	return &Session{User: u, Tokens: *tokens}, nil
}

type OTPInput struct {
	Phone string `json:"phone"`
}

type OTPSent struct {
	ExpiresIn   int `json:"expires_in"`
	ResendAfter int `json:"resend_after"`
}

func (s *Service) hashCode(id uuid.UUID, code string) []byte {
	m := hmac.New(sha256.New, s.otpSecret)
	m.Write(id[:])
	m.Write([]byte(code))
	return m.Sum(nil)
}

// RequestReset gửi mã đặt lại mật khẩu. Trả lời giống nhau dù số có tài khoản hay không,
// và gửi ở nền để thời gian phản hồi cũng không cho biết điều đó.
func (s *Service) RequestReset(ctx context.Context, in OTPInput) (*OTPSent, error) {
	if s.sender == nil {
		return nil, ErrOTPUnavailable
	}
	phone, err := NormalizePhone(in.Phone)
	if err != nil {
		return nil, httpx.Validation("Số điện thoại không hợp lệ", map[string]string{"phone": "invalid"})
	}
	n, err := rand.Int(rand.Reader, big.NewInt(1_000_000))
	if err != nil {
		return nil, err
	}
	code := fmt.Sprintf("%06d", n)
	id, now := uuid.New(), s.now()
	var userID *uuid.UUID
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		// Hai yêu cầu cùng lúc cho một số không vượt qua giới hạn được.
		if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('otp:' || $1, 0))`, phone); err != nil {
			return err
		}
		var sent int
		var last *time.Time
		if err := tx.QueryRow(ctx, `SELECT count(*), max(created_at) FROM password_resets WHERE phone=$1 AND created_at > $2`,
			phone, now.Add(-otpWindow)).Scan(&sent, &last); err != nil {
			return err
		}
		if last != nil && now.Sub(*last) < otpResendAfter {
			return ErrOTPTooSoon
		}
		if sent >= otpMaxPerPhone {
			return ErrOTPLimit
		}
		if err := tx.QueryRow(ctx, `SELECT (SELECT id FROM users WHERE phone=$1 AND deleted_at IS NULL)`, phone).Scan(&userID); err != nil {
			return err
		}
		// Bản ghi cũ hơn cửa sổ giới hạn không còn tác dụng.
		if _, err := tx.Exec(ctx, `DELETE FROM password_resets WHERE created_at < $1`, now.Add(-otpWindow)); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `INSERT INTO password_resets (id, phone, user_id, code_hash, expires_at, created_at)
			VALUES ($1,$2,$3,$4,$5,$6)`, id, phone, userID, s.hashCode(id, code), now.Add(otpTTL), now)
		return err
	})
	if err != nil {
		return nil, err
	}
	if userID != nil {
		go func() {
			// Không dùng ctx: gin tái sử dụng nó khi request kết thúc.
			sendCtx, cancel := context.WithTimeout(context.Background(), otpSendTimeout)
			defer cancel()
			if err := s.sender.SendCode(sendCtx, phone, code, otpTTL); err != nil {
				s.log.Error("send otp", "error", err)
			}
		}()
	}
	return &OTPSent{ExpiresIn: int(otpTTL.Seconds()), ResendAfter: int(otpResendAfter.Seconds())}, nil
}

type ResetPasswordInput struct {
	Phone       string `json:"phone"`
	Code        string `json:"code"`
	NewPassword string `json:"new_password"`
}

// ResetPassword đổi mật khẩu bằng mã OTP mới nhất của số điện thoại rồi đăng nhập luôn.
func (s *Service) ResetPassword(ctx context.Context, in ResetPasswordInput) (*Session, error) {
	phone, err := NormalizePhone(in.Phone)
	if err != nil {
		return nil, ErrOTPInvalid
	}
	if err := checkNewPassword(in.NewPassword); err != nil {
		return nil, err
	}
	// Tăng số lần thử trong một lệnh riêng, trước khi so mã: thử sai hay thử song song đều bị đếm.
	var id uuid.UUID
	var userID *uuid.UUID
	var want []byte
	err = s.db.QueryRow(ctx, `UPDATE password_resets SET attempts=attempts+1
		WHERE id=(SELECT id FROM password_resets WHERE phone=$1 ORDER BY created_at DESC LIMIT 1)
			AND used_at IS NULL AND expires_at > $2 AND attempts < $3
		RETURNING id, user_id, code_hash`, phone, s.now(), otpMaxAttempts).Scan(&id, &userID, &want)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrOTPInvalid
	}
	if err != nil {
		return nil, err
	}
	if !hmac.Equal(want, s.hashCode(id, strings.TrimSpace(in.Code))) || userID == nil {
		return nil, ErrOTPInvalid
	}
	hash, err := HashPassword(in.NewPassword)
	if err != nil {
		return nil, err
	}
	var sess *Session
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE password_resets SET used_at=now() WHERE id=$1 AND used_at IS NULL`, id)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return ErrOTPInvalid
		}
		sess, err = s.setPassword(ctx, tx, *userID, hash)
		return err
	})
	return sess, err
}
