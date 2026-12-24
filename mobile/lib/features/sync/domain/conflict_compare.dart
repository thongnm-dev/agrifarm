import '../../../core/util/formatters.dart';
import '../../activity/domain/activity.dart' show targetsLabel;
import '../../finance/domain/finance.dart' show financeCategoryName, money;

/// Một dòng so sánh giữa bản trên máy và bản trên máy chủ.
class ConflictField {
  const ConflictField(this.label, this.mine, this.server);
  final String label;
  final String mine;
  final String server;

  bool get differs => mine != server;

  /// Cả hai bản đều để trống: không cần nhắc tới.
  bool get bothEmpty => mine == _empty && server == _empty;
}

const _empty = 'Để trống';

/// Trạng thái không còn sửa được: chỉ chứng từ ở bản nháp mới sửa được trên máy chủ.
bool serverCopyLocked(String entityType, Map<String, dynamic> row) =>
    const {'activity', 'harvest', 'sale', 'finance_txn'}.contains(entityType) && row['status'] != 'DRAFT';

/// So bản đang chờ gửi ([mine], body của form) với bản hiện tại trên máy chủ ([server]).
/// [names] đổi id (vườn, sản phẩm, đơn vị, người mua, …) thành tên để hiện cho người dùng.
/// [showMoney] = false với công nhân: máy chủ ẩn tiền nên không so các ô tiền.
List<ConflictField> compareVersions({
  required String entityType,
  required Map<String, dynamic> mine,
  required Map<String, dynamic> server,
  required Map<String, String> names,
  bool showMoney = true,
}) {
  final known = {...names};
  _collectNames(server, known);

  String text(Object? v) => v == null || '$v'.trim().isEmpty ? _empty : '$v'.trim();
  String name(Object? id) => id == null ? _empty : known['$id'] ?? 'Mục khác';
  String date(Object? v) => v == null ? _empty : formatDate('$v');
  String vnd(Object? v) => v == null ? _empty : formatVnd(money(v));
  String qty(Object? v) => v == null || '$v'.isEmpty ? _empty : formatQty(money(v));
  // Thứ tự dòng không phải là khác biệt.
  String lines(Object? list, String? Function(Map) f) {
    final out = [for (final it in (list as List? ?? const [])) ?f(it as Map)]..sort();
    return out.isEmpty ? _empty : out.join('\n');
  }

  final out = <ConflictField>[];
  void add(String label, String Function(Map<String, dynamic> r) f) => out.add(ConflictField(label, f(mine), f(server)));
  // Chỉ so ô mà form có gửi: ô không gửi thì máy chủ giữ nguyên.
  void field(String label, String key, String Function(Object? v) f) {
    if (mine.containsKey(key)) add(label, (r) => f(r[key]));
  }

  switch (entityType) {
    case 'activity':
      field('Loại việc', 'activity_type_id', name);
      field('Ngày làm', 'performed_on', date);
      add('Nơi làm', (r) => text(targetsLabel([
        for (final t in (r['targets'] as List? ?? const []).cast<Map>())
          (orchardId: '${t['orchard_id']}', orchard: name(t['orchard_id']), block: t['block_id'] == null ? null : name(t['block_id'])),
      ])));
      add('Thuốc, phân', (r) => lines(r['products'], (p) => [
        '${name(p['product_id'])} ${qty(p['quantity'])} ${name(p['unit_id'])}',
        if (p['water_liters'] != null) 'pha ${qty(p['water_liters'])} lít nước',
        if ('${p['dosage_note'] ?? ''}'.isNotEmpty) '${p['dosage_note']}',
      ].join(', ')));
      add('Thuê người', (r) => lines(r['labors'],
          (l) => '${qty(l['workdays'])} công${showMoney ? ' × ${vnd(l['rate_vnd'])}' : ''}'));
      field('Trị sâu bệnh', 'target_note', text);
      field('Giai đoạn', 'growth_stage_template_id', name);
    case 'harvest':
      field('Vườn', 'orchard_id', name);
      field('Khu vực', 'block_id', (v) => v == null ? 'Cả vườn' : name(v));
      field('Ngày thu hoạch', 'harvested_on', date);
      add('Sản lượng', (r) => lines(r['items'], (i) => '${name(i['grade_id'])}: ${qty(i['weight_kg'])} kg'));
    case 'sale':
      field('Người mua', 'buyer_id', name);
      field('Vườn', 'orchard_id', name);
      field('Ngày bán', 'sold_on', date);
      field('Kiểu bán', 'sale_type', (v) => v == 'LUMP_SUM' ? 'Bao vườn' : 'Theo kg từng loại');
      add('Hàng bán', (r) => lines(r['items'],
          (i) => '${name(i['grade_id'])}: ${qty(i['weight_kg'])} kg × ${vnd(i['unit_price_vnd'])}'));
      add('Tổng giá trị', (r) => vnd(r['total_vnd'] ??
          (r['items'] as List? ?? const []).fold<double>(
              0, (s, i) => s + (money((i as Map)['weight_kg']) * money(i['unit_price_vnd'])).roundToDouble())));
    case 'finance_txn':
      field('Loại', 'kind', (v) => v == 'REVENUE' ? 'Khoản thu' : 'Khoản chi');
      field('Nhóm', 'category', (v) => financeCategoryName('$v'));
      field('Số tiền', 'amount_vnd', vnd);
      field('Ngày', 'occurred_on', date);
      field('Ngày trả tiền', 'paid_on', date);
      field('Vườn', 'orchard_id', (v) => v == null ? 'Chung trang trại' : name(v));
      field('Nội dung', 'description', text);
    case 'orchard':
      field('Tên vườn', 'name', text);
      field('Trạng thái', 'status', (v) => switch (v) {
        'PAUSED' => 'Tạm ngưng',
        'ARCHIVED' => 'Đã lưu trữ',
        _ => 'Đang hoạt động',
      });
      field('Mã vườn', 'code', text);
      field('Mã số vùng trồng', 'planting_area_code', text);
      field('Diện tích (ha)', 'area_ha', qty);
      field('Ngày trồng', 'planted_on', date);
      field('Địa chỉ', 'address', text);
      add('Vị trí', (r) => r['latitude'] == null || r['longitude'] == null
          ? _empty
          : '${money(r['latitude'])}, ${money(r['longitude'])}');
    case 'orchard_block':
      // Vườn không chia khu: khu ngầm "Cả vườn" chỉ để lưu giống và số cây, người dùng không biết tới tên này.
      if (mine['name'] != 'Cả vườn' || server['name'] != 'Cả vườn') field('Tên khu vực', 'name', text);
      field('Giống', 'variety_name', text);
      field('Diện tích (ha)', 'area_ha', qty);
      field('Năm trồng', 'planted_year', text);
    case 'product':
      field('Tên sản phẩm', 'name', text);
      field('Nhóm', 'category_id', name);
      field('Đơn vị gốc', 'base_unit_id', name);
      if (mine.containsKey('conversions')) {
        add('Quy đổi', (r) => lines(r['conversions'],
            (c) => '1 ${name(c['unit_id'])} = ${qty(c['factor_to_base'])} ${name(r['base_unit_id'])}'));
      }
      if (mine['pesticide'] != null || server['pesticide'] != null) {
        Object? pest(Map r, String key) => (r['pesticide'] as Map?)?[key];
        add('Dạng thuốc', (r) => text(pest(r, 'formulation')));
        add('Hoạt chất', (r) => text(pest(r, 'active_ingredient')));
        add('Cách ly', (r) => pest(r, 'phi_days') == null ? _empty : '${pest(r, 'phi_days')} ngày');
      }
    case 'task':
      field('Việc', 'title', text);
      field('Ngày hạn', 'due_on', date);
      field('Giờ', 'due_time', (v) => v == null ? 'Cả ngày' : '$v');
      field('Vườn', 'orchard_id', name);
      field('Loại việc', 'activity_type_code', name);
      field('Lặp lại', 'repeat_days', (v) => v == null ? 'Không lặp' : 'Mỗi $v ngày');
      field('Người làm', 'assignee_id', name);
  }
  field('Ghi chú', 'notes', text);
  if (mine.containsKey('confirm')) {
    out.add(ConflictField(
      'Trạng thái',
      mine['confirm'] == true ? 'Đã xác nhận' : 'Nháp',
      switch (server['status']) { 'CONFIRMED' => 'Đã xác nhận', 'CANCELLED' => 'Đã hủy', _ => 'Nháp' },
    ));
  }
  return out;
}

/// Bản máy chủ có sẵn tên đi kèm id (orchard_id + orchard_name, unit_id + unit_code, …).
void _collectNames(Object? node, Map<String, String> out) {
  if (node is List) {
    for (final e in node) {
      _collectNames(e, out);
    }
  } else if (node is Map) {
    for (final e in node.entries) {
      final key = '${e.key}';
      if (e.value is Map || e.value is List) _collectNames(e.value, out);
      if (e.value is! String || !key.endsWith('_id')) continue;
      final stem = key.substring(0, key.length - 3);
      final code = node['${stem}_code'];
      final label = node['${stem}_name'] ??
          (stem.endsWith('unit') && code is String ? unitLabel(code) : null) ??
          (stem == 'growth_stage_template' ? node['growth_stage_name'] : null);
      if (label is String) out['${e.value}'] = label;
    }
  }
}
