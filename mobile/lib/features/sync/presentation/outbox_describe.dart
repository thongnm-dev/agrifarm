import '../../../core/util/formatters.dart';

/// Tên loại bản ghi trong hàng đợi đồng bộ.
const outboxEntityLabels = {
  'orchard': 'Vườn',
  'orchard_block': 'Giống và số cây',
  'product': 'Sản phẩm',
  'crop_cycle': 'Mùa vụ',
  'growth_stage': 'Chuyển giai đoạn',
  'activity': 'Hoạt động',
  'harvest': 'Thu hoạch',
  'sale': 'Phiếu bán',
  'finance_txn': 'Khoản thu/chi',
  'buyer': 'Người mua',
  'supplier': 'Nhà cung cấp',
  'purchase': 'Nhập kho',
  'stock_count': 'Kiểm kê',
  'tree_count': 'Số cây',
  'task': 'Việc',
};

/// Một dòng trong màn Trạng thái đồng bộ: tiêu đề (loại + tên) và dòng mô tả ngắn
/// (vườn, ngày, số lượng, số tiền) để người dùng nhận ra đó là bản ghi nào.
/// Trước đây chỉ có "Thu hoạch:" và giờ tạo.
({String title, String detail}) describeOutboxOp({
  required String entityType,
  required String operation,
  required String path,
  required Map body,
  required Map<String, String> orchardNames,
}) {
  final label = outboxEntityLabels[entityType] ?? entityType;
  String? orchard(Object? id) => id == null ? null : orchardNames['$id'];
  String? date(Object? d) => d == null ? null : formatDate('$d');
  num n(Object? v) => num.tryParse('${v ?? ''}') ?? 0;
  final parts = <String?>[];
  String name;

  if (operation == 'ACTION') {
    final action = path.split('/').last;
    name = switch (action) {
      'complete' => 'đánh dấu xong',
      'cancel' => 'hủy',
      'confirm' => 'xác nhận',
      'close' => 'chốt vụ',
      _ => action,
    };
    return (title: '$label: $name', detail: '');
  }

  switch (entityType) {
    case 'harvest':
      final kg = ((body['items'] as List?) ?? const []).fold<num>(0, (s, it) => s + n((it as Map)['weight_kg']));
      name = kg > 0 ? '${formatQty(kg)} kg' : '';
      parts.addAll([orchard(body['orchard_id']), date(body['harvested_on'])]);
    case 'finance_txn':
      final kind = body['kind'] == 'REVENUE' ? 'Thu' : 'Chi';
      name = '$kind ${formatVnd(n(body['amount_vnd']))}';
      parts.addAll([body['description'] as String?, orchard(body['orchard_id']), date(body['occurred_on'])]);
    case 'sale':
      final items = (body['items'] as List?) ?? const [];
      final total = body['total_vnd'] != null
          ? n(body['total_vnd'])
          : items.fold<num>(0, (s, it) => s + n((it as Map)['weight_kg']) * n(it['unit_price_vnd']));
      name = formatVnd(total);
      parts.addAll([orchard(body['orchard_id']), date(body['sold_on'])]);
    case 'activity':
      final targets = ((body['targets'] as List?) ?? const []).map((t) => orchard((t as Map)['orchard_id'])).whereType<String>().toSet();
      name = targets.join(', ');
      parts.add(date(body['performed_on']));
    case 'task':
      name = '${body['title'] ?? ''}';
      parts.addAll([orchard(body['orchard_id']), if (body['due_on'] != null) 'hạn ${date(body['due_on'])}']);
    case 'purchase':
      final items = (body['items'] as List?) ?? const [];
      name = '${items.length} mặt hàng';
      parts.add(date(body['purchased_on']));
    case 'stock_count':
      name = '${body['name'] ?? ''}';
      parts.addAll(['đếm được ${formatQty(n(body['counted_quantity']))} ${unitLabel(body['unit_code'] as String?)}', date(body['counted_on'])]);
    case 'tree_count':
      name = '${body['tree_count']} cây';
      parts.addAll([body['reason'] as String?, date(body['effective_date'])]);
    default:
      name = '${body['name'] ?? body['title'] ?? ''}';
      parts.addAll([orchard(body['orchard_id']), date(body['performed_on'] ?? body['started_on'] ?? body['start_date'])]);
  }
  final verb = operation == 'UPDATE' ? ' (sửa)' : '';
  return (
    title: name.isEmpty ? '$label$verb' : '$label$verb: $name',
    detail: parts.whereType<String>().where((s) => s.isNotEmpty).join(' · '),
  );
}
