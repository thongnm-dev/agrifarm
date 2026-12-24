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

/// Số điện thoại Việt Nam dạng quen thuộc: "+84912000101" → "0912 000 101".
/// Server lưu dạng quốc tế; người dùng nhận ra số của mình ở dạng 0xxx.
/// Chữ cái trên ảnh đại diện: chữ đầu của tên (từ cuối họ tên kiểu Việt), khớp lời chào "Xin chào, Thông!".
String nameInitial(String? fullName) {
  final parts = (fullName ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  return String.fromCharCode(parts.last.runes.first).toUpperCase();
}

String formatPhone(String? phone) {
  if (phone == null || phone.isEmpty) return '';
  var d = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (d.startsWith('+84')) d = '0${d.substring(3)}';
  if (!RegExp(r'^0[0-9]{9}$').hasMatch(d)) return phone;
  return '${d.substring(0, 4)} ${d.substring(4, 7)} ${d.substring(7)}';
}

/// Số trong ô sửa (diện tích, tọa độ): bỏ số 0 thừa của server ("2.5000" → "2,5").
String formatDecimalInput(String? v) {
  if (v == null || v.isEmpty) return '';
  final n = num.tryParse(v);
  if (n == null) return v;
  final r = (n * 1000000).round() / 1000000;
  return formatNumber(r);
}

final _vnd = NumberFormat.decimalPattern('vi');

/// Tiền VND: 1.250.000đ
String formatVnd(num v) => '${_vnd.format(v.round())}đ';

/// Số lượng gọn: 2,5 / 125
String formatQty(num v) {
  final r = (v * 1000).round() / 1000;
  return formatNumber(r);
}

/// Số lượng kèm đơn vị; từ 1.000 g, 1.000 ml thì đổi sang kg, lít: "8.500 g" → "8,5 kg".
String formatBigQty(num v, String? unitCode) => switch (unitCode) {
  'g' when v.abs() >= 1000 => '${formatQty(v / 1000)} kg',
  'ml' when v.abs() >= 1000 => '${formatQty(v / 1000)} lít',
  _ => '${formatQty(v)} ${unitLabel(unitCode)}',
};

/// "2026-12-09" → "09/12/2026"
String formatDate(String isoDate) {
  final d = DateTime.tryParse(isoDate);
  return d == null ? isoDate : DateFormat('dd/MM/yyyy').format(d);
}

/// Ngày trong dòng danh sách: bỏ năm khi là năm nay ("16/12"), giống ngày của việc cần làm,
/// để dòng phụ còn chỗ cho tên vườn trên máy 360dp. Năm khác vẫn ghi đủ.
String formatListDate(String isoDate, {DateTime? now}) {
  final d = DateTime.tryParse(isoDate);
  if (d == null) return isoDate;
  return d.year == (now ?? DateTime.now()).year ? DateFormat('dd/MM').format(d) : DateFormat('dd/MM/yyyy').format(d);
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

const _accented = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _plain = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

/// Tìm theo tên, không phân biệt hoa thường và dấu: "phan" tìm thấy "Phân NPK".
bool matchesSearch(String name, String query) =>
    removeDiacritics(name.toLowerCase()).contains(removeDiacritics(query.trim().toLowerCase()));

/// Bỏ dấu tiếng Việt (chữ thường) để tìm kiếm không phân biệt dấu: "vườn" → "vuon".
String removeDiacritics(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = _accented.indexOf(ch);
    b.write(i < 0 ? ch : _plain[i]);
  }
  return b.toString();
}
