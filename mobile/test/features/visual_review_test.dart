import 'dart:convert';

import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/database/app_database.dart' hide Farm, Orchard;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/network/api_exception.dart';
import 'package:agrifarm/core/network/retry.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/core/widgets/chip_scroll_row.dart';
import 'package:agrifarm/core/widgets/collapsing_fab.dart';
import 'package:agrifarm/core/widgets/load_error.dart';
import 'package:agrifarm/core/widgets/form_widgets.dart';
import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/activity/presentation/activity_form_screen.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/catalog/domain/catalog.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/presentation/allocation_screen.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:agrifarm/features/shared_providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Các lỗi tìm thấy ở đợt kiểm tra trực quan 2026-12-22 (VI-01..24), giữ để không tái phát.
void main() {
  void phone(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('ghi hoạt động', () {
    Widget app({List<Orchard> orchards = const [], List<UnitInfo> units = const []}) => ProviderScope(
      overrides: [
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
        orchardsProvider.overrideWith((ref) => Stream.value(orchards)),
        openCyclesProvider.overrideWith((ref) => Stream.value(const {})),
        blocksProvider.overrideWith((ref, id) => Stream.value(const [])),
        catalogKindProvider.overrideWith(
          (ref, kind) => Stream.value(
            kind == 'activity_type' ? const [CatalogEntry(id: 't1', code: 'SPRAY', name: 'Phun thuốc')] : const [],
          ),
        ),
        unitsProvider.overrideWith((ref) => Stream.value(units)),
        productsProvider.overrideWith(
          (ref) => Stream.value(const [
            ProductInfo(
              id: 'p1',
              name: 'Ridomil',
              categoryId: 'c1',
              categoryCode: 'PESTICIDE',
              baseUnitId: 'u1',
              baseUnitCode: 'kg',
              stockQty: 5,
            ),
          ]),
        ),
      ],
      child: MaterialApp(theme: buildTheme(), home: const ActivityFormScreen(typeCode: 'SPRAY')),
    );
    const orchard = Orchard(
      id: 'o1',
      farmId: 'f1',
      name: 'Vườn A',
      status: 'ACTIVE',
      displayStatus: OrchardDisplayStatus.active,
      syncState: SyncState.synced,
    );
    const kg = UnitInfo(id: 'u1', code: 'kg', name: 'Ki-lô-gam', dimension: 'MASS');

    testWidgets('VI-01, VI-02: chọn thuốc, nhập số lượng thì có dòng trong phiếu và hộp thoại đóng êm', (tester) async {
      phone(tester);
      await tester.pumpWidget(app(orchards: const [orchard], units: const [kg]));
      await tester.pumpAndSettle();
      final add = find.text('Thêm');
      await tester.scrollUntilVisible(add, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ridomil'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).first, '2');
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Ridomil'), findsOneWidget);
    });

    testWidgets('UX-30: gõ công và tiền công thì tổng tạm tính đổi ngay, rời form thì được hỏi', (tester) async {
      phone(tester, size: const Size(390, 1600));
      await tester.pumpWidget(app(orchards: const [orchard], units: const [kg]));
      await tester.pumpAndSettle();
      final guard = find.byType(DiscardGuard);
      expect(find.text('Tổng chi phí'), findsNothing);
      expect(tester.widget<DiscardGuard>(guard).dirty, isFalse);
      await tester.enterText(find.widgetWithText(TextField, 'Số công'), '2');
      await tester.enterText(find.widgetWithText(TextField, 'Tiền 1 công'), '300000');
      await tester.pump();
      expect(find.text(formatVnd(600000)), findsOneWidget);
      expect(tester.widget<DiscardGuard>(guard).dirty, isTrue);
      await tester.enterText(find.widgetWithText(TextField, 'Số công'), '');
      await tester.enterText(find.widgetWithText(TextField, 'Tiền 1 công'), '');
      await tester.pump();
      expect(find.text('Tổng chi phí'), findsNothing);
      expect(tester.widget<DiscardGuard>(guard).dirty, isFalse);
    });

    testWidgets('chưa đồng bộ đơn vị tính: báo cho người dùng thay vì im lặng', (tester) async {
      phone(tester);
      await tester.pumpWidget(app(orchards: const [orchard]));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Thêm'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Thêm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ridomil'));
      await tester.pumpAndSettle();
      expect(find.text(unitsMissingText), findsOneWidget);
    });

    testWidgets('VI-21: chưa có vườn thì chỉ đường thêm vườn', (tester) async {
      phone(tester);
      await tester.pumpWidget(app(units: const [kg]));
      await tester.pumpAndSettle();
      expect(find.text('Thêm vườn trước đã'), findsOneWidget);
      expect(find.text('Thêm vườn'), findsOneWidget);
    });
  });

  group('VI-20: lấy lần ghi trước', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> add(String id, String date, {String status = 'CONFIRMED', Map<String, dynamic>? payload}) =>
        db.into(db.activities).insert(
          ActivitiesCompanion.insert(
            id: id,
            farmId: 'f1',
            typeCode: 'SPRAY',
            typeName: 'Phun thuốc',
            performedOn: date,
            status: status,
            orchardIds: '["o1"]',
            orchardNames: 'Vườn A',
            payload: payload == null ? const Value.absent() : Value(jsonEncode(payload)),
          ),
        );

    test('lấy bản mới nhất theo ngày làm, bỏ bản đã hủy', () async {
      final repo = ActivityRepository(ApiClient(storage: TokenStorage(), onSessionExpired: () {}), db);
      await add('cu', '2026-12-01', payload: {'n': 1});
      await add('moi', '2026-12-10', payload: {'n': 2});
      await add('huy', '2026-12-12', status: 'CANCELLED', payload: {'n': 3});
      expect(await repo.lastPayload('f1', 'SPRAY'), {'n': 2});
      expect(await repo.lastPayload('f1', 'FERTILIZE'), isNull);
    });

    test('bản đồng bộ về không kèm nội dung thì hỏi server', () async {
      final api = _FakeApi();
      final repo = ActivityRepository(api, db);
      await add('server', '2026-12-10');
      expect(await repo.lastPayload('f1', 'SPRAY'), {'id': 'server'});
      expect(api.paths, ['/farms/f1/activities/server']);
    });
  });

  group('VI-03: phân bổ theo tỷ lệ', () {
    test('tổng sau làm tròn luôn đúng 100', () {
      for (final shares in [
        [100 / 3, 100 / 3, 100 / 3],
        [100 / 7, 200 / 7, 400 / 7],
        [for (var i = 0; i < 8; i++) 12.5],
      ]) {
        final tenths = roundShares(shares).fold(0, (s, v) => s + (v * 10).round());
        expect(tenths, 1000);
      }
      expect(roundShares(const []), isEmpty);
      expect(roundShares(const [0, 0]), [0, 0]);
    });
  });

  testWidgets('VI-04: hàng chip tự trượt tới chip đang chọn mà không cuộn cả trang', (tester) async {
    phone(tester, size: const Size(360, 640));
    final page = ScrollController();
    addTearDown(page.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          controller: page,
          child: Column(children: [
            const SizedBox(height: 700),
            ChipScrollRow(children: [
              for (var i = 0; i < 12; i++) ChoiceChip(label: Text('Lựa chọn $i'), selected: i == 9, onSelected: (_) {}),
            ]),
            const SizedBox(height: 900),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(page.offset, 0);
    expect(tester.getRect(find.text('Lựa chọn 9')).right, lessThanOrEqualTo(360));
  });

  group('VI-06: lỗi tải dữ liệu', () {
    test('thử lại ít lần rồi báo lỗi', () {
      const network = ApiException('NETWORK', '');
      const server = ApiException('X', '', statusCode: 500);
      const denied = ApiException('X', 'Không có quyền', statusCode: 403);
      expect([appRetry(0, network), appRetry(1, network)], [isNotNull, isNull]);
      expect([appRetry(1, server), appRetry(2, server)], [isNotNull, isNull]);
      expect(appRetry(0, denied), isNull);
      expect(loadErrorText(denied), 'Không có quyền');
      expect(loadErrorText(StateError('chi tiết kỹ thuật')), isNot(contains('kỹ thuật')));
    });

    testWidgets('nút Thử lại tải lại dữ liệu', (tester) async {
      var calls = 0;
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: LoadError(what: 'danh sách kho', error: null, onRetry: () async => calls++),
          ),
        ),
      ));
      expect(find.text('Chưa tải được danh sách kho'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  });

  test('VI-13: chữ màu trạng thái đủ tương phản 4,5:1 trên nền trắng', () {
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + 0.05) / (l[0] + 0.05);
    }

    for (final c in [
      AppColors.textSecondary,
      AppColors.successText,
      AppColors.warningText,
      AppColors.costText,
      AppColors.info,
      AppColors.error,
    ]) {
      expect(contrast(c, Colors.white), greaterThanOrEqualTo(4.5), reason: '$c');
    }
  });

  testWidgets('VI-15: nút Ghi nhận thu gọn khi cuộn xuống, mở lại khi cuộn lên', (tester) async {
    phone(tester);
    await tester.pumpWidget(MaterialApp(
      home: CollapsingFab(
        builder: (context, extended) => Scaffold(
          body: ListView(children: const [SizedBox(height: 3000)]),
          bottomNavigationBar: Text(extended ? 'dài' : 'gọn'),
        ),
      ),
    ));
    expect(find.text('dài'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('gọn'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(find.text('dài'), findsOneWidget);
  });
}

class _FakeApi extends ApiClient {
  _FakeApi() : super(storage: TokenStorage(), onSessionExpired: () {});
  final paths = <String>[];

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    paths.add(path);
    return {'id': path.split('/').last};
  }
}
