import 'package:agrifarm/app/app_shell.dart';
import 'package:agrifarm/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('bảng "+ Ghi nhận" đủ 8 mục, không tràn ở 360×780, chữ ${scale}x', (t) async {
      t.view.physicalSize = const Size(360, 780) * 3;
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(onPressed: () => showQuickActions(context, role: 'OWNER'), child: const Text('mở')),
            ),
          ),
        ),
      ));
      await t.tap(find.text('mở'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (final label in ['Phun thuốc', 'Bón phân', 'Xử lý gốc', 'Công việc khác', 'Thu hoạch', 'Phiếu bán', 'Thu/chi khác', 'Nhập kho']) {
        await t.scrollUntilVisible(find.text(label), 50, scrollable: find.byType(Scrollable).last);
        expect(t.getRect(find.text(label)).bottom, lessThanOrEqualTo(780));
      }
    });
  }

  testWidgets('chế độ đơn giản: chỉ còn nhóm Nhật ký vườn', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showQuickActions(context, role: 'OWNER', simple: true),
              child: const Text('mở'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('mở'));
    await t.pumpAndSettle();
    expect(find.text('Phun thuốc'), findsOneWidget);
    expect(find.text('Thu hoạch'), findsOneWidget);
    expect(find.text('Phiếu bán'), findsNothing);
    expect(find.text('Nhập kho'), findsNothing);
  });
}
