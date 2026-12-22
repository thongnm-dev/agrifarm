/// Danh mục mặc định cho trang trại tạo trên máy (dùng app không đăng nhập).
/// Phải giống backend/internal/farm/defaults.go và bảng units trong migrations/00001_init.sql:
/// khi chuyển trang trại lên tài khoản, danh mục được ghép với server theo mã (phân loại thu hoạch theo tên).
/// Test guest_catalog_test.dart đối chiếu hai bên.
const defaultCatalog = <String, List<(String?, String)>>{
  'growth_stage_templates': [
    ('POST_HARVEST', 'Sau thu hoạch'),
    ('VEGETATIVE_GROWTH', 'Phục hồi, sinh trưởng'),
    ('FLOWERING_PREPARATION', 'Chuẩn bị làm bông'),
    ('FLOWER_INDUCTION', 'Kích thích ra hoa'),
    ('FLOWERING', 'Ra hoa'),
    ('FRUIT_SET', 'Đậu trái'),
    ('FRUIT_DEVELOPMENT', 'Phát triển trái'),
    ('PRE_HARVEST', 'Trước thu hoạch'),
    ('HARVEST', 'Thu hoạch'),
  ],
  'activity_types': [
    ('SPRAY', 'Phun thuốc'),
    ('FERTILIZE', 'Bón phân'),
    ('PRUNE', 'Tỉa cành'),
    ('IRRIGATE', 'Tưới nước'),
    ('WEED', 'Làm cỏ'),
    ('ROOT_TREATMENT', 'Xử lý gốc'),
    ('FLOWERING_PREPARATION', 'Chuẩn bị làm bông'),
    ('FLOWER_INDUCTION', 'Kích thích ra hoa'),
    ('OTHER', 'Khác'),
  ],
  'product_categories': [
    ('PESTICIDE', 'Thuốc BVTV'),
    ('FERTILIZER', 'Phân bón'),
    ('GROWTH_REGULATOR', 'Chất điều hòa sinh trưởng'),
    ('TOOL', 'Dụng cụ'),
    ('OTHER', 'Khác'),
  ],
  'harvest_grades': [
    (null, 'Loại 1'),
    (null, 'Loại 2'),
    (null, 'Dạt / Kem'),
    (null, 'Hàng xô'),
  ],
};

/// Đơn vị hệ thống: id cố định, giống hệt trên server nên không cần đổi khi chuyển dữ liệu.
/// (số cuối của id, mã, tên, loại, hệ số về đơn vị chuẩn)
const _units = [
  ('1', 'g', 'gam', 'MASS', '1'),
  ('2', 'kg', 'kilôgam', 'MASS', '1000'),
  ('3', 'ta', 'tạ', 'MASS', '100000'),
  ('4', 'tan', 'tấn', 'MASS', '1000000'),
  ('5', 'ml', 'mililít', 'VOLUME', '1'),
  ('6', 'l', 'lít', 'VOLUME', '1000'),
  ('7', 'chai', 'chai', 'COUNT', null),
  ('8', 'goi', 'gói', 'COUNT', null),
  ('9', 'bao', 'bao', 'COUNT', null),
  ('a', 'can', 'can', 'COUNT', null),
  ('b', 'cai', 'cái', 'COUNT', '1'),
  ('c', 'ha', 'héc-ta', 'AREA', '10000'),
  ('d', 'm2', 'mét vuông', 'AREA', '1'),
  ('e', 'cong', 'công', 'LABOR', '1'),
];

/// Danh mục mặc định theo đúng dạng JSON của GET /catalog. [newId] sinh id cho từng mục.
Map<String, dynamic> defaultCatalogJson(String Function() newId) => {
  for (final e in defaultCatalog.entries)
    e.key: [
      for (final (i, (code, name)) in e.value.indexed)
        {'id': newId(), 'code': code, 'name': name, 'sort_order': i + 1},
    ],
  'units': [
    for (final (n, code, name, dimension, canonical) in _units)
      {
        'id': '00000000-0000-0000-0001-00000000000$n',
        'code': code,
        'name': name,
        'dimension': dimension,
        'to_canonical': canonical,
      },
  ],
};
