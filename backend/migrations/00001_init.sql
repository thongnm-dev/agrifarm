-- +goose Up
-- Schema lõi Phase 1a (ADR-003, ADR-014, ADR-016, ADR-017).
-- Quy ước:
--   * Khóa chính UUID (client sinh khi offline, ADR-004).
--   * Mọi bảng được đồng bộ có farm_id, version, created_at, updated_at, deleted_at.
--   * version lấy từ một sequence chung để làm con trỏ kéo thay đổi (pull cursor).
--   * Tiền NUMERIC(18,2), số lượng NUMERIC(18,3), đơn giá NUMERIC(18,4).

CREATE SEQUENCE sync_version_seq;

-- +goose StatementBegin
CREATE FUNCTION touch_sync_row() RETURNS trigger AS $$
BEGIN
    NEW.version := nextval('sync_version_seq');
    NEW.updated_at := now();
    IF TG_OP = 'INSERT' AND NEW.created_at IS NULL THEN
        NEW.created_at := now();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
-- +goose StatementEnd

-- ---------------------------------------------------------------------------
-- Danh tính và tổ chức
-- ---------------------------------------------------------------------------

CREATE TABLE users (
    id              UUID PRIMARY KEY,
    phone           TEXT NOT NULL UNIQUE,
    password_hash   TEXT NOT NULL,
    full_name       TEXT NOT NULL,
    privacy_consent_at TIMESTAMPTZ NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at      TIMESTAMPTZ
);

CREATE TABLE refresh_tokens (
    id          UUID PRIMARY KEY,
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    family_id   UUID NOT NULL,
    token_hash  TEXT NOT NULL UNIQUE,
    expires_at  TIMESTAMPTZ NOT NULL,
    revoked_at  TIMESTAMPTZ,
    replaced_by UUID,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX refresh_tokens_family_idx ON refresh_tokens(family_id);

CREATE TABLE login_attempts (
    phone        TEXT NOT NULL,
    attempted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    succeeded    BOOLEAN NOT NULL
);
CREATE INDEX login_attempts_phone_idx ON login_attempts(phone, attempted_at);

CREATE TABLE farms (
    id          UUID PRIMARY KEY,
    name        TEXT NOT NULL,
    owner_id    UUID NOT NULL REFERENCES users(id),
    currency    TEXT NOT NULL DEFAULT 'VND',
    timezone    TEXT NOT NULL DEFAULT 'Asia/Ho_Chi_Minh',
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);

CREATE TABLE farm_members (
    id                     UUID PRIMARY KEY,
    farm_id                UUID NOT NULL REFERENCES farms(id),
    user_id                UUID NOT NULL REFERENCES users(id),
    role                   TEXT NOT NULL CHECK (role IN ('OWNER','MANAGER','WORKER','VIEWER')),
    -- Quyền điều khiển bơm là quyền riêng, không đi kèm vai trò (ADR mục 5).
    can_control_irrigation BOOLEAN NOT NULL DEFAULT false,
    version                BIGINT NOT NULL DEFAULT 0,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at             TIMESTAMPTZ,
    UNIQUE (farm_id, user_id)
);

-- ---------------------------------------------------------------------------
-- Cấu trúc vườn
-- ---------------------------------------------------------------------------

CREATE TABLE varieties (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    name        TEXT NOT NULL,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);

CREATE TABLE attachments (
    id           UUID PRIMARY KEY,
    farm_id      UUID NOT NULL REFERENCES farms(id),
    owner_type   TEXT NOT NULL,
    owner_id     UUID NOT NULL,
    object_key   TEXT,
    content_type TEXT NOT NULL,
    size_bytes   BIGINT,
    width        INT,
    height       INT,
    uploaded_at  TIMESTAMPTZ,
    version      BIGINT NOT NULL DEFAULT 0,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at   TIMESTAMPTZ
);
CREATE INDEX attachments_owner_idx ON attachments(owner_type, owner_id);

CREATE TABLE orchards (
    id                 UUID PRIMARY KEY,
    farm_id            UUID NOT NULL REFERENCES farms(id),
    code               TEXT,
    name               TEXT NOT NULL,
    planting_area_code TEXT,
    area_ha            NUMERIC(12,4),
    planted_on         DATE,
    address            TEXT,
    latitude           NUMERIC(9,6),
    longitude          NUMERIC(9,6),
    notes              TEXT,
    status             TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','PAUSED','ARCHIVED')),
    cover_photo_id     UUID REFERENCES attachments(id),
    version            BIGINT NOT NULL DEFAULT 0,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at         TIMESTAMPTZ
);
CREATE INDEX orchards_farm_idx ON orchards(farm_id);

CREATE TABLE orchard_blocks (
    id                 UUID PRIMARY KEY,
    farm_id            UUID NOT NULL REFERENCES farms(id),
    orchard_id         UUID NOT NULL REFERENCES orchards(id),
    name               TEXT NOT NULL,
    variety_id         UUID REFERENCES varieties(id),
    area_ha            NUMERIC(12,4),
    planted_year       INT,
    planting_area_code TEXT,
    status             TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','ARCHIVED')),
    version            BIGINT NOT NULL DEFAULT 0,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at         TIMESTAMPTZ
);
CREATE INDEX orchard_blocks_orchard_idx ON orchard_blocks(orchard_id);

-- Lịch sử số cây (cây chết, trồng dặm). bearing_count = số cây đang cho trái (v1.3).
CREATE TABLE block_tree_counts (
    id             UUID PRIMARY KEY,
    farm_id        UUID NOT NULL REFERENCES farms(id),
    block_id       UUID NOT NULL REFERENCES orchard_blocks(id),
    effective_date DATE NOT NULL,
    tree_count     INT NOT NULL CHECK (tree_count >= 0),
    bearing_count  INT NOT NULL DEFAULT 0 CHECK (bearing_count >= 0),
    reason         TEXT,
    version        BIGINT NOT NULL DEFAULT 0,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at     TIMESTAMPTZ,
    CHECK (bearing_count <= tree_count)
);
CREATE INDEX block_tree_counts_block_idx ON block_tree_counts(block_id, effective_date DESC);

-- ---------------------------------------------------------------------------
-- Mùa vụ và canh tác
-- ---------------------------------------------------------------------------

CREATE TABLE growth_stage_templates (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    code        TEXT NOT NULL,
    name        TEXT NOT NULL,
    sort_order  INT NOT NULL,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ,
    UNIQUE (farm_id, code)
);

CREATE TABLE crop_cycles (
    id                    UUID PRIMARY KEY,
    farm_id               UUID NOT NULL REFERENCES farms(id),
    orchard_id            UUID NOT NULL REFERENCES orchards(id),
    name                  TEXT NOT NULL,
    start_date            DATE NOT NULL,
    end_date              DATE,
    status                TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','CLOSED','LOCKED')),
    expected_yield_min_kg NUMERIC(18,3),
    expected_yield_max_kg NUMERIC(18,3),
    version               BIGINT NOT NULL DEFAULT 0,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at            TIMESTAMPTZ
);
CREATE INDEX crop_cycles_orchard_idx ON crop_cycles(orchard_id, start_date DESC);

-- Chuyển giai đoạn là sự kiện, không ghi đè (ADR-016). block_id rỗng = cả vườn.
CREATE TABLE growth_stages (
    id                UUID PRIMARY KEY,
    farm_id           UUID NOT NULL REFERENCES farms(id),
    crop_cycle_id     UUID NOT NULL REFERENCES crop_cycles(id),
    block_id          UUID REFERENCES orchard_blocks(id),
    template_id       UUID NOT NULL REFERENCES growth_stage_templates(id),
    started_on        DATE NOT NULL,
    expected_end_date DATE,
    notes             TEXT,
    version           BIGINT NOT NULL DEFAULT 0,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at        TIMESTAMPTZ
);
CREATE INDEX growth_stages_cycle_idx ON growth_stages(crop_cycle_id, started_on DESC);

CREATE TABLE activity_types (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    code        TEXT NOT NULL,
    name        TEXT NOT NULL,
    sort_order  INT NOT NULL,
    is_system   BOOLEAN NOT NULL DEFAULT false,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ,
    UNIQUE (farm_id, code)
);

-- ---------------------------------------------------------------------------
-- Sản phẩm và đơn vị
-- ---------------------------------------------------------------------------

-- Đơn vị hệ thống có farm_id rỗng; trang trại có thể thêm đơn vị riêng.
CREATE TABLE units (
    id          UUID PRIMARY KEY,
    farm_id     UUID REFERENCES farms(id),
    code        TEXT NOT NULL,
    name        TEXT NOT NULL,
    dimension   TEXT NOT NULL CHECK (dimension IN ('MASS','VOLUME','COUNT','AREA','LABOR')),
    -- Hệ số về đơn vị chuẩn của cùng chiều (g cho MASS, ml cho VOLUME).
    to_canonical NUMERIC(18,6),
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);
CREATE UNIQUE INDEX units_system_code_idx ON units(code) WHERE farm_id IS NULL;
CREATE UNIQUE INDEX units_farm_code_idx ON units(farm_id, code) WHERE farm_id IS NOT NULL;

CREATE TABLE product_categories (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    code        TEXT NOT NULL,
    name        TEXT NOT NULL,
    sort_order  INT NOT NULL DEFAULT 0,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ,
    UNIQUE (farm_id, code)
);

CREATE TABLE products (
    id              UUID PRIMARY KEY,
    farm_id         UUID NOT NULL REFERENCES farms(id),
    category_id     UUID NOT NULL REFERENCES product_categories(id),
    name            TEXT NOT NULL,
    normalized_name TEXT NOT NULL,
    base_unit_id    UUID NOT NULL REFERENCES units(id),
    notes           TEXT,
    merged_into_id  UUID REFERENCES products(id),
    archived_at     TIMESTAMPTZ,
    version         BIGINT NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at      TIMESTAMPTZ
);
CREATE INDEX products_farm_name_idx ON products(farm_id, normalized_name);

-- Quy đổi theo sản phẩm: 1 <unit> = factor_to_base <base unit>. Ví dụ chai 1 L → 1000 ml.
CREATE TABLE unit_conversions (
    id             UUID PRIMARY KEY,
    farm_id        UUID NOT NULL REFERENCES farms(id),
    product_id     UUID NOT NULL REFERENCES products(id),
    unit_id        UUID NOT NULL REFERENCES units(id),
    factor_to_base NUMERIC(18,6) NOT NULL CHECK (factor_to_base > 0),
    version        BIGINT NOT NULL DEFAULT 0,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at     TIMESTAMPTZ,
    UNIQUE (product_id, unit_id)
);

CREATE TABLE pesticide_infos (
    product_id        UUID PRIMARY KEY REFERENCES products(id),
    farm_id           UUID NOT NULL REFERENCES farms(id),
    active_ingredient TEXT,
    formulation       TEXT,
    phi_days          INT CHECK (phi_days >= 0),
    registration_no   TEXT,
    version           BIGINT NOT NULL DEFAULT 0,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at        TIMESTAMPTZ
);

-- ---------------------------------------------------------------------------
-- Kho (ADR-017): nhập/xuất là sự kiện chỉ ghi thêm; tồn kho tính ra.
-- ---------------------------------------------------------------------------

CREATE TABLE purchases (
    id                 UUID PRIMARY KEY,
    farm_id            UUID NOT NULL REFERENCES farms(id),
    purchased_on       DATE NOT NULL,
    supplier_name      TEXT,
    is_opening_balance BOOLEAN NOT NULL DEFAULT false,
    status             TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','CONFIRMED','CANCELLED')),
    total_vnd          NUMERIC(18,2) NOT NULL DEFAULT 0,
    paid_on            DATE,
    notes              TEXT,
    created_by         UUID REFERENCES users(id),
    version            BIGINT NOT NULL DEFAULT 0,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at         TIMESTAMPTZ
);

CREATE TABLE purchase_items (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    purchase_id   UUID NOT NULL REFERENCES purchases(id),
    product_id    UUID NOT NULL REFERENCES products(id),
    quantity      NUMERIC(18,3) NOT NULL CHECK (quantity > 0),
    unit_id       UUID NOT NULL REFERENCES units(id),
    base_quantity NUMERIC(18,3) NOT NULL,
    unit_price    NUMERIC(18,4) NOT NULL CHECK (unit_price >= 0),
    amount_vnd    NUMERIC(18,2) NOT NULL,
    version       BIGINT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);

-- ---------------------------------------------------------------------------
-- Hoạt động canh tác
-- ---------------------------------------------------------------------------

CREATE TABLE farm_activities (
    id               UUID PRIMARY KEY,
    farm_id          UUID NOT NULL REFERENCES farms(id),
    activity_type_id UUID NOT NULL REFERENCES activity_types(id),
    -- Rỗng khi vườn đang "Chuẩn bị" (không có mùa vụ mở).
    crop_cycle_id    UUID REFERENCES crop_cycles(id),
    performed_on     DATE NOT NULL,
    status           TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','CONFIRMED','CANCELLED')),
    performed_by     TEXT,
    notes            TEXT,
    cancel_reason    TEXT,
    replaces_id      UUID REFERENCES farm_activities(id),
    created_by       UUID REFERENCES users(id),
    confirmed_at     TIMESTAMPTZ,
    version          BIGINT NOT NULL DEFAULT 0,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at       TIMESTAMPTZ
);
CREATE INDEX farm_activities_farm_date_idx ON farm_activities(farm_id, performed_on DESC);

-- Một hoạt động áp dụng cho nhiều vườn/khu vực; share = tỷ lệ chia số lượng.
CREATE TABLE activity_targets (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    activity_id UUID NOT NULL REFERENCES farm_activities(id),
    orchard_id  UUID NOT NULL REFERENCES orchards(id),
    block_id    UUID REFERENCES orchard_blocks(id),
    share       NUMERIC(9,6) NOT NULL DEFAULT 1 CHECK (share > 0 AND share <= 1),
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);
CREATE INDEX activity_targets_orchard_idx ON activity_targets(orchard_id);

CREATE TABLE activity_products (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    activity_id   UUID NOT NULL REFERENCES farm_activities(id),
    product_id    UUID NOT NULL REFERENCES products(id),
    quantity      NUMERIC(18,3) NOT NULL CHECK (quantity > 0),
    unit_id       UUID NOT NULL REFERENCES units(id),
    base_quantity NUMERIC(18,3) NOT NULL,
    dosage_note   TEXT,
    version       BIGINT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);

CREATE TABLE activity_labors (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    activity_id UUID NOT NULL REFERENCES farm_activities(id),
    description TEXT,
    workdays    NUMERIC(10,2) NOT NULL CHECK (workdays > 0),
    rate_vnd    NUMERIC(18,2) NOT NULL CHECK (rate_vnd >= 0),
    -- Server tính lại = workdays × rate_vnd (ADR-014).
    amount_vnd  NUMERIC(18,2) NOT NULL,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);

-- Biến động kho. base_quantity có dấu: nhập dương, xuất âm.
-- Giá xuất (unit_cost) do server tính khi đồng bộ theo bình quân gia quyền.
CREATE TABLE inventory_transactions (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    product_id    UUID NOT NULL REFERENCES products(id),
    txn_type      TEXT NOT NULL CHECK (txn_type IN ('OPENING','RECEIPT','ISSUE','ADJUSTMENT')),
    occurred_on   DATE NOT NULL,
    base_quantity NUMERIC(18,3) NOT NULL,
    unit_cost     NUMERIC(18,4),
    amount_vnd    NUMERIC(18,2),
    source_type   TEXT,
    source_id     UUID,
    orchard_id    UUID REFERENCES orchards(id),
    block_id      UUID REFERENCES orchard_blocks(id),
    crop_cycle_id UUID REFERENCES crop_cycles(id),
    reason        TEXT,
    version       BIGINT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);
CREATE INDEX inventory_txn_product_idx ON inventory_transactions(product_id, occurred_on);
CREATE INDEX inventory_txn_source_idx ON inventory_transactions(source_type, source_id);

-- ---------------------------------------------------------------------------
-- Tài chính, thu hoạch, bán hàng
-- ---------------------------------------------------------------------------

-- Sổ cái chi phí/doanh thu. kind:
--   EXPENSE           chi phí canh tác (vật tư đã dùng, nhân công, chi khác)
--   REVENUE           doanh thu
--   STOCK_PURCHASE    tiền mua vật tư nhập kho (chi tiền, không phải chi phí)
CREATE TABLE financial_transactions (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    kind          TEXT NOT NULL CHECK (kind IN ('EXPENSE','REVENUE','STOCK_PURCHASE')),
    category      TEXT NOT NULL,
    orchard_id    UUID REFERENCES orchards(id),
    crop_cycle_id UUID REFERENCES crop_cycles(id),
    occurred_on   DATE NOT NULL,
    paid_on       DATE,
    amount_vnd    NUMERIC(18,2) NOT NULL CHECK (amount_vnd >= 0),
    status        TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','CONFIRMED','CANCELLED')),
    description   TEXT,
    source_type   TEXT,
    source_id     UUID,
    created_by    UUID REFERENCES users(id),
    version       BIGINT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);
CREATE INDEX financial_txn_farm_date_idx ON financial_transactions(farm_id, occurred_on);
CREATE INDEX financial_txn_orchard_idx ON financial_transactions(orchard_id, occurred_on);

CREATE TABLE harvest_grades (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    name        TEXT NOT NULL,
    sort_order  INT NOT NULL,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);

CREATE TABLE harvests (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    orchard_id    UUID NOT NULL REFERENCES orchards(id),
    block_id      UUID REFERENCES orchard_blocks(id),
    crop_cycle_id UUID REFERENCES crop_cycles(id),
    harvested_on  DATE NOT NULL,
    status        TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','CONFIRMED','CANCELLED')),
    notes         TEXT,
    created_by    UUID REFERENCES users(id),
    version       BIGINT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);

CREATE TABLE harvest_items (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    harvest_id  UUID NOT NULL REFERENCES harvests(id),
    grade_id    UUID NOT NULL REFERENCES harvest_grades(id),
    weight_kg   NUMERIC(18,3) NOT NULL CHECK (weight_kg > 0),
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);

CREATE TABLE buyers (
    id              UUID PRIMARY KEY,
    farm_id         UUID NOT NULL REFERENCES farms(id),
    name            TEXT NOT NULL,
    normalized_name TEXT NOT NULL,
    phone           TEXT,
    notes           TEXT,
    merged_into_id  UUID REFERENCES buyers(id),
    version         BIGINT NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at      TIMESTAMPTZ
);

CREATE TABLE sales (
    id            UUID PRIMARY KEY,
    farm_id       UUID NOT NULL REFERENCES farms(id),
    buyer_id      UUID REFERENCES buyers(id),
    orchard_id    UUID REFERENCES orchards(id),
    crop_cycle_id UUID REFERENCES crop_cycles(id),
    sold_on       DATE NOT NULL,
    sale_type     TEXT NOT NULL CHECK (sale_type IN ('BY_WEIGHT','LUMP_SUM')),
    status        TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','CONFIRMED','CANCELLED')),
    total_vnd     NUMERIC(18,2) NOT NULL DEFAULT 0,
    notes         TEXT,
    created_by    UUID REFERENCES users(id),
    version       BIGINT NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at    TIMESTAMPTZ
);

CREATE TABLE sale_items (
    id             UUID PRIMARY KEY,
    farm_id        UUID NOT NULL REFERENCES farms(id),
    sale_id        UUID NOT NULL REFERENCES sales(id),
    grade_id       UUID REFERENCES harvest_grades(id),
    weight_kg      NUMERIC(18,3),
    unit_price_vnd NUMERIC(18,4),
    amount_vnd     NUMERIC(18,2) NOT NULL,
    version        BIGINT NOT NULL DEFAULT 0,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at     TIMESTAMPTZ
);

CREATE TABLE payments (
    id          UUID PRIMARY KEY,
    farm_id     UUID NOT NULL REFERENCES farms(id),
    sale_id     UUID NOT NULL REFERENCES sales(id),
    paid_on     DATE NOT NULL,
    amount_vnd  NUMERIC(18,2) NOT NULL CHECK (amount_vnd > 0),
    is_deposit  BOOLEAN NOT NULL DEFAULT false,
    method      TEXT,
    notes       TEXT,
    version     BIGINT NOT NULL DEFAULT 0,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at  TIMESTAMPTZ
);

-- ---------------------------------------------------------------------------
-- Kiểm toán và đồng bộ
-- ---------------------------------------------------------------------------

CREATE TABLE audit_logs (
    id          BIGSERIAL PRIMARY KEY,
    farm_id     UUID REFERENCES farms(id),
    user_id     UUID REFERENCES users(id),
    action      TEXT NOT NULL,
    entity_type TEXT NOT NULL,
    entity_id   UUID,
    payload     JSONB,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX audit_logs_entity_idx ON audit_logs(entity_type, entity_id);

CREATE TABLE idempotency_keys (
    key           TEXT NOT NULL,
    user_id       UUID NOT NULL REFERENCES users(id),
    response_code INT NOT NULL,
    response_body JSONB NOT NULL,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, key)
);

-- Gắn trigger version/updated_at cho mọi bảng được đồng bộ.
-- +goose StatementBegin
DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'farms','farm_members','varieties','attachments','orchards','orchard_blocks',
        'block_tree_counts','growth_stage_templates','crop_cycles','growth_stages',
        'activity_types','units','product_categories','products','unit_conversions',
        'pesticide_infos','purchases','purchase_items','farm_activities','activity_targets',
        'activity_products','activity_labors','inventory_transactions','financial_transactions',
        'harvest_grades','harvests','harvest_items','buyers','sales','sale_items','payments'
    ] LOOP
        EXECUTE format('CREATE TRIGGER %I_touch BEFORE INSERT OR UPDATE ON %I
                        FOR EACH ROW EXECUTE FUNCTION touch_sync_row()', t, t);
        EXECUTE format('CREATE INDEX %I_version_idx ON %I(version)', t, t);
    END LOOP;
END $$;
-- +goose StatementEnd

-- Đơn vị hệ thống (ADR mục 3, quyết định 2026-12-14: đơn vị theo chủng loại).
INSERT INTO units (id, farm_id, code, name, dimension, to_canonical) VALUES
    ('00000000-0000-0000-0001-000000000001', NULL, 'g',    'gam',        'MASS',   1),
    ('00000000-0000-0000-0001-000000000002', NULL, 'kg',   'kilôgam',    'MASS',   1000),
    ('00000000-0000-0000-0001-000000000003', NULL, 'ta',   'tạ',         'MASS',   100000),
    ('00000000-0000-0000-0001-000000000004', NULL, 'tan',  'tấn',        'MASS',   1000000),
    ('00000000-0000-0000-0001-000000000005', NULL, 'ml',   'mililít',    'VOLUME', 1),
    ('00000000-0000-0000-0001-000000000006', NULL, 'l',    'lít',        'VOLUME', 1000),
    ('00000000-0000-0000-0001-000000000007', NULL, 'chai', 'chai',       'COUNT',  NULL),
    ('00000000-0000-0000-0001-000000000008', NULL, 'goi',  'gói',        'COUNT',  NULL),
    ('00000000-0000-0000-0001-000000000009', NULL, 'bao',  'bao',        'COUNT',  NULL),
    ('00000000-0000-0000-0001-00000000000a', NULL, 'can',  'can',        'COUNT',  NULL),
    ('00000000-0000-0000-0001-00000000000b', NULL, 'cai',  'cái',        'COUNT',  1),
    ('00000000-0000-0000-0001-00000000000c', NULL, 'ha',   'héc-ta',     'AREA',   10000),
    ('00000000-0000-0000-0001-00000000000d', NULL, 'm2',   'mét vuông',  'AREA',   1),
    ('00000000-0000-0000-0001-00000000000e', NULL, 'cong', 'công',       'LABOR',  1);

-- +goose Down
DROP SCHEMA public CASCADE;
CREATE SCHEMA public;
