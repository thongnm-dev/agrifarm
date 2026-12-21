import 'package:agrifarm/core/util/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('vi'));

  test('parseDecimalInput đọc số kiểu Việt Nam', () {
    expect(parseDecimalInput('2,5'), '2.5');
    expect(parseDecimalInput('1.234,5'), '1234.5');
    expect(parseDecimalInput(' 3 '), '3');
    expect(parseDecimalInput('0.8'), '0.8');
    expect(parseDecimalInput(''), isNull);
    expect(parseDecimalInput('abc'), isNull);
  });

  test('formatHectare hiển thị diện tích', () {
    expect(formatHectare('2.5000'), '2,5 ha');
    expect(formatHectare(null), '—');
  });

  test('số điện thoại hiển thị kiểu Việt Nam', () {
    expect(formatPhone('+84912000101'), '0912 000 101');
    expect(formatPhone('0912000101'), '0912 000 101');
    expect(formatPhone('+1 555 0100'), '+1 555 0100');
    expect(formatPhone(null), '');
  });

  test('số trong ô sửa bỏ số 0 thừa của server', () {
    expect(formatDecimalInput('2.5000'), '2,5');
    expect(formatDecimalInput('1234.5'), '1.234,5');
    expect(parseDecimalInput(formatDecimalInput('1234.5')), '1234.5');
    expect(formatDecimalInput(null), '');
  });

  test('formatListDate bỏ năm khi là năm nay', () {
    final now = DateTime(2026, 12, 19);
    expect(formatListDate('2026-12-16', now: now), '16/12');
    expect(formatListDate('2025-12-16', now: now), '16/12/2025');
  });

  test('bỏ dấu tiếng Việt để tìm vườn không cần gõ dấu', () {
    expect(removeDiacritics('vườn sầu riêng đông'), 'vuon sau rieng dong');
    expect(removeDiacritics('vuon a'), 'vuon a');
  });
}
