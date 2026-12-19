import 'package:agrifarm/core/widgets/chip_scroll_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('nhiều chip: nằm trên một dòng và trượt ngang được', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChipScrollRow(children: [
          for (var i = 0; i < 12; i++) ChoiceChip(label: Text('Lựa chọn $i'), selected: i == 0, onSelected: (_) {}),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    final ys = {for (var i = 0; i < 12; i++) tester.getTopLeft(find.text('Lựa chọn $i')).dy};
    expect(ys, hasLength(1), reason: 'mọi chip cùng một dòng');
    expect(tester.getTopLeft(find.text('Lựa chọn 11')).dx, greaterThan(360));

    await tester.drag(find.byType(ChipScrollRow), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopRight(find.text('Lựa chọn 11')).dx, lessThanOrEqualTo(360));
  });

  testWidgets('chip đã chọn nằm ngoài màn hình được cuộn vào khi mở (form sửa)', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChipScrollRow(children: [
          for (var i = 0; i < 12; i++) ChoiceChip(label: Text('Lựa chọn $i'), selected: i == 9, onSelected: (_) {}),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    final r = tester.getRect(find.text('Lựa chọn 9'));
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(360));
  });
}
