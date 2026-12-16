-- +goose Up
-- Phase 2, thời tiết (ADR-013). Dự báo lấy ở backend qua adapter nhà cung cấp, theo GPS của từng vườn.

-- Bộ nhớ đệm dự báo theo vị trí (làm tròn 0,01 độ, khoảng 1 km) để nhiều vườn gần nhau dùng chung một lần gọi.
CREATE TABLE weather_forecasts (
    provider     TEXT NOT NULL,
    lat_key      NUMERIC(6,2) NOT NULL,
    lon_key      NUMERIC(6,2) NOT NULL,
    timezone     TEXT NOT NULL,
    fetched_at   TIMESTAMPTZ NOT NULL,  -- lúc backend lấy dữ liệu
    issued_at    TIMESTAMPTZ,           -- lúc nhà cung cấp phát hành bản dự báo (nếu có)
    payload      JSONB NOT NULL,        -- dự báo đã chuẩn hóa (weather.Forecast)
    PRIMARY KEY (provider, lat_key, lon_key, timezone)
);

-- Quy tắc gợi ý dời lịch phun theo thời tiết, một bản ghi cho mỗi trang trại.
-- Chỉ là gợi ý theo thời tiết, không phải khuyến cáo nông học (ADR-013).
CREATE TABLE spray_advisory_rules (
    farm_id        UUID PRIMARY KEY REFERENCES farms(id),
    enabled        BOOLEAN NOT NULL DEFAULT true,
    rain_prob_pct  INT NOT NULL DEFAULT 60 CHECK (rain_prob_pct BETWEEN 10 AND 100),
    horizon_hours  INT NOT NULL DEFAULT 6 CHECK (horizon_hours BETWEEN 1 AND 24),
    wind_kmh       NUMERIC(5,1) NOT NULL DEFAULT 20 CHECK (wind_kmh BETWEEN 5 AND 80),
    updated_by     UUID REFERENCES users(id),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- +goose Down
DROP TABLE spray_advisory_rules;
DROP TABLE weather_forecasts;
