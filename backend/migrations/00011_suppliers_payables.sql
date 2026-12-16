-- +goose Up
-- Phase 2: nhà cung cấp vật tư và sổ công nợ phải trả (mua chịu, trả dần).
-- Công nợ phải thu dùng lại phiếu bán + payments sẵn có (Phase 1a).

CREATE TABLE suppliers (
    id              UUID PRIMARY KEY,
    farm_id         UUID NOT NULL REFERENCES farms(id),
    name            TEXT NOT NULL,
    normalized_name TEXT NOT NULL,
    phone           TEXT,
    address         TEXT,
    notes           TEXT,
    version         BIGINT NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at      TIMESTAMPTZ
);
CREATE UNIQUE INDEX suppliers_farm_name_idx ON suppliers(farm_id, normalized_name) WHERE deleted_at IS NULL;
CREATE INDEX suppliers_version_idx ON suppliers(version);
CREATE TRIGGER suppliers_touch BEFORE INSERT OR UPDATE ON suppliers
    FOR EACH ROW EXECUTE FUNCTION touch_sync_row();

-- Phiếu nhập mua chịu: chưa trả tiền lúc nhập, tiền ra khi trả nhà cung cấp (supplier_payments).
ALTER TABLE purchases
    ADD COLUMN supplier_id UUID REFERENCES suppliers(id),
    ADD COLUMN on_credit   BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN due_on      DATE;
CREATE INDEX purchases_supplier_idx ON purchases(farm_id, supplier_id) WHERE deleted_at IS NULL;

CREATE TABLE supplier_payments (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    purchase_id UUID NOT NULL REFERENCES purchases(id),
    paid_on     DATE NOT NULL,
    amount_vnd  NUMERIC(18,2) NOT NULL CHECK (amount_vnd > 0),
    method      TEXT,
    notes       TEXT,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);
CREATE INDEX supplier_payments_purchase_idx ON supplier_payments(purchase_id) WHERE deleted_at IS NULL;
CREATE INDEX supplier_payments_version_idx ON supplier_payments(version);
CREATE TRIGGER supplier_payments_touch BEFORE INSERT OR UPDATE ON supplier_payments
    FOR EACH ROW EXECUTE FUNCTION touch_sync_row();

-- +goose Down
DROP TABLE supplier_payments;
DROP INDEX IF EXISTS purchases_supplier_idx;
ALTER TABLE purchases DROP COLUMN due_on, DROP COLUMN on_credit, DROP COLUMN supplier_id;
DROP TABLE suppliers;
