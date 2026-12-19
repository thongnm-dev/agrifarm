import 'package:intl/intl.dart';

final _number = NumberFormat.decimalPattern('vi');

/// Định dạng số kiểu Việt Nam: 1.234,5
String formatNumber(num v) => _number.format(v);

/// Hiển thị diện tích từ chuỗi thập phân của server ("2.5000" → "2,5").
String formatHectare(String? v) {
  if (v == null || v.isEmpty) return '—';
  final n = num.tryParse(v);
  return n == null ? v : '${formatNumber(n)} ha';
}

/// Đọc số người dùng nhập theo kiểu Việt Nam ("2,5") về dạng server ("2.5").
String? parseDecimalInput(String raw) {
  final t = raw.trim().replaceAll(' ', '');
  if (t.isEmpty) return null;
  final normalized = t.contains(',') ? t.replaceAll('.', '').replaceAll(',', '.') : t;
  return num.tryParse(normalized) == null ? null : normalized;
}

final _vnd = NumberFormat.decimalPattern('vi');

/// Tiền VND: 1.250.000đ
String formatVnd(num v) => '${_vnd.format(v.round())}đ';

/// Số lượng gọn: 2,5 / 125
String formatQty(num v) {
  final r = (v * 1000).round() / 1000;
  return formatNumber(r);
}

/// "2026-12-09" → "09/12/2026"
String formatDate(String isoDate) {
  final d = DateTime.tryParse(isoDate);
  return d == null ? isoDate : DateFormat('dd/MM/yyyy').format(d);
}

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// Tên đơn vị để hiện cho người dùng. Mã đơn vị trong danh mục viết không dấu (`goi`, `ta`, `tan`, `cong`)
/// vì dùng làm khóa; nông dân đọc "goi" dễ nhầm, nên luôn hiện bằng chữ có dấu.
String unitLabel(String? code) => switch (code) {
  null => '',
  'ta' => 'tạ',
  'tan' => 'tấn',
  'goi' => 'gói',
  'cai' => 'cái',
  'cong' => 'công',
  'l' => 'lít',
  'm2' => 'm²',
  _ => code,
};
