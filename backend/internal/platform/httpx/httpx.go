// Package httpx chứa định dạng lỗi và tiện ích HTTP dùng chung.
package httpx

import (
	"errors"
	"net/http"

	"github.com/gin-gonic/gin"
)

// Error là lỗi nghiệp vụ có mã ổn định để client hiển thị thông báo tiếng Việt.
type Error struct {
	Status  int    `json:"-"`
	Code    string `json:"code"`
	Message string `json:"message"`
	Details any    `json:"details,omitempty"`
}

func (e *Error) Error() string { return e.Code + ": " + e.Message }

func NewError(status int, code, msg string) *Error {
	return &Error{Status: status, Code: code, Message: msg}
}

var (
	ErrUnauthorized = NewError(http.StatusUnauthorized, "UNAUTHORIZED", "Phiên đăng nhập không hợp lệ")
	ErrForbidden    = NewError(http.StatusForbidden, "FORBIDDEN", "Bạn không có quyền thực hiện thao tác này")
	ErrNotFound     = NewError(http.StatusNotFound, "NOT_FOUND", "Không tìm thấy dữ liệu")
)

func Validation(msg string, details any) *Error {
	return &Error{Status: http.StatusUnprocessableEntity, Code: "VALIDATION_FAILED", Message: msg, Details: details}
}

func Conflict(code, msg string) *Error {
	return NewError(http.StatusConflict, code, msg)
}

// Abort ghi lỗi ra response. Lỗi không phải *Error được che thành lỗi 500.
func Abort(c *gin.Context, err error) {
	var he *Error
	if errors.As(err, &he) {
		c.AbortWithStatusJSON(he.Status, gin.H{"error": he})
		return
	}
	_ = c.Error(err)
	c.AbortWithStatusJSON(http.StatusInternalServerError, gin.H{"error": NewError(500, "INTERNAL", "Đã có lỗi xảy ra, vui lòng thử lại")})
}

// Bind đọc JSON body; trả lỗi VALIDATION_FAILED nếu sai định dạng.
func Bind(c *gin.Context, dst any) bool {
	if err := c.ShouldBindJSON(dst); err != nil {
		Abort(c, Validation("Dữ liệu gửi lên không hợp lệ", err.Error()))
		return false
	}
	return true
}
