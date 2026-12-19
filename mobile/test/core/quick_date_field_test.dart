import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/core/widgets/quick_date_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('vi'));

  Future<DateTime> pumpField(WidgetTester tester, DateTime initial, {required String tap}) async {
    var value = initial;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => QuickDateField(
            label: 'Ngày làm',
            value: value,
            onChanged: (d) => setState(() => value = d),
          ),
        ),
      ),
    ));
    await tester.tap(find.text(tap));
    await tester.pump();
    return value;
  }

  testWidgets('chọn "Hôm qua" bằng một chạm', (tester) async {
    final now = DateTime.now();
    final v = await pumpField(tester, now, tap: 'Hôm qua');
    final y = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
    expect(v, y);
  });

  testWidgets('ngày cũ hơn hôm qua hiện chính ngày đó ở chip thứ ba', (tester) async {
    final old = DateTime(2026, 3, 5);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: QuickDateField(label: 'Ngày', value: old, onChanged: (_) {})),
    ));
    expect(find.text('05/03/2026'), findsOneWidget);
    expect(find.text('Khác'), findsNothing);
  });

  test('đơn vị hiện có dấu', () {
    expect(unitLabel('goi'), 'gói');
    expect(unitLabel('tan'), 'tấn');
    expect(unitLabel('kg'), 'kg');
    expect(unitLabel(null), '');
  });

  testWidgets('ngày của việc sắp làm: chip "Ngày mai" thay cho "Hôm qua"', (tester) async {
    var value = DateTime.now();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => QuickDateField(
            label: 'Ngày làm',
            value: value,
            future: true,
            onChanged: (d) => setState(() => value = d),
          ),
        ),
      ),
    ));
    expect(find.text('Hôm qua'), findsNothing);
    await tester.tap(find.text('Ngày mai'));
    await tester.pump();
    final now = DateTime.now();
    expect(value, DateTime(now.year, now.month, now.day).add(const Duration(days: 1)));
  });
}

