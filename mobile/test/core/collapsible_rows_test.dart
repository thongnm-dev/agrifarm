import 'package:agrifarm/core/widgets/collapsible_rows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget app(int n) => MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CollapsibleRows(children: [for (var i = 0; i < n; i++) SizedBox(height: 48, child: Text('Vườn $i'))]),
      ),
    ),
  );

  testWidgets('nhiều vườn: hiện 3 dòng đầu, bấm Xem thêm thì hiện hết, Thu gọn thì về 3', (tester) async {
    await tester.pumpWidget(app(8));
    expect(find.text('Vườn 2'), findsOneWidget);
    expect(find.text('Vườn 3'), findsNothing);
    await tester.tap(find.text('Xem thêm 5 vườn'));
    await tester.pump();
    expect(find.text('Vườn 7'), findsOneWidget);
    await tester.tap(find.text('Thu gọn'));
    await tester.pump();
    expect(find.text('Vườn 3'), findsNothing);
  });

  testWidgets('chỉ dư 1 dòng: hiện luôn, không có nút', (tester) async {
    await tester.pumpWidget(app(4));
    expect(find.text('Vườn 3'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
  });
}
