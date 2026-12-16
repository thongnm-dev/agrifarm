-- +goose Up
-- Phase 2: tồn kho nâng cao. Nhiều kho (kho chung + kho theo vườn), lô/hạn dùng, đơn đặt hàng.
-- Giá xuất vẫn là bình quân gia quyền theo sản phẩm trên cả trang trại (ADR-017): chuyển kho không đổi giá.

CREATE TABLE warehouses (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    name        TEXT NOT NULL,
    orchard_id  UUID REFERENCES orchards(id), -- kho đặt tại vườn: vật tư dùng cho vườn này xuất từ kho này
    is_default  BOOLEAN NOT NULL DEFAULT false,
    archived_at TIMESTAMPTZ,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);
CREATE UNIQUE INDEX warehouses_default_idx ON warehouses(farm_id) WHERE is_default AND deleted_at IS NULL;
CREATE UNIQUE INDEX warehouses_orchard_idx ON warehouses(orchard_id) WHERE orchard_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX warehouses_version_idx ON warehouses(version);
CREATE TRIGGER warehouses_touch BEFORE INSERT OR UPDATE ON warehouses
    FOR EACH ROW EXECUTE FUNCTION touch_sync_row();

-- Mỗi trang trại có sẵn một kho chung; biến động cũ thuộc kho này.
INSERT INTO warehouses (id, farm_id, name, is_default)
SELECT gen_random_uuid(), id, 'Kho chung', true FROM farms;

-- Lô hàng: mã lô (có thể trống) + hạn dùng. Số còn lại tính từ biến động, không lưu.
CREATE TABLE product_lots (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    product_id  UUID NOT NULL REFERENCES products(id),
    lot_code    TEXT,
    expires_on  DATE,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ,
    CHECK (lot_code IS NOT NULL OR expires_on IS NOT NULL)
);
CREATE UNIQUE INDEX product_lots_key_idx ON product_lots(product_id, COALESCE(lot_code, ''), COALESCE(expires_on, '9999-12-31'))
    WHERE deleted_at IS NULL;
CREATE INDEX product_lots_version_idx ON product_lots(version);
CREATE TRIGGER product_lots_touch BEFORE INSERT OR UPDATE ON product_lots
    FOR EACH ROW EXECUTE FUNCTION touch_sync_row();

-- warehouse_id NULL = kho chung của trang trại (giữ nguyên dữ liệu và luồng ghi cũ).
ALTER TABLE inventory_transactions
    ADD COLUMN warehouse_id UUID REFERENCES warehouses(id),
    ADD COLUMN lot_id       UUID REFERENCES product_lots(id),
    ADD COLUMN transfer_id  UUID;
ALTER TABLE inventory_transactions DROP CONSTRAINT inventory_transactions_txn_type_check;
ALTER TABLE inventory_transactions ADD CONSTRAINT inventory_transactions_txn_type_check
    CHECK (txn_type IN ('OPENING','RECEIPT','ISSUE','ADJUSTMENT','TRANSFER'));
CREATE INDEX inventory_transactions_wh_idx ON inventory_transactions(farm_id, product_id, warehouse_id) WHERE deleted_at IS NULL;

ALTER TABLE purchases ADD COLUMN warehouse_id UUID REFERENCES warehouses(id);
ALTER TABLE purchase_items
    ADD COLUMN lot_code      TEXT,
    ADD COLUMN expires_on    DATE,
    ADD COLUMN order_item_id UUID;

-- Đơn đặt hàng nhà cung cấp: chưa phải biến động kho hay khoản chi; nhận hàng tạo phiếu nhập.
CREATE TABLE purchase_orders (
    id           UUID PRIMARY KEY,
    farm_id      UUID NOT NULL REFERENCES farms(id),
    supplier_id  UUID REFERENCES suppliers(id),
    ordered_on   DATE NOT NULL,
    expected_on  DATE,
    warehouse_id UUID REFERENCES warehouses(id),
    status       TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','ORDERED','PARTIAL','RECEIVED','CANCELLED')),
    total_vnd    NUMERIC(18,2) NOT NULL DEFAULT 0,
    notes        TEXT,
    created_by   UUID REFERENCES users(id),
    version      BIGINT NOT NULL DEFAULT 0,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at   TIMESTAMPTZ
);
CREATE INDEX purchase_orders_farm_idx ON purchase_orders(farm_id, status) WHERE deleted_at IS NULL;

CREATE TABLE purchase_order_items (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    order_id      UUID NOT NULL REFERENCES purchase_orders(id),
    product_id    UUID NOT NULL REFERENCES products(id),
    quantity      NUMERIC(18,3) NOT NULL CHECK (quantity > 0),
    unit_id       UUID NOT NULL REFERENCES units(id),
    base_quantity NUMERIC(18,3) NOT NULL,
    unit_price    NUMERIC(18,4) NOT NULL CHECK (unit_price >= 0), -- theo đơn vị đã chọn
    amount_vnd    NUMERIC(18,2) NOT NULL,
    position      INT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);
CREATE INDEX purchase_order_items_order_idx ON purchase_order_items(order_id) WHERE deleted_at IS NULL;
ALTER TABLE purchase_items ADD CONSTRAINT purchase_items_order_item_fk FOREIGN KEY (order_item_id) REFERENCES purchase_order_items(id);
ALTER TABLE purchases ADD COLUMN order_id UUID REFERENCES purchase_orders(id);

-- +goose Down
ALTER TABLE purchases DROP COLUMN order_id;
ALTER TABLE purchase_items DROP CONSTRAINT purchase_items_order_item_fk;
DROP TABLE purchase_order_items;
DROP TABLE purchase_orders;
ALTER TABLE purchase_items DROP COLUMN order_item_id, DROP COLUMN expires_on, DROP COLUMN lot_code;
ALTER TABLE purchases DROP COLUMN warehouse_id;
DROP INDEX IF EXISTS inventory_transactions_wh_idx;
DELETE FROM inventory_transactions WHERE txn_type='TRANSFER';
ALTER TABLE inventory_transactions DROP CONSTRAINT inventory_transactions_txn_type_check;
ALTER TABLE inventory_transactions ADD CONSTRAINT inventory_transactions_txn_type_check
    CHECK (txn_type IN ('OPENING','RECEIPT','ISSUE','ADJUSTMENT'));
ALTER TABLE inventory_transactions DROP COLUMN transfer_id, DROP COLUMN lot_id, DROP COLUMN warehouse_id;
DROP TABLE product_lots;
DROP TABLE warehouses;
