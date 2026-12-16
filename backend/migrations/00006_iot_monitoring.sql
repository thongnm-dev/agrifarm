-- +goose Up
-- Phase 1c, PR 8: giám sát IoT (ADR-007, ADR-009 quy tắc 10, ADR-015).
-- Dữ liệu IoT chỉ online (ADR-016, bảng quy tắc xung đột): không gắn trigger đồng bộ.

-- Thiết bị được cấp sẵn (serial + mã kích hoạt in trên vỏ hộp + secret MQTT nạp vào firmware).
-- farm_id NULL = chưa được trang trại nào kích hoạt.
CREATE TABLE devices (
    id              UUID PRIMARY KEY,
    serial          TEXT NOT NULL UNIQUE,
    secret_hash     BYTEA NOT NULL,
    claim_code_hash BYTEA NOT NULL,
    kind            TEXT NOT NULL DEFAULT 'CONTROLLER' CHECK (kind IN ('CONTROLLER','SENSOR_NODE')),
    farm_id         UUID REFERENCES farms(id),
    name            TEXT,
    orchard_id      UUID REFERENCES orchards(id),
    block_id        UUID REFERENCES orchard_blocks(id),
    firmware        TEXT,
    sample_sec      INT,
    -- Danh sách kênh đo thiết bị báo gần nhất; dùng để tạo cảm biến ngay khi được kích hoạt.
    announced       JSONB,
    online          BOOLEAN NOT NULL DEFAULT false,
    last_seen_at    TIMESTAMPTZ,
    claimed_at      TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX devices_farm_idx ON devices(farm_id) WHERE farm_id IS NOT NULL;

-- Kênh đo của thiết bị. orchard_id/block_id NULL = theo vị trí của thiết bị.
CREATE TABLE sensors (
    id                  UUID PRIMARY KEY,
    farm_id             UUID NOT NULL REFERENCES farms(id),
    device_id           UUID NOT NULL REFERENCES devices(id),
    channel             TEXT NOT NULL,
    type                TEXT NOT NULL CHECK (type IN ('SOIL_MOISTURE','SOIL_TEMP','AIR_TEMP','AIR_HUMIDITY','RAIN')),
    name                TEXT,
    orchard_id          UUID REFERENCES orchards(id),
    block_id            UUID REFERENCES orchard_blocks(id),
    -- Hiệu chuẩn 2 điểm cho độ ẩm đất: giá trị thô → VWC % (ADR-009 quy tắc 10).
    cal_raw_dry         NUMERIC(12,3),
    cal_vwc_dry         NUMERIC(6,2),
    cal_raw_wet         NUMERIC(12,3),
    cal_vwc_wet         NUMERIC(6,2),
    calibration_version INT NOT NULL DEFAULT 0,
    threshold_low       NUMERIC(8,2),
    threshold_high      NUMERIC(8,2),
    stale_after_sec     INT,
    last_raw            NUMERIC(12,3),
    last_value          NUMERIC(10,3),
    last_reading_at     TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at          TIMESTAMPTZ,
    CHECK (threshold_low IS NULL OR threshold_high IS NULL OR threshold_low < threshold_high)
);
CREATE UNIQUE INDEX sensors_device_channel_idx ON sensors(device_id, channel) WHERE deleted_at IS NULL;
CREATE INDEX sensors_farm_idx ON sensors(farm_id) WHERE deleted_at IS NULL;

CREATE TABLE sensor_calibrations (
    id         UUID PRIMARY KEY,
    sensor_id  UUID NOT NULL REFERENCES sensors(id),
    version    INT NOT NULL,
    raw_dry    NUMERIC(12,3) NOT NULL,
    vwc_dry    NUMERIC(6,2) NOT NULL,
    raw_wet    NUMERIC(12,3) NOT NULL,
    vwc_wet    NUMERIC(6,2) NOT NULL,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (sensor_id, version)
);

-- Số đo thô kèm giờ thiết bị và giờ server nhận (ADR-015). measured_at = giờ thiết bị nếu hợp lý,
-- ngược lại = giờ nhận. Khi dữ liệu lớn: phân vùng theo tháng trên measured_at.
CREATE TABLE sensor_readings (
    id                  BIGSERIAL PRIMARY KEY,
    sensor_id           UUID NOT NULL REFERENCES sensors(id),
    farm_id             UUID NOT NULL REFERENCES farms(id),
    msg_id              TEXT NOT NULL,
    measured_at         TIMESTAMPTZ NOT NULL,
    device_ts           TIMESTAMPTZ,
    received_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    raw                 NUMERIC(12,3) NOT NULL,
    value               NUMERIC(10,3),
    calibration_version INT NOT NULL DEFAULT 0
);
-- QoS 1 có thể gửi lại: cùng msg_id cho cùng cảm biến chỉ lưu một lần.
CREATE UNIQUE INDEX sensor_readings_dedup_idx ON sensor_readings(sensor_id, msg_id);
CREATE INDEX sensor_readings_sensor_time_idx ON sensor_readings(sensor_id, measured_at DESC);

CREATE TABLE device_events (
    id         BIGSERIAL PRIMARY KEY,
    device_id  UUID NOT NULL REFERENCES devices(id),
    farm_id    UUID REFERENCES farms(id),
    kind       TEXT NOT NULL CHECK (kind IN ('CLAIMED','REMOVED','ONLINE','OFFLINE')),
    payload    JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX device_events_device_idx ON device_events(device_id, created_at DESC);

-- Cảnh báo ngưỡng: mở khi vượt ngưỡng, đóng khi quay lại (có độ trễ để không bật/tắt liên tục).
CREATE TABLE iot_alerts (
    id         UUID PRIMARY KEY,
    farm_id    UUID NOT NULL REFERENCES farms(id),
    sensor_id  UUID NOT NULL REFERENCES sensors(id),
    kind       TEXT NOT NULL CHECK (kind IN ('LOW','HIGH')),
    threshold  NUMERIC(8,2) NOT NULL,
    open_value NUMERIC(10,3) NOT NULL,
    last_value NUMERIC(10,3) NOT NULL,
    opened_at  TIMESTAMPTZ NOT NULL,
    closed_at  TIMESTAMPTZ
);
CREATE UNIQUE INDEX iot_alerts_open_idx ON iot_alerts(sensor_id, kind) WHERE closed_at IS NULL;
CREATE INDEX iot_alerts_farm_idx ON iot_alerts(farm_id, opened_at DESC);

-- +goose Down
DROP TABLE iot_alerts;
DROP TABLE device_events;
DROP TABLE sensor_readings;
DROP TABLE sensor_calibrations;
DROP TABLE sensors;
DROP TABLE devices;
