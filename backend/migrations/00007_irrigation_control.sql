-- +goose Up
-- Phase 1c, điều khiển tưới thủ công (ADR-008, ADR-009, WF-14). Chỉ online, không trigger đồng bộ.

-- Trạng thái tủ điện do bộ điều khiển báo: công tắc Tay/Tắt/Tự động, dừng khẩn cấp vật lý, đầu ra đang bật.
ALTER TABLE devices
    ADD COLUMN panel_mode TEXT CHECK (panel_mode IN ('MANUAL','OFF','AUTO')),
    ADD COLUMN estop BOOLEAN,
    ADD COLUMN outputs JSONB,          -- {"pump1": true, "valve1": false}
    ADD COLUMN announced_outputs JSONB, -- [{"ch":"pump1","type":"PUMP"}, ...]
    ADD COLUMN state_at TIMESTAMPTZ;

-- Nguồn nước / máy bơm. Khóa liên động: số vùng được mở cùng lúc trên một bơm.
CREATE TABLE pumps (
    id             UUID PRIMARY KEY,
    farm_id        UUID NOT NULL REFERENCES farms(id),
    name           TEXT NOT NULL,
    device_id      UUID NOT NULL REFERENCES devices(id),
    channel        TEXT NOT NULL,
    max_open_zones INT NOT NULL DEFAULT 1 CHECK (max_open_zones BETWEEN 1 AND 16),
    max_run_sec    INT NOT NULL DEFAULT 3600 CHECK (max_run_sec BETWEEN 60 AND 14400),
    flow_lpm       NUMERIC(10,2) CHECK (flow_lpm IS NULL OR flow_lpm > 0),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at     TIMESTAMPTZ
);
CREATE UNIQUE INDEX pumps_device_channel_idx ON pumps(device_id, channel) WHERE deleted_at IS NULL;

-- Vùng tưới: một van trên bộ điều khiển, lấy nước từ một bơm, gồm một hoặc nhiều khu vực.
CREATE TABLE irrigation_zones (
    id                UUID PRIMARY KEY,
    farm_id           UUID NOT NULL REFERENCES farms(id),
    name              TEXT NOT NULL,
    orchard_id        UUID NOT NULL REFERENCES orchards(id),
    pump_id           UUID NOT NULL REFERENCES pumps(id),
    device_id         UUID NOT NULL REFERENCES devices(id),
    valve_channel     TEXT NOT NULL,
    max_run_sec       INT NOT NULL DEFAULT 900 CHECK (max_run_sec BETWEEN 60 AND 14400),
    daily_max_sec     INT NOT NULL DEFAULT 2700 CHECK (daily_max_sec BETWEEN 60 AND 86400),
    daily_max_starts  INT NOT NULL DEFAULT 3 CHECK (daily_max_starts BETWEEN 1 AND 48),
    max_liters        NUMERIC(12,2) CHECK (max_liters IS NULL OR max_liters > 0),
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at        TIMESTAMPTZ,
    CHECK (daily_max_sec >= max_run_sec)
);
CREATE UNIQUE INDEX irrigation_zones_valve_idx ON irrigation_zones(device_id, valve_channel) WHERE deleted_at IS NULL;
CREATE INDEX irrigation_zones_farm_idx ON irrigation_zones(farm_id) WHERE deleted_at IS NULL;

CREATE TABLE irrigation_zone_blocks (
    zone_id  UUID NOT NULL REFERENCES irrigation_zones(id),
    block_id UUID NOT NULL REFERENCES orchard_blocks(id),
    PRIMARY KEY (zone_id, block_id)
);

-- Cảm biến độ ẩm thuộc vùng tưới (trung vị khi có nhiều đầu dò).
ALTER TABLE sensors ADD COLUMN zone_id UUID REFERENCES irrigation_zones(id);

-- Lệnh gửi xuống bộ điều khiển. Không bao giờ xếp hàng đợi: TTL tương đối tính từ lúc thiết bị nhận.
CREATE TABLE irrigation_commands (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    zone_id       UUID REFERENCES irrigation_zones(id),
    device_id     UUID NOT NULL REFERENCES devices(id),
    action        TEXT NOT NULL CHECK (action IN ('START','STOP','STOP_ALL')),
    duration_sec  INT,
    ttl_sec       INT NOT NULL,
    status        TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','ACCEPTED','REJECTED','EXPIRED')),
    reason        TEXT,
    source        TEXT NOT NULL DEFAULT 'MANUAL' CHECK (source IN ('MANUAL','AUTO')),
    requested_by  UUID REFERENCES users(id),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    resolved_at   TIMESTAMPTZ
);
CREATE INDEX irrigation_commands_zone_idx ON irrigation_commands(zone_id, created_at DESC);

-- Nhật ký tưới (IrrigationLog): mỗi lần van mở thực tế, do bộ điều khiển báo.
CREATE TABLE irrigation_runs (
    id           UUID PRIMARY KEY,
    farm_id      UUID NOT NULL REFERENCES farms(id),
    zone_id      UUID NOT NULL REFERENCES irrigation_zones(id),
    command_id   UUID REFERENCES irrigation_commands(id),
    source       TEXT NOT NULL DEFAULT 'MANUAL' CHECK (source IN ('MANUAL','AUTO','LOCAL')),
    started_by   UUID REFERENCES users(id),
    started_at   TIMESTAMPTZ NOT NULL,
    planned_sec  INT,
    ended_at     TIMESTAMPTZ,
    actual_sec   INT,
    liters       NUMERIC(12,2),
    end_reason   TEXT
);
CREATE INDEX irrigation_runs_zone_idx ON irrigation_runs(zone_id, started_at DESC);
CREATE UNIQUE INDEX irrigation_runs_open_idx ON irrigation_runs(zone_id) WHERE ended_at IS NULL;

-- +goose Down
DROP TABLE irrigation_runs;
DROP TABLE irrigation_commands;
ALTER TABLE sensors DROP COLUMN zone_id;
DROP TABLE irrigation_zone_blocks;
DROP TABLE irrigation_zones;
DROP TABLE pumps;
ALTER TABLE devices DROP COLUMN panel_mode, DROP COLUMN estop, DROP COLUMN outputs,
    DROP COLUMN announced_outputs, DROP COLUMN state_at;
