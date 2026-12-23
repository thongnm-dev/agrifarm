package server

import (
	"context"
	"fmt"
	"net/http"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/account"
	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
)

// codes nhận mã OTP thay cho nhà cung cấp SMS/Zalo.
type codes chan string

func (c codes) SendCode(_ context.Context, phone, code string, _ time.Duration) error {
	c <- phone + " " + code
	return nil
}

func (c codes) next(t *testing.T, phone string) string {
	t.Helper()
	select {
	case v := <-c:
		var p, code string
		if _, err := fmt.Sscan(v, &p, &code); err != nil || p != phone {
			t.Fatalf("sent %q, want phone %s", v, phone)
		}
		return code
	case <-time.After(3 * time.Second):
		t.Fatal("no code sent")
		return ""
	}
}

func exec(t *testing.T, db *pgxpool.Pool, sql string, args ...any) {
	t.Helper()
	if _, err := db.Exec(context.Background(), sql, args...); err != nil {
		t.Fatal(err)
	}
}

func countRows(t *testing.T, db *pgxpool.Pool, sql string, args ...any) int {
	t.Helper()
	var n int
	if err := db.QueryRow(context.Background(), sql, args...).Scan(&n); err != nil {
		t.Fatal(err)
	}
	return n
}

func TestChangePassword(t *testing.T) {
	h := setup(t)
	c, sess := register(t, h, "0912345701")
	oldRefresh := sess["tokens"].(map[string]any)["refresh_token"]
	change := func(cur, next string, want int) map[string]any {
		return c.do("POST", "/api/v1/me/password", map[string]any{"current_password": cur, "new_password": next}, want)
	}
	expect(t, "wrong current", errCode(change("saimatkhau", "matkhaumoi1", http.StatusUnprocessableEntity)), "WRONG_PASSWORD")
	change("matkhau123", "ngan", http.StatusUnprocessableEntity)
	change("matkhau123", "matkhau123", http.StatusUnprocessableEntity)
	next := change("matkhau123", "matkhaumoi1", http.StatusOK)["tokens"].(map[string]any)

	anon := &client{t: t, h: h}
	anon.do("POST", "/api/v1/auth/refresh", map[string]any{"refresh_token": oldRefresh}, http.StatusUnauthorized)
	anon.do("POST", "/api/v1/auth/refresh", map[string]any{"refresh_token": next["refresh_token"]}, http.StatusOK)
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0912345701", "password": "matkhau123"}, http.StatusUnauthorized)
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0912345701", "password": "matkhaumoi1"}, http.StatusOK)

	// Đoán mật khẩu hiện tại cũng bị giới hạn như đăng nhập (đã sai 1 lần ở trên).
	for range 4 {
		change("saimatkhau", "matkhaumoi2", http.StatusUnprocessableEntity)
	}
	change("matkhaumoi1", "matkhaumoi2", http.StatusTooManyRequests)
}

func TestResetPasswordByOTP(t *testing.T) {
	sent := make(codes, 10)
	h, db := setupOpts(t, nil, Options{CodeSender: sent})
	register(t, h, "0912345702")
	const phone, e164 = "0912345702", "+84912345702"
	anon := &client{t: t, h: h}
	otp := func(p string, want int) map[string]any {
		return anon.do("POST", "/api/v1/auth/password/otp", map[string]any{"phone": p}, want)
	}
	reset := func(code string, want int) map[string]any {
		return anon.do("POST", "/api/v1/auth/password/reset", map[string]any{"phone": phone, "code": code, "new_password": "matkhaumoi1"}, want)
	}
	wrong := func(code string) string {
		if code == "000000" {
			return "111111"
		}
		return "000000"
	}
	// Dời các mã đã gửi về quá khứ để qua thời gian chờ gửi lại.
	age := func(d string) {
		exec(t, db, `UPDATE password_resets SET created_at=created_at-$1::interval`, d)
	}

	// Số chưa đăng ký nhận cùng câu trả lời, cùng giới hạn, nhưng không gửi gì.
	a, b := otp("0912345799", http.StatusAccepted), otp(phone, http.StatusAccepted)
	expect(t, "same answer", fmt.Sprint(a), fmt.Sprint(b))
	expect(t, "unknown number limited too", errCode(otp("0912345799", http.StatusTooManyRequests)), "OTP_TOO_SOON")
	code := sent.next(t, e164)
	expect(t, "code length", fmt.Sprint(len(code)), "6")

	// Bị khóa vì nhập sai mật khẩu: đặt lại xong đăng nhập được ngay.
	for range 5 {
		anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": phone, "password": "saimatkhau"}, http.StatusUnauthorized)
	}
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": phone, "password": "matkhau123"}, http.StatusTooManyRequests)
	expect(t, "wrong code", errCode(reset(wrong(code), http.StatusUnprocessableEntity)), "OTP_INVALID")
	expect(t, "signed in", reset(code, http.StatusOK)["user"].(map[string]any)["phone"], e164)
	reset(code, http.StatusUnprocessableEntity) // dùng một lần
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": phone, "password": "matkhaumoi1"}, http.StatusOK)

	// Mã cũ hết tác dụng khi có mã mới; quá 5 lần thử thì mã đúng cũng bị từ chối.
	age("2 minutes")
	otp(phone, http.StatusAccepted)
	first := sent.next(t, e164)
	age("2 minutes")
	otp(phone, http.StatusAccepted)
	second := sent.next(t, e164)
	if first != second {
		reset(first, http.StatusUnprocessableEntity)
	} else {
		reset(wrong(second), http.StatusUnprocessableEntity)
	}
	for range 4 {
		reset(wrong(second), http.StatusUnprocessableEntity)
	}
	reset(second, http.StatusUnprocessableEntity)

	// Hết hạn sau 5 phút.
	age("2 minutes")
	otp(phone, http.StatusAccepted)
	code = sent.next(t, e164)
	exec(t, db, `UPDATE password_resets SET expires_at=now()-interval '1 second'`)
	reset(code, http.StatusUnprocessableEntity)

	// Tối đa 5 mã mỗi ngày.
	age("2 minutes")
	otp(phone, http.StatusAccepted)
	age("2 minutes")
	expect(t, "daily limit", errCode(otp(phone, http.StatusTooManyRequests)), "OTP_LIMIT")
}

func TestResetPasswordWithoutSender(t *testing.T) {
	h := setup(t)
	anon := &client{t: t, h: h}
	expect(t, "code", errCode(anon.do("POST", "/api/v1/auth/password/otp", map[string]any{"phone": "0912345702"}, http.StatusServiceUnavailable)), "OTP_UNAVAILABLE")
}

func TestDeleteAccount(t *testing.T) {
	h, db := setupWith(t, nil)
	ctx := context.Background()
	owner, _ := register(t, h, "0912345703")
	worker, workerSess := register(t, h, "0912345704")
	fid := owner.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại A"}, http.StatusCreated)["id"].(string)
	base := "/api/v1/farms/" + fid
	oid := owner.do("POST", base+"/orchards", map[string]any{"name": "Vườn A", "area_ha": "1"}, http.StatusCreated)["id"].(string)
	owner.do("POST", base+"/orchards/"+oid+"/blocks", map[string]any{"name": "Khu 1", "variety_name": "Ri6", "tree_count": 10}, http.StatusCreated)
	owner.do("POST", base+"/orchards/"+oid+"/crop-cycles", map[string]any{"name": "Vụ 1", "start_date": "2026-01-01"}, http.StatusCreated)
	devs, err := iot.Provision(ctx, db, 1, "")
	if err != nil {
		t.Fatal(err)
	}
	owner.do("POST", base+"/iot/devices/claim", map[string]any{"serial": devs[0].Serial, "claim_code": devs[0].ClaimCode, "orchard_id": oid}, http.StatusCreated)
	inv := owner.do("POST", base+"/members/invitations", map[string]any{"phone": "0912345704", "full_name": "Người làm", "role": "WORKER"}, http.StatusCreated)
	worker.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	own := worker.do("POST", "/api/v1/farms", map[string]any{"name": "Vườn nhà"}, http.StatusCreated)["id"].(string)

	const path = "/api/v1/me/deletion"
	pw := map[string]any{"password": "matkhau123"}
	expect(t, "owner blocked", fmt.Sprint(owner.do("GET", path, nil, http.StatusOK)["can_delete"]), "false")
	expect(t, "blocked", errCode(owner.do("POST", path, pw, http.StatusConflict)), "ACCOUNT_IN_USE")
	expect(t, "farm untouched", fmt.Sprint(countRows(t, db, `SELECT count(*) FROM orchards WHERE farm_id=$1`, fid)), "1")

	// Người làm xóa tài khoản: vườn riêng mất hẳn, trang trại của chủ còn nguyên nhưng không còn tên, số điện thoại.
	worker.do("POST", path, map[string]any{"password": "sai"}, http.StatusUnprocessableEntity)
	worker.do("POST", path, pw, http.StatusNoContent)
	expect(t, "own farm gone", fmt.Sprint(countRows(t, db, `SELECT count(*) FROM farms WHERE id=$1`, own)), "0")
	expect(t, "phone gone", fmt.Sprint(countRows(t, db, `SELECT (SELECT count(*) FROM users WHERE phone LIKE '%912345704')
		+ (SELECT count(*) FROM farm_invitations WHERE phone LIKE '%912345704')
		+ (SELECT count(*) FROM login_attempts WHERE phone LIKE '%912345704')
		+ (SELECT count(*) FROM audit_logs WHERE payload::text LIKE '%912345704%')`)), "0")
	expect(t, "members left", fmt.Sprint(len(owner.do("GET", base+"/members", nil, http.StatusOK)["members"].([]any))), "1")
	worker.do("GET", "/api/v1/me", nil, http.StatusUnauthorized)
	worker.do("POST", "/api/v1/farms", map[string]any{"name": "Mồ côi"}, http.StatusUnauthorized)
	anon := &client{t: t, h: h}
	anon.do("POST", "/api/v1/auth/refresh", map[string]any{"refresh_token": workerSess["tokens"].(map[string]any)["refresh_token"]}, http.StatusUnauthorized)
	anon.do("POST", "/api/v1/auth/login", map[string]any{"phone": "0912345704", "password": "matkhau123"}, http.StatusUnauthorized)
	register(t, h, "0912345704") // đăng ký lại từ đầu được

	expect(t, "owner can delete", fmt.Sprint(owner.do("GET", path, nil, http.StatusOK)["can_delete"]), "true")
	owner.do("POST", path, pw, http.StatusNoContent)
	expect(t, "nothing left", fmt.Sprint(countRows(t, db, `SELECT (SELECT count(*) FROM farms) + (SELECT count(*) FROM orchards) + (SELECT count(*) FROM products)`)), "0")
	expect(t, "device reusable", fmt.Sprint(countRows(t, db, `SELECT count(*) FROM devices WHERE farm_id IS NULL AND claimed_at IS NULL`)), "1")
}

// Thêm bảng có farm_id mà quên thêm vào danh sách xóa thì dữ liệu của người đã xóa tài khoản còn sót lại,
// hoặc xóa tài khoản bị lỗi khóa ngoại.
func TestFarmTablesComplete(t *testing.T) {
	_, db := setupWith(t, nil)
	ctx := context.Background()
	pos := map[string]int{}
	for i, name := range account.FarmTables() {
		pos[name] = i
	}
	rows, err := db.Query(ctx, `SELECT table_name FROM information_schema.columns
		WHERE table_schema='public' AND column_name='farm_id' AND table_name <> 'devices'`)
	if err != nil {
		t.Fatal(err)
	}
	names, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		t.Fatal(err)
	}
	for _, n := range names {
		if _, ok := pos[n]; !ok {
			t.Errorf("table %s has farm_id but is not deleted with the account", n)
		}
	}
	rows, err = db.Query(ctx, `SELECT conrelid::regclass::text, confrelid::regclass::text FROM pg_constraint
		WHERE contype='f' AND confdeltype='a' AND conrelid <> confrelid AND connamespace='public'::regnamespace`)
	if err != nil {
		t.Fatal(err)
	}
	fks, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) ([2]string, error) {
		var x [2]string
		err := r.Scan(&x[0], &x[1])
		return x, err
	})
	if err != nil {
		t.Fatal(err)
	}
	for _, fk := range fks {
		child, okC := pos[fk[0]]
		parent, okP := pos[fk[1]]
		if okC && okP && child > parent {
			t.Errorf("%s references %s and must be deleted first", fk[0], fk[1])
		}
	}
}
