package iot

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// ProvisionedDevice là thông tin in lên vỏ hộp (serial, mã kích hoạt) và nạp vào firmware (secret).
// Secret và mã kích hoạt chỉ được hiển thị một lần; CSDL chỉ giữ hash.
type ProvisionedDevice struct {
	Serial    string `json:"serial"`
	ClaimCode string `json:"claim_code"`
	Secret    string `json:"secret"`
	Kind      string `json:"kind"`
}

// Bảng chữ không có ký tự dễ nhầm (0/O, 1/I/L) để người dùng gõ mã trên vỏ hộp.
var humanAlphabet = []byte("23456789ABCDEFGHJKMNPQRSTUVWXYZ")

func randomHuman(n int) string {
	b := make([]byte, n)
	_, _ = rand.Read(b)
	out := make([]byte, n)
	for i, v := range b {
		out[i] = humanAlphabet[int(v)%len(humanAlphabet)]
	}
	return string(out)
}

func randomSecret() string {
	b := make([]byte, 24)
	_, _ = rand.Read(b)
	return base64.RawURLEncoding.EncodeToString(b)
}

// hashSecret: secret có entropy cao (192 bit) nên SHA-256 là đủ, không cần bcrypt.
func hashSecret(s string) []byte {
	h := sha256.Sum256([]byte(s))
	return h[:]
}

// normalizeCode bỏ khoảng trắng/gạch nối và đổi sang chữ hoa để người dùng gõ "abcd-2345" vẫn khớp.
func normalizeCode(s string) string {
	s = strings.ToUpper(strings.TrimSpace(s))
	return strings.NewReplacer(" ", "", "-", "").Replace(s)
}

// Provision tạo n thiết bị chưa kích hoạt (dùng khi sản xuất/lắp ráp bộ điều khiển).
func Provision(ctx context.Context, db *pgxpool.Pool, n int, kind string) ([]ProvisionedDevice, error) {
	if kind == "" {
		kind = "CONTROLLER"
	}
	if kind != "CONTROLLER" && kind != "SENSOR_NODE" {
		return nil, errors.New("kind must be CONTROLLER or SENSOR_NODE")
	}
	out := make([]ProvisionedDevice, 0, n)
	for len(out) < n {
		p := ProvisionedDevice{Serial: "AF-" + randomHuman(8), ClaimCode: randomHuman(8), Secret: randomSecret(), Kind: kind}
		tag, err := db.Exec(ctx, `INSERT INTO devices (id, serial, secret_hash, claim_code_hash, kind)
			VALUES ($1,$2,$3,$4,$5) ON CONFLICT (serial) DO NOTHING`,
			uuid.New(), p.Serial, hashSecret(p.Secret), hashSecret(normalizeCode(p.ClaimCode)), kind)
		if err != nil {
			return nil, err
		}
		if tag.RowsAffected() == 1 {
			out = append(out, p)
		}
	}
	return out, nil
}

// FormatClaimCode tách mã kích hoạt thành 2 nhóm 4 ký tự cho dễ đọc: ABCD-2345.
func FormatClaimCode(c string) string {
	if len(c) == 8 {
		return c[:4] + "-" + c[4:]
	}
	return c
}

// authenticateDevice kiểm tra username (= serial) và secret MQTT của thiết bị.
func authenticateDevice(ctx context.Context, db *pgxpool.Pool, serial, secret string) (bool, error) {
	var h []byte
	err := db.QueryRow(ctx, `SELECT secret_hash FROM devices WHERE serial=$1`, serial).Scan(&h)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	return subtle.ConstantTimeCompare(h, hashSecret(secret)) == 1, nil
}
