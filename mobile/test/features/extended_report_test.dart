import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/extended_report_screen.dart';
import 'package:agrifarm/features/finance/presentation/finance_providers.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final data = <String, Map<String, dynamic>>{
    'orchards': {
      'items': [
        {
          'name': 'Vườn A',
          'area_ha': '2',
          'bearing_trees': 100,
          'revenue_vnd': '90000000',
          'expense_vnd': '2600000',
          'profit_vnd': '87400000',
          'yield_kg': '1000',
          'profit_per_ha': '43700000',
          'kg_per_tree': '10',
          'cost_per_kg': '2600',
        },
        {
          'name': 'Vườn B',
          'area_ha': '1',
          'bearing_trees': 50,
          'revenue_vnd': '30000000',
          'expense_vnd': '1300000',
          'profit_vnd': '28700000',
          'yield_kg': '0',
          'profit_per_ha': '28700000',
          'kg_per_tree': null,
          'cost_per_kg': null,
        },
      ],
      'total': {
        'name': 'Tổng cộng',
        'area_ha': '3',
        'revenue_vnd': '120000000',
        'yield_kg': '1000',
        'profit_per_ha': '38700000',
        'kg_per_tree': '6.6667',
        'cost_per_kg': '3900',
      },
    },
    'materials': {
      'total_vnd': '3000000',
      'by_category': [
        {'name': 'Phân bón', 'amount_vnd': '3000000', 'percent': '100'},
      ],
      'items': [
        {
          'name': 'NPK',
          'base_unit_code': 'kg',
          'base_quantity': '150',
          'amount_vnd': '3000000',
          'percent': '100',
          'by_orchard': [
            {'name': 'Vườn A', 'base_quantity': '100', 'amount_vnd': '2000000'},
          ],
        },
      ],
    },
    'labor': {
      'workdays': '3',
      'amount_vnd': '900000',
      'avg_rate_vnd': '300000',
      'by_orchard': [
        {'name': 'Vườn A', 'workdays': '2', 'amount_vnd': '600000'},
      ],
      'by_activity_type': [],
      'monthly': [],
    },
    'sales': {
      'sale_count': 2,
      'amount_vnd': '120000000',
      'weight_kg': '1000',
      'lump_sum_count': 1,
      'lump_sum_vnd': '30000000',
      'by_buyer': [
        {'name': 'Chú Tư', 'sale_count': 1, 'weight_kg': '1000', 'amount_vnd': '90000000', 'avg_price_per_kg': '90000'},
        {'name': 'Chưa ghi tên', 'sale_count': 1, 'weight_kg': '0', 'amount_vnd': '30000000', 'avg_price_per_kg': null},
      ],
      'by_grade': [],
      'monthly': [],
    },
  };
  final asked = <ExtendedKey>[];

  Widget app() => ProviderScope(
    overrides: [
      currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
      orchardsProvider.overrideWith((ref) => Stream.value(const [])),
      extendedReportProvider.overrideWith((ref, k) async {
        asked.add(k);
        return Cached(data[k.kind]!, DateTime(2026, 12, 16));
      }),
    ],
    child: MaterialApp(theme: buildTheme(), home: const Scaffold(body: ExtendedReportBody(period: FinancePeriod.season))),
  );

  testWidgets('so sánh vườn, vật tư, nhân công, bán hàng', (tester) async {
    // Đặt kích thước cho cả view để MediaQuery khớp với bề ngang vẽ.
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    // Thẻ vườn + nhãn trên hai biểu đồ (lãi/ha, giá thành/kg). Vườn B chưa có giá thành nên không lên biểu đồ đó.
    expect(find.text('Vườn A'), findsNWidgets(3));
    expect(find.text('Vườn B'), findsNWidgets(2));
    expect(find.text('43,7 tr'), findsNWidgets(2));
    expect(find.text('2.600đ/kg'), findsNWidgets(2));
    expect(find.text('Cả trang trại: 3.900đ/kg'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2)); // vườn B bán bao vườn: không có kg/cây, giá thành
    expect(find.text('Tổng cộng'), findsOneWidget);
    expect(asked.first.orchardId, isNull);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Vật tư'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Vật tư'));
    await tester.pumpAndSettle();
    expect(find.text('NPK'), findsOneWidget);
    expect(find.text('150 kg · 100%'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Nhân công'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Nhân công'));
    await tester.pumpAndSettle();
    expect(find.text('300.000đ'), findsOneWidget);
    expect(find.text('2 công'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Bán hàng'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Bán hàng'));
    await tester.pumpAndSettle();
    expect(find.text('1 phiếu · 1.000 kg · TB 90.000đ/kg'), findsOneWidget);
    expect(find.text('Trong đó bán bao vườn'), findsOneWidget);
  });
}
