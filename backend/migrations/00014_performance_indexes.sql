-- +goose Up
-- Chỉ mục cho các khóa ngoại hay được tra cứu (bảng con theo chứng từ cha, số liệu theo mùa vụ).
-- Đo với dữ liệu 3 năm (≈1.800 hoạt động, 6.000 khoản thu chi): thiếu các chỉ mục này,
-- báo cáo theo vụ và Tổng quan theo vườn phải quét toàn bảng con cho từng dòng.
CREATE INDEX activity_targets_activity_idx ON activity_targets (activity_id);
CREATE INDEX activity_targets_cycle_idx ON activity_targets (crop_cycle_id);
CREATE INDEX activity_products_activity_idx ON activity_products (activity_id);
CREATE INDEX activity_labors_activity_idx ON activity_labors (activity_id);
CREATE INDEX purchase_items_purchase_idx ON purchase_items (purchase_id);
CREATE INDEX farm_activities_cycle_idx ON farm_activities (crop_cycle_id);
CREATE INDEX inventory_txn_cycle_idx ON inventory_transactions (crop_cycle_id);
CREATE INDEX harvests_cycle_idx ON harvests (crop_cycle_id);
CREATE INDEX sales_cycle_idx ON sales (crop_cycle_id);
CREATE INDEX sales_orchard_idx ON sales (orchard_id, sold_on);
CREATE INDEX cost_allocations_orchard_idx ON cost_allocations (orchard_id);

-- +goose Down
DROP INDEX activity_targets_activity_idx;
DROP INDEX activity_targets_cycle_idx;
DROP INDEX activity_products_activity_idx;
DROP INDEX activity_labors_activity_idx;
DROP INDEX purchase_items_purchase_idx;
DROP INDEX farm_activities_cycle_idx;
DROP INDEX inventory_txn_cycle_idx;
DROP INDEX harvests_cycle_idx;
DROP INDEX sales_cycle_idx;
DROP INDEX sales_orchard_idx;
DROP INDEX cost_allocations_orchard_idx;
