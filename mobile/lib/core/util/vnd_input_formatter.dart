import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _group = NumberFormat.decimalPattern('vi');

/// Số tiền đã nhóm hàng nghìn để đặt sẵn vào ô nhập: 4200000 → "4.200.000".
String formatVndInput(num v) => _group.format(v.round());

/// Tự chèn dấu chấm hàng nghìn khi gõ số tiền ("4200000" → "4.200.000") để người dùng
/// đếm được số chữ số 0. Chỉ giữ chữ số; con trỏ đứng đúng chỗ đang gõ.
/// Các hàm đọc số tiền (parseVndInput, ...) đã bỏ dấu chấm nên không cần đổi.
class VndInputFormatter extends TextInputFormatter {
  const VndInputFormatter();

  static final _nonDigit = RegExp(r'[^0-9]');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(_nonDigit, '');
    if (digits.isEmpty) return const TextEditingValue();
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > 15) return oldValue;
    final text = _group.format(int.parse(digits));
    // Giữ nguyên số chữ số nằm bên phải con trỏ.
    final cursor = newValue.selection.isValid ? newValue.selection.extentOffset.clamp(0, newValue.text.length) : newValue.text.length;
    final digitsRight = newValue.text.substring(cursor).replaceAll(_nonDigit, '').length.clamp(0, digits.length);
    var pos = text.length;
    var seen = 0;
    while (pos > 0 && seen < digitsRight) {
      pos--;
      if (_nonDigit.hasMatch(text[pos]) == false) seen++;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: pos));
  }
}
