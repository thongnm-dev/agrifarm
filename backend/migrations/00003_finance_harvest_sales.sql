-- +goose Up
-- Thu chi, thu hoạch, phiếu bán và thanh toán (Phase 1a, PR 3).

-- Một phiếu bán có thể gồm nhiều lần thu hoạch (WF-23).
ALTER TABLE harvests ADD COLUMN sale_id UUID REFERENCES sales(id);
ALTER TABLE harvests ADD COLUMN cancel_reason TEXT;
ALTER TABLE harvests ADD COLUMN confirmed_at TIMESTAMPTZ;
ALTER TABLE harvest_items ADD COLUMN position INT NOT NULL DEFAULT 0;

ALTER TABLE sales ADD COLUMN cancel_reason TEXT;
ALTER TABLE sales ADD COLUMN confirmed_at TIMESTAMPTZ;
ALTER TABLE sale_items ADD COLUMN position INT NOT NULL DEFAULT 0;

ALTER TABLE financial_transactions ADD COLUMN cancel_reason TEXT;
ALTER TABLE financial_transactions ADD COLUMN notes TEXT;

CREATE INDEX harvests_orchard_idx ON harvests(orchard_id, harvested_on);
CREATE INDEX harvests_sale_idx ON harvests(sale_id);
CREATE INDEX harvest_items_harvest_idx ON harvest_items(harvest_id);
CREATE INDEX sales_farm_date_idx ON sales(farm_id, sold_on);
CREATE INDEX sale_items_sale_idx ON sale_items(sale_id);
CREATE INDEX payments_sale_idx ON payments(sale_id);
CREATE INDEX financial_txn_cycle_idx ON financial_transactions(crop_cycle_id);
CREATE UNIQUE INDEX buyers_farm_name_idx ON buyers(farm_id, normalized_name) WHERE deleted_at IS NULL;

-- +goose Down
DROP INDEX IF EXISTS buyers_farm_name_idx;
DROP INDEX IF EXISTS financial_txn_cycle_idx;
DROP INDEX IF EXISTS payments_sale_idx;
DROP INDEX IF EXISTS sale_items_sale_idx;
DROP INDEX IF EXISTS sales_farm_date_idx;
DROP INDEX IF EXISTS harvest_items_harvest_idx;
DROP INDEX IF EXISTS harvests_sale_idx;
DROP INDEX IF EXISTS harvests_orchard_idx;
ALTER TABLE financial_transactions DROP COLUMN notes, DROP COLUMN cancel_reason;
ALTER TABLE sale_items DROP COLUMN position;
ALTER TABLE sales DROP COLUMN confirmed_at, DROP COLUMN cancel_reason;
ALTER TABLE harvest_items DROP COLUMN position;
ALTER TABLE harvests DROP COLUMN confirmed_at, DROP COLUMN cancel_reason, DROP COLUMN sale_id;
