package auth

import (
	"context"
	"log/slog"
	"time"
)

// CodeSender gửi mã OTP tới số điện thoại (dạng +84...). Mỗi nhà cung cấp SMS/Zalo là một cài đặt.
type CodeSender interface {
	SendCode(ctx context.Context, phone, code string, ttl time.Duration) error
}

// LogSender ghi mã ra log máy chủ thay vì gửi đi. Chỉ dùng khi phát triển (OTP_SENDER=log).
type LogSender struct{ Log *slog.Logger }

func (s LogSender) SendCode(_ context.Context, phone, code string, ttl time.Duration) error {
	s.Log.Warn("otp code (development only)", "phone", phone, "code", code, "ttl", ttl.String())
	return nil
}
