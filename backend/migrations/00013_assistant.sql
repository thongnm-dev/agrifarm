-- +goose Up
-- Phase 5, trợ lý AI rà soát dữ liệu. Chủ trang trại phải bật (đồng ý gửi số liệu tổng hợp tới nhà cung cấp AI)
-- thì mới gọi AI; phần kiểm tra dữ liệu bằng luật cố định luôn chạy trên server, không cần AI.

CREATE TABLE farm_ai_settings (
    farm_id     UUID PRIMARY KEY REFERENCES farms(id),
    enabled     BOOLEAN NOT NULL DEFAULT false,
    consent_by  UUID REFERENCES users(id),
    consent_at  TIMESTAMPTZ,
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Lịch sử hỏi đáp: để xem lại và để giới hạn số lần gọi mỗi ngày.
CREATE TABLE ai_conversations (
    id             UUID PRIMARY KEY,
    farm_id        UUID NOT NULL REFERENCES farms(id),
    user_id        UUID NOT NULL REFERENCES users(id),
    orchard_id     UUID REFERENCES orchards(id),
    question       TEXT NOT NULL,          -- rỗng = "rà soát tổng quát"
    answer         TEXT NOT NULL,
    model          TEXT NOT NULL,
    input_tokens   INT NOT NULL DEFAULT 0,
    output_tokens  INT NOT NULL DEFAULT 0,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ai_conversations_farm_idx ON ai_conversations(farm_id, created_at DESC);

-- +goose Down
DROP TABLE ai_conversations;
DROP TABLE farm_ai_settings;
