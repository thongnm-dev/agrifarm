-- +goose Up
-- Mã OTP đặt lại mật khẩu (UX-02). user_id NULL: số chưa đăng ký, vẫn ghi để giới hạn số lần gửi
-- như nhau, nhờ vậy câu trả lời không lộ số nào đã có tài khoản.
CREATE TABLE password_resets (
    id          UUID PRIMARY KEY,
    phone       TEXT NOT NULL,
    user_id     UUID REFERENCES users(id) ON DELETE CASCADE,
    code_hash   BYTEA NOT NULL,
    attempts    INT NOT NULL DEFAULT 0,
    expires_at  TIMESTAMPTZ NOT NULL,
    used_at     TIMESTAMPTZ,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX password_resets_phone_idx ON password_resets(phone, created_at DESC);
CREATE INDEX password_resets_user_idx ON password_resets(user_id);

-- +goose Down
DROP TABLE password_resets;
