// Package dbutil chứa các tiện ích truy vấn dùng chung giữa các module:
// kiểm tra UUID do client sinh và khóa ngoại theo trang trại (ADR-016), ngày theo giờ Việt Nam.
package dbutil

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrIDTaken  = httpx.Conflict("ID_TAKEN", "Mã định danh đã được dùng cho bản ghi khác")
	ErrVersion  = httpx.Conflict("VERSION_CONFLICT", "Dữ liệu đã được thay đổi ở nơi khác, vui lòng tải lại")
	ErrNotDraft = httpx.Conflict("NOT_DRAFT", "Bản ghi đã xác nhận hoặc đã hủy, không sửa được. Hãy hủy và tạo bản mới")
)

// Queryer là phần chung của pool và transaction.
type Queryer interface {
	QueryRow(context.Context, string, ...any) pgx.Row
}

// ClaimID kiểm tra UUID do client sinh. existed=true nếu bản ghi đã có trong cùng trang trại
// (thao tác tạo được gửi lại sau khi mất phản hồi: trả bản hiện có, không ghi đè).
// UUID đã tồn tại ở trang trại khác bị từ chối.
func ClaimID(ctx context.Context, q Queryer, table string, farmID, id uuid.UUID) (existed bool, err error) {
	var owner uuid.UUID
	err = q.QueryRow(ctx, `SELECT farm_id FROM `+pgx.Identifier{table}.Sanitize()+` WHERE id=$1`, id).Scan(&owner)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if owner != farmID {
		return false, ErrIDTaken
	}
	return true, nil
}

// EnsureInFarm kiểm tra khóa ngoại do client gửi thuộc cùng trang trại (chống IDOR).
func EnsureInFarm(ctx context.Context, q Queryer, table string, farmID, id uuid.UUID, field string) error {
	var ok bool
	if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM `+pgx.Identifier{table}.Sanitize()+
		` WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL)`, id, farmID).Scan(&ok); err != nil {
		return err
	}
	if !ok {
		return httpx.Validation("Tham chiếu không hợp lệ", map[string]string{field: "not_found"})
	}
	return nil
}

// NZ trả nil cho chuỗi rỗng, ngược lại trả chuỗi đã cắt khoảng trắng.
func NZ(p *string) *string {
	if p == nil || strings.TrimSpace(*p) == "" {
		return nil
	}
	v := strings.TrimSpace(*p)
	return &v
}

// ValidDecimal kiểm tra chuỗi số thập phân dạng "123.45" (rỗng/nil được coi là hợp lệ).
func ValidDecimal(p *string, allowNegative bool) bool {
	v := NZ(p)
	if v == nil {
		return true
	}
	str := *v
	if allowNegative {
		str = strings.TrimPrefix(str, "-")
	}
	if str == "" {
		return false
	}
	dot := false
	for _, r := range str {
		switch {
		case r >= '0' && r <= '9':
		case r == '.' && !dot:
			dot = true
		default:
			return false
		}
	}
	return true
}

// ParsePositive đọc số dương; trả lỗi nếu không hợp lệ hoặc <= 0.
func ParsePositive(s string) (decimal.Decimal, bool) {
	d, err := decimal.NewFromString(strings.TrimSpace(s))
	if err != nil || !d.IsPositive() {
		return decimal.Zero, false
	}
	return d, true
}

// VNLocation là múi giờ Asia/Ho_Chi_Minh.
var VNLocation = func() *time.Location {
	loc, err := time.LoadLocation("Asia/Ho_Chi_Minh")
	if err != nil {
		return time.FixedZone("ICT", 7*3600)
	}
	return loc
}()

// Today trả ngày hôm nay theo giờ Việt Nam dạng YYYY-MM-DD.
func Today(now time.Time) string { return now.In(VNLocation).Format(time.DateOnly) }

// ValidDate kiểm tra chuỗi ngày YYYY-MM-DD.
func ValidDate(s string) bool {
	_, err := time.Parse(time.DateOnly, s)
	return err == nil
}

// RoundVND làm tròn về VND nguyên (ADR-017 quy tắc 8: làm tròn từng dòng).
func RoundVND(d decimal.Decimal) decimal.Decimal { return d.Round(0) }

// ErrCycleClosed: bản ghi rơi vào mùa vụ đã chốt (ADR-017 quy tắc 9).
var ErrCycleClosed = httpx.Conflict("CYCLE_CLOSED", "Ngày ghi nhận thuộc mùa vụ đã chốt. Hãy ghi bút toán điều chỉnh")

// CycleAt trả mùa vụ của vườn chứa ngày on (nil nếu không có). Mùa vụ đã chốt trả ErrCycleClosed.
func CycleAt(ctx context.Context, q Queryer, orchardID uuid.UUID, on string) (*uuid.UUID, error) {
	var id uuid.UUID
	var status string
	err := q.QueryRow(ctx, `SELECT id, status FROM crop_cycles WHERE orchard_id=$1 AND deleted_at IS NULL
		AND start_date <= $2::date AND (end_date IS NULL OR end_date >= $2::date)
		ORDER BY (status='OPEN') DESC, start_date DESC LIMIT 1`, orchardID, on).Scan(&id, &status)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	if status != "OPEN" {
		return nil, ErrCycleClosed
	}
	return &id, nil
}

// Itoa đổi số nguyên thành chuỗi cho khóa lỗi kiểu "items.0.weight_kg".
func Itoa(i int) string { return decimal.NewFromInt(int64(i)).String() }
