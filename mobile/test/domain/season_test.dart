import 'package:agrifarm/features/finance/presentation/season_screens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('giá thành/kg chỉ hiện khi đã có sản lượng', () {
    expect(costPerKgLabel(null), isNull);
    expect(costPerKgLabel('2291'), contains('/kg'));
    expect(costPerKgLabel('2291'), contains('2.291'));
  });
}
