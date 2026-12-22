import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/finance_providers.dart';
import 'package:agrifarm/features/finance/presentation/trends_screen.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Map<String, dynamic> point(int i) {
    final y = 2025 + i ~/ 12, m = i % 12 + 1;
    final last = i == 23;
    return {
      'month': '$y-${m.toString().padLeft(2, '0')}',
      'expense_vnd': last ? '5000000' : '0',
      'material_vnd': '0',
      'labor_vnd': '0',
      'other_expense_vnd': last ? '5000000' : '0',
      'revenue_vnd': '0',
      'yield_kg': last ? '1200' : '0',
      'avg_price_per_kg': last ? '85000' : null,
    };
  }

  final body = {
    'points': [for (var i = 0; i < 24; i++) point(i)],
    'yoy': {
      'complete': true,
      'expense_vnd': ['5000000', '2000000'],
      'revenue_vnd': ['0', '0'],
      'yield_kg': ['1200', '0'],
      'expense_pct': '150',
      'revenue_pct': null,
      'yield_pct': null,
    },
    'anomalies': [
      {
        'month': '2026-12',
        'kind': 'EXPENSE_SPIKE',
        'severity': 'MEDIUM',
        'name': 'Xăng dầu',
        'message': 'Chi Xăng dầu tháng 12/2026 là 5 triệu, cao hơn 150% so với cùng tháng năm trước (2 triệu).',
      },
    ],
    'rules': ['Chỉ xét 12 tháng gần nhất.'],
  };

  testWidgets('xu hướng: bất thường, so cùng kỳ, biểu đồ', (tester) async {
    // Đặt kích thước cho cả view để MediaQuery khớp với bề ngang vẽ.
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
          orchardsProvider.overrideWith((ref) => Stream.value(const [])),
          trendsProvider.overrideWith((ref, orchardId) async => Cached(body, DateTime(2026, 12, 16))),
        ],
        child: MaterialApp(theme: buildTheme(), home: const Scaffold(body: TrendsBody())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Xăng dầu · 12/2026'), findsOneWidget);
    expect(find.text('+150%'), findsOneWidget);
    expect(find.text('1.200 kg'), findsWidgets);
    expect(find.text('85.000đ/kg'), findsOneWidget);
    expect(find.text('Thu chi theo tháng'), findsOneWidget);
  });
}
