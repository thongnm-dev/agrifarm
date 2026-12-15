-- +goose Up
-- Bổ sung cho mùa vụ, hoạt động và kho (Phase 1a, PR 2).

-- Mỗi vườn chỉ có tối đa một mùa vụ đang mở.
CREATE UNIQUE INDEX crop_cycles_one_open_idx ON crop_cycles(orchard_id)
    WHERE status = 'OPEN' AND deleted_at IS NULL;

-- Mỗi vườn trong một hoạt động nhiều vườn thuộc mùa vụ của chính vườn đó.
ALTER TABLE activity_targets ADD COLUMN crop_cycle_id UUID REFERENCES crop_cycles(id);

ALTER TABLE farm_activities
    ADD COLUMN target_note TEXT,                                   -- đối tượng / bệnh
    ADD COLUMN growth_stage_template_id UUID REFERENCES growth_stage_templates(id);

-- Giữ thứ tự dòng như người dùng nhập (các dòng cùng transaction có cùng created_at).
ALTER TABLE activity_targets ADD COLUMN position INT NOT NULL DEFAULT 0;
ALTER TABLE activity_products ADD COLUMN position INT NOT NULL DEFAULT 0;
ALTER TABLE activity_labors ADD COLUMN position INT NOT NULL DEFAULT 0;
ALTER TABLE purchase_items ADD COLUMN position INT NOT NULL DEFAULT 0;

-- Liều phun: lượng nước (lít) để tính tổng lượng thuốc; nồng độ ghi ở dosage_note.
ALTER TABLE activity_products ADD COLUMN water_liters NUMERIC(18,3);

-- Thông tin thuốc BVTV không có cột id riêng; đồng bộ theo product_id.
CREATE INDEX inventory_txn_farm_idx ON inventory_transactions(farm_id, product_id, occurred_on);
CREATE INDEX financial_txn_source_idx ON financial_transactions(source_type, source_id);

-- +goose Down
ALTER TABLE purchase_items DROP COLUMN position;
ALTER TABLE activity_labors DROP COLUMN position;
ALTER TABLE activity_products DROP COLUMN position;
ALTER TABLE activity_targets DROP COLUMN position;
DROP INDEX IF EXISTS financial_txn_source_idx;
DROP INDEX IF EXISTS inventory_txn_farm_idx;
ALTER TABLE activity_products DROP COLUMN water_liters;
ALTER TABLE farm_activities DROP COLUMN growth_stage_template_id, DROP COLUMN target_note;
ALTER TABLE activity_targets DROP COLUMN crop_cycle_id;
DROP INDEX IF EXISTS crop_cycles_one_open_idx;
