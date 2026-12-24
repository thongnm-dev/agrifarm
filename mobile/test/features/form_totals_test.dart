import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/core/widgets/form_widgets.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/catalog/domain/catalog.dart';
import 'package:agrifarm/features/dashboard/data/dashboard_scope.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/presentation/finance_providers.dart';
import 'package:agrifarm/features/harvest/presentation/harvest_form_screen.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:agrifarm/features/sales/presentation/sale_form_screen.dart';
import 'package:agrifarm/features/shared_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Scope extends DashboardScope {
  @override
  String? build() => null;
}

/// UX-30: ô nhập không dựng lại cả form nữa, nên tổng tiền và lời hỏi khi rời form phải tự theo kịp.
void main() {
  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'T', role: 'OWNER')),
        dashboardScopeProvider.overrideWith(_Scope.new),
        orchardsProvider.overrideWith((ref) => Stream.value(const [])),
        ledgerProvider.overrideWith((ref, q) => Stream.value(const [])),
        catalogKindProvider.overrideWith((ref, kind) => Stream.value(const [
              CatalogEntry(id: 'g1', name: 'Loại 1'),
              CatalogEntry(id: 'g2', name: 'Loại 2'),
            ])),
      ],
      child: MaterialApp(home: screen),
    ));
    await tester.pumpAndSettle();
  }

  bool dirty(WidgetTester tester) => tester.widget<DiscardGuard>(find.byType(DiscardGuard)).dirty;

  testWidgets('phiếu bán: tổng giá trị và còn phải thu đổi khi gõ', (tester) async {
    await open(tester, const SaleFormScreen());
    expect(dirty(tester), isFalse);
    await tester.enterText(find.widgetWithText(TextField, 'Số kg').first, '120');
    await tester.enterText(find.widgetWithText(TextField, 'Giá/kg').first, '50000');
    await tester.enterText(find.widgetWithText(TextField, 'Tiền cọc / đã nhận'), '1000000');
    await tester.pump();
    expect(find.text(formatVnd(6000000)), findsOneWidget);
    expect(find.text('Còn phải thu: ${formatVnd(5000000)}'), findsOneWidget);
    expect(dirty(tester), isTrue);

    await tester.tap(find.text('Bao vườn'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Tổng giá trị trọn gói'), '9000000');
    await tester.pump();
    expect(find.text('Còn phải thu: ${formatVnd(8000000)}'), findsOneWidget);
  });

  testWidgets('thu hoạch: tổng kg đổi khi gõ', (tester) async {
    await open(tester, const HarvestFormScreen());
    expect(find.text('0 kg'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '75');
    await tester.enterText(find.byType(TextField).at(1), '25,5');
    await tester.pump();
    expect(find.text('100,5 kg'), findsOneWidget);
    expect(dirty(tester), isTrue);
  });
}
