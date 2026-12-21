import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/finance_providers.dart';
import 'package:agrifarm/features/finance/presentation/season_analytics_screen.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Map<String, dynamic> season(String name, String status, String expense, String kg, String? costKg, {Map<String, dynamic>? change}) => {
    'crop_cycle_id': name,
    'crop_cycle_name': name,
    'orchard_name': 'Vườn A',
    'status': status,
    'start_date': '2026-01-01',
    'end_date': status == 'OPEN' ? null : '2026-12-31',
    'duration_days': 365,
    'bearing_trees': 100,
    'expense_vnd': expense,
    'revenue_vnd': '90000000',
    'profit_vnd': '75000000',
    'yield_kg': kg,
    'cost_per_kg': costKg,
    'kg_per_tree': '15',
    'profit_per_ha': '37500000',
    'return_pct': '500',
    'material_vnd': '10000000',
    'labor_vnd': '3000000',
    'other_expense_vnd': '2000000',
    'change': change,
  };
  final body = {
    'items': [
      // Vụ đang diễn ra: không hiện so sánh với cả vụ trước (số còn dở dang).
      season('Vụ 2027', 'OPEN', '5000000', '0', null, change: {
        'prev_crop_cycle_name': 'Vụ 2026',
        'expense_pct': '-70',
        'drivers': [
          {'key': 'SALARY', 'name': 'Lương', 'current_vnd': '1000000', 'previous_vnd': '4000000', 'delta_vnd': '-3000000'},
        ],
      }),
      season('Vụ 2026', 'CLOSED', '15000000', '1500', '10000', change: {
        'prev_crop_cycle_name': 'Vụ 2025',
        'expense_pct': '50',
        'revenue_pct': '0',
        'profit_pct': '-5',
        'yield_pct': '50',
        'cost_per_kg_pct': '0',
        'kg_per_tree_pct': '50',
        'drivers': [
          {'key': 'ELECTRICITY', 'name': 'Điện', 'current_vnd': '3000000', 'previous_vnd': '0', 'delta_vnd': '3000000'},
        ],
      }),
      season('Vụ 2025', 'CLOSED', '10000000', '1000', '10000'),
    ],
    'benchmark': {'closed_seasons': 1, 'cost_per_kg': '10000', 'kg_per_tree': '10'},
    'notes': ['Chỉ gồm bản ghi đã xác nhận.'],
  };
  final asked = <String?>[];

  testWidgets('so sánh mùa vụ: biểu đồ, thay đổi so với vụ trước', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
          orchardsProvider.overrideWith((ref) => Stream.value(const [])),
          seasonAnalyticsProvider.overrideWith((ref, orchardId) async {
            asked.add(orchardId);
            return Cached(body, DateTime(2026, 12, 16));
          }),
        ],
        child: MaterialApp(theme: buildTheme(), home: const Scaffold(body: SeasonAnalyticsBody())),
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, [null]);
    expect(find.text('Chi phí và doanh thu theo mùa vụ'), findsOneWidget);
    expect(find.text('Bình quân 1 vụ đã kết thúc: 10.000đ/kg'), findsOneWidget);
    expect(find.text('So với Vụ 2025'), findsOneWidget);
    expect(find.text('Điện: +3 tr (từ 0đ lên 3 tr)'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsWidgets);
    expect(find.text('+50%'), findsWidgets);
    expect(find.text('Đang diễn ra'), findsOneWidget);
    expect(find.text('So với Vụ 2026'), findsNothing);
    expect(find.text('-70%'), findsNothing);
  });
}
