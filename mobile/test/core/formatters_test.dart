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
}
