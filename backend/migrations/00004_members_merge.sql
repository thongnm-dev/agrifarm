-- +goose Up
-- Phase 1b, PR 5: thành viên, lời mời và gộp sản phẩm trùng.

-- Lời mời theo số điện thoại. Người được mời đăng nhập (hoặc đăng ký) bằng
-- đúng số đó sẽ thấy lời mời và tự chấp nhận; chủ vườn không tạo mật khẩu hộ.
CREATE TABLE farm_invitations (
    id           UUID PRIMARY KEY,
    farm_id      UUID NOT NULL REFERENCES farms(id),
    phone        TEXT NOT NULL,
    full_name    TEXT,
    role         TEXT NOT NULL CHECK (role IN ('MANAGER','WORKER','VIEWER')),
    status       TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','ACCEPTED','DECLINED','REVOKED')),
    invited_by   UUID NOT NULL REFERENCES users(id),
    responded_at TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX farm_invitations_pending_idx ON farm_invitations(farm_id, phone) WHERE status = 'PENDING';
CREATE INDEX farm_invitations_phone_idx ON farm_invitations(phone) WHERE status = 'PENDING';

CREATE INDEX audit_logs_farm_idx ON audit_logs(farm_id, created_at);

-- +goose Down
DROP INDEX audit_logs_farm_idx;
DROP TABLE farm_invitations;
