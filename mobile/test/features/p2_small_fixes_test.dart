import 'package:agrifarm/core/database/app_database.dart' hide Farm;
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/auth/domain/auth_state.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/catalog/domain/catalog.dart';
import 'package:agrifarm/features/dashboard/data/dashboard_scope.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/finance_providers.dart';
import 'package:agrifarm/features/finance/presentation/season_screens.dart';
import 'package:agrifarm/features/inventory/presentation/stock_screen.dart';
import 'package:agrifarm/features/shared_providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Auth extends AuthController {
  _Auth(this.farmId);
  final String farmId;
  @override
  Future<AuthState> build() async =>
      SignedIn(userId: 'u', fullName: 'A', phone: '0', farm: Farm(id: farmId, name: 'T', role: 'OWNER'));
}

ProductInfo product(String id, String name, {double stock = 0}) =>
    ProductInfo(id: id, name: name, categoryId: 'k', stockQty: stock, baseUnitCode: 'g');

void main() {
  test('tìm không phân biệt dấu và hoa thường', () {
    expect(matchesSearch('Phân NPK Đầu Trâu', ' phan npk dau '), isTrue);
    expect(matchesSearch('Phân NPK', 'phân'), isTrue);
    expect(matchesSearch('Aliette', ''), isTrue);
    expect(matchesSearch('Aliette', 'kali'), isFalse);
  });

  test('sản phẩm dùng gần đây: mới nhất trước, không trùng, tên dài không nhận nhầm tên ngắn', () {
    final products = [product('k', 'Kali'), product('kd', 'Kali đỏ'), product('a', 'Aliette 80WP')];
    expect(
      recentProductIds(['Kali đỏ 2 bao · Aliette 80WP 300 g', 'Làm cỏ quanh gốc', 'Aliette 80WP 100 g · Kali 1 kg'], products),
      ['kd', 'a', 'k'],
    );
  });

  group('vườn đang chọn', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.into(db.orchards).insert(OrchardsCompanion.insert(id: 'o1', farmId: 'f1', name: 'Vườn A', displayStatus: const Value('ACTIVE')));
    });
    tearDown(() => db.close());

    Future<ProviderContainer> start(String farmId) async {
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        authControllerProvider.overrideWith(() => _Auth(farmId)),
      ]);
      addTearDown(c.dispose);
      c.listen(dashboardScopeProvider, (_, _) {});
      await c.read(authControllerProvider.future);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return c;
    }

    test('mở lại app vẫn ở vườn đã chọn, trang trại khác không bị ảnh hưởng', () async {
      final c = await start('f1');
      expect(c.read(dashboardScopeProvider), isNull);
      c.read(dashboardScopeProvider.notifier).set('o1');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect((await start('f1')).read(dashboardScopeProvider), 'o1');
      expect((await start('f2')).read(dashboardScopeProvider), isNull);
    });

    test('vườn đã xóa thì về tất cả vườn; chọn lại "Tất cả" cũng được nhớ', () async {
      final c = await start('f1');
      c.read(dashboardScopeProvider.notifier).set('o1');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await db.delete(db.orchards).go();
      expect((await start('f1')).read(dashboardScopeProvider), isNull);
      c.read(dashboardScopeProvider.notifier).set(null);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect((await db.select(db.cachedResponses).getSingle()).body, '');
    });
  });

  Future<void> openStock(WidgetTester tester, String role, List<ProductInfo> products) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'T', role: role)),
        productsProvider.overrideWith((ref) => Stream.value(products)),
        warehousesProvider.overrideWith((ref) async => const []),
      ],
      child: const MaterialApp(home: StockScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('công nhân không thấy nút nhập kho', (tester) async {
    await openStock(tester, 'WORKER', const []);
    expect(find.text('Nhập kho'), findsNothing);
    expect(find.textContaining('Chủ vườn hoặc quản lý nhập kho'), findsOneWidget);
    await openStock(tester, 'WORKER', [product('a', 'Aliette', stock: 5)]);
    expect(find.text('Aliette'), findsOneWidget);
    expect(find.textContaining('Tiền hàng'), findsNothing);
    await openStock(tester, 'MANAGER', const []);
    expect(find.text('Nhập kho'), findsOneWidget);
  });

  testWidgets('tìm trong kho không cần gõ dấu', (tester) async {
    await openStock(tester, 'OWNER', [
      product('p', 'Phân bò hoai', stock: 5),
      for (var i = 0; i < 6; i++) product('$i', 'Thuốc $i', stock: 1),
    ]);
    await tester.enterText(find.byType(TextField), 'phan bo');
    await tester.pumpAndSettle();
    expect(find.text('Phân bò hoai'), findsOneWidget);
    expect(find.text('Thuốc 1'), findsNothing);
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.textContaining('Không có mặt hàng nào'), findsOneWidget);
  });

  testWidgets('vụ đang mở so chi phí cùng thời điểm, không báo giảm 100%', (tester) async {
    Map<String, dynamic> season(String status, {bool sameTime = false}) => {
      'status': status, 'crop_cycle_name': 'Vụ 2026', 'orchard_name': 'Vườn A', 'start_date': '2026-10-01', 'yield_kg': '0',
      'report': {'revenue_vnd': '0', 'expense_vnd': '2000000', 'profit_vnd': '-2000000', 'by_category': const []},
      'previous': {
        'crop_cycle_name': 'Vụ 2025', 'start_date': '2025-10-01', 'end_date': '2026-08-01', 'expense_vnd': '9000000',
        'revenue_vnd': '80000000', 'yield_kg': '1000', 'profit_vnd': '71000000',
        if (sameTime) ...{'same_time_to': '2025-12-23', 'same_time_expense_vnd': '1600000'},
      },
    };
    Future<void> open(Map<String, dynamic> s) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [seasonReportProvider.overrideWith((ref, id) async => Cached(s, DateTime.now()))],
        child: const MaterialApp(home: SeasonReportScreen(cycleId: 'c')),
      ));
      await tester.pumpAndSettle();
    }

    await open(season('OPEN', sameTime: true));
    expect(find.text('1.600.000đ'), findsOneWidget);
    expect(find.text('+25%'), findsOneWidget);
    expect(find.text('Tính đến 23/12/2025'), findsOneWidget);
    expect(find.textContaining('-100%'), findsNothing);
    // Máy chủ bản cũ chưa trả mốc cùng thời điểm: chỉ nêu số vụ trước.
    await open(season('OPEN'));
    expect(find.text('Chi phí cả vụ trước'), findsOneWidget);
    expect(find.text('Vụ trước, cùng thời điểm'), findsNothing);
    await open(season('CLOSED'));
    expect(find.textContaining('100%'), findsWidgets);
  });
}
