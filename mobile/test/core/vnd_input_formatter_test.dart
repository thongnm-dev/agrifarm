import 'package:agrifarm/core/util/vnd_input_formatter.dart';
import 'package:agrifarm/features/finance/presentation/transaction_form_screen.dart' show parseVndInput;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue type(String text, [int? cursor]) => const VndInputFormatter().formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: cursor ?? text.length)),
    );

void main() {
  test('chèn dấu chấm hàng nghìn khi gõ và đọc lại đúng số', () {
    expect(type('4200000').text, '4.200.000');
    expect(type('350').text, '350');
    expect(type('1.2500').text, '12.500');
    expect(type('007').text, '7');
    expect(type('0').text, '0');
    expect(type('').text, '');
    expect(type('abc').text, '');
    expect(parseVndInput(type('4200000').text), 4200000);
  });

  test('con trỏ giữ đúng vị trí giữa các chữ số', () {
    // Gõ thêm "5" sau "1.2" trong "1.200" → "12.500"? Không: "1.2500" → "12.500", con trỏ sau "12.5".
    final v = type('1.2500', 4);
    expect(v.text, '12.500');
    expect(v.selection.baseOffset, 4);
    // Con trỏ cuối ô vẫn ở cuối.
    expect(type('42000').selection.baseOffset, '42.000'.length);
  });

  test('số đặt sẵn được nhóm hàng nghìn', () {
    expect(formatVndInput(4200000), '4.200.000');
    expect(formatVndInput(350000.4), '350.000');
  });
}
