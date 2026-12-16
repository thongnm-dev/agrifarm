-- +goose Up
-- Phase 1c, luật tưới tự động (ADR-009). Luật chạy trên bộ điều khiển tại vườn; cloud chỉ lưu,
-- kiểm tra giai đoạn sinh trưởng và gửi cấu hình có số phiên bản qua topic config (retained).

CREATE TABLE irrigation_rules (
    id             UUID PRIMARY KEY,
    farm_id        UUID NOT NULL REFERENCES farms(id),
    zone_id        UUID NOT NULL REFERENCES irrigation_zones(id),
    enabled        BOOLEAN NOT NULL DEFAULT false,
    start_below    NUMERIC(5,2) NOT NULL,   -- VWC %: bắt đầu tưới khi độ ẩm (trung vị) dưới ngưỡng này
    stop_above     NUMERIC(5,2) NOT NULL,   -- VWC %: dừng sớm khi đã vượt ngưỡng này
    run_sec        INT NOT NULL CHECK (run_sec BETWEEN 60 AND 14400),
    min_gap_sec    INT NOT NULL DEFAULT 3600 CHECK (min_gap_sec BETWEEN 0 AND 86400),
    no_rise_sec    INT NOT NULL DEFAULT 1200 CHECK (no_rise_sec BETWEEN 300 AND 7200),
    windows        JSONB NOT NULL DEFAULT '[]', -- [{"from":"05:00","to":"09:00"}], rỗng = cả ngày
    allowed_stages TEXT[] NOT NULL DEFAULT '{}',
    -- Tạm dừng do hệ thống (đổi giai đoạn, cảm biến bất thường). Bật lại phải do người dùng chủ động.
    paused_reason  TEXT CHECK (paused_reason IN ('STAGE','SENSOR_FAULT')),
    paused_stage   TEXT,
    paused_detail  TEXT,
    paused_at      TIMESTAMPTZ,
    config_version INT NOT NULL DEFAULT 0,   -- phiên bản cấu hình thiết bị chứa lần sửa gần nhất của luật
    updated_by     UUID REFERENCES users(id),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at     TIMESTAMPTZ,
    CHECK (start_below < stop_above),
    CHECK (start_below >= 0 AND stop_above <= 100)
);
CREATE UNIQUE INDEX irrigation_rules_zone_idx ON irrigation_rules(zone_id) WHERE deleted_at IS NULL;

-- Cấu hình gửi xuống bộ điều khiển: version tăng mỗi khi vùng/bơm/luật/hiệu chuẩn đổi;
-- sent = đã gửi lên broker; applied = thiết bị báo đã áp dụng (status.config_version).
ALTER TABLE devices
    ADD COLUMN config_version INT NOT NULL DEFAULT 0,
    ADD COLUMN config_sent_version INT NOT NULL DEFAULT 0,
    ADD COLUMN config_applied_version INT,
    ADD COLUMN config_applied_at TIMESTAMPTZ;

ALTER TABLE irrigation_runs ADD COLUMN rule_id UUID REFERENCES irrigation_rules(id);

-- +goose Down
ALTER TABLE irrigation_runs DROP COLUMN rule_id;
ALTER TABLE devices DROP COLUMN config_version, DROP COLUMN config_sent_version,
    DROP COLUMN config_applied_version, DROP COLUMN config_applied_at;
DROP TABLE irrigation_rules;
