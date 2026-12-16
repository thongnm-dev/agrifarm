-- +goose Up
-- Phase 1b, PR 6: phân bổ chi phí chung (ADR-017 quy tắc 4).

-- Cách phân bổ khoản chi không gắn vườn: theo diện tích (mặc định), số cây hoặc tỷ lệ nhập tay.
ALTER TABLE farms ADD COLUMN cost_allocation_method TEXT NOT NULL DEFAULT 'AREA'
    CHECK (cost_allocation_method IN ('AREA','TREES','MANUAL'));

CREATE TABLE cost_allocation_shares (
    farm_id    UUID NOT NULL REFERENCES farms(id),
    orchard_id UUID NOT NULL REFERENCES orchards(id),
    percent    NUMERIC(7,4) NOT NULL CHECK (percent >= 0 AND percent <= 100),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (farm_id, orchard_id)
);

-- Snapshot kết quả phân bổ của từng khoản chi chung: thêm vườn mới hay đổi diện tích
-- không làm đổi số của khoản đã phân bổ. Chỉ "Áp dụng lại từ ngày" mới tính lại.
CREATE TABLE cost_allocations (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    txn_id      UUID NOT NULL REFERENCES financial_transactions(id),
    orchard_id  UUID NOT NULL REFERENCES orchards(id),
    amount_vnd  NUMERIC(18,2) NOT NULL CHECK (amount_vnd >= 0),
    percent     NUMERIC(7,4) NOT NULL,
    basis       TEXT NOT NULL CHECK (basis IN ('AREA','TREES','MANUAL','EQUAL')),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);
CREATE UNIQUE INDEX cost_allocations_txn_orchard_idx ON cost_allocations(txn_id, orchard_id) WHERE deleted_at IS NULL;
CREATE INDEX cost_allocations_farm_idx ON cost_allocations(farm_id, orchard_id) WHERE deleted_at IS NULL;

-- +goose Down
DROP TABLE cost_allocations;
DROP TABLE cost_allocation_shares;
ALTER TABLE farms DROP COLUMN cost_allocation_method;
