package auth

import (
	"errors"
	"strings"
)

var ErrInvalidPhone = errors.New("invalid phone number")

// NormalizePhone chuẩn hóa số di động Việt Nam về dạng +84xxxxxxxxx.
// Chấp nhận 0xxxxxxxxx, 84xxxxxxxxx, +84xxxxxxxxx, có thể có dấu cách, chấm, gạch.
func NormalizePhone(raw string) (string, error) {
	var b strings.Builder
	for i, r := range strings.TrimSpace(raw) {
		switch {
		case r >= '0' && r <= '9':
			b.WriteRune(r)
		case r == '+' && i == 0:
		case r == ' ' || r == '.' || r == '-':
		default:
			return "", ErrInvalidPhone
		}
	}
	digits := b.String()
	switch {
	case strings.HasPrefix(digits, "84"):
		digits = digits[2:]
	case strings.HasPrefix(digits, "0"):
		digits = digits[1:]
	}
	// Số di động Việt Nam: 9 chữ số sau mã quốc gia, bắt đầu bằng 3, 5, 7, 8 hoặc 9.
	if len(digits) != 9 || !strings.ContainsRune("35789", rune(digits[0])) {
		return "", ErrInvalidPhone
	}
	return "+84" + digits, nil
}
