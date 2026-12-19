import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/finance_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Vòng rà soát 4: doanh thu vài trăm triệu làm cột chi phí gần như không thấy khi chung một thang.
void main() {
  Future<void> pump(WidgetTester tester, List<MonthPoint> pts) => tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SizedBox(width: 360, child: MonthBars(points: pts)))),
      );

  testWidgets('doanh thu gấp nhiều lần chi phí: tách hai biểu đồ', (tester) async {
    await pump(tester, const [
      MonthPoint('2026-05', 12e6, 0),
      MonthPoint('2026-06', 8e6, 450e6),
      MonthPoint('2026-07', 10e6, 300e6),
    ]);
    expect(find.text('Chi phí (đã dùng)'), findsOneWidget);
    expect(find.text('Doanh thu'), findsOneWidget);
    expect(find.text('Chạm vào một tháng để xem số tiền.'), findsOneWidget);
    // Mỗi tháng xuất hiện một lần ở mỗi biểu đồ.
    expect(find.text('T6'), findsNWidgets(2));
  });

  testWidgets('chi phí và doanh thu cùng cỡ: một biểu đồ cột đôi', (tester) async {
    await pump(tester, const [MonthPoint('2026-05', 12e6, 20e6), MonthPoint('2026-06', 8e6, 15e6)]);
    expect(find.text('T6'), findsOneWidget);
    expect(find.text('Chạm vào một tháng để xem số tiền.'), findsNothing);
  });
}
