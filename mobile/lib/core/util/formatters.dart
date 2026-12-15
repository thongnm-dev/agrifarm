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
