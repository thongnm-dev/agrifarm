import 'dart:convert';

import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/database/app_database.dart' hide Farm;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/network/api_exception.dart';
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/sync_service.dart';
import 'package:agrifarm/core/widgets/soft_widgets.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/activity/domain/activity.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/catalog/data/catalog_repository.dart';
import 'package:agrifarm/features/crop_cycle/data/crop_cycle_repository.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/finance_widgets.dart';
import 'package:agrifarm/features/guest/presentation/guest_providers.dart';
import 'package:agrifarm/features/iot/domain/iot.dart';
import 'package:agrifarm/features/iot/presentation/iot_widgets.dart';
import 'package:agrifarm/features/orchard/data/orchard_repository.dart';
import 'package:agrifarm/features/sync/domain/conflict_compare.dart';
import 'package:agrifarm/features/sync/presentation/conflict_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Máy chủ giả cho một khoản thu/chi: so version như server thật và nhớ kết quả theo op_id.
class _Server extends ApiClient {
  _Server(this.row) : super(storage: TokenStorage(), onSessionExpired: () {});
  Map<String, dynamic> row;
  bool offline = false;
  final _byOp = <String, Map<String, dynamic>>{};
  final pushes = <Map>[];

  @override
  Future<Map<String, dynamic>> post(String path, {Object? body, bool auth = true, String? idempotencyKey}) async {
    if (offline) throw const ApiException('NETWORK', '');
    return {
      'results': [for (final op in ((body as Map)['ops'] as List).cast<Map>()) _byOp.putIfAbsent(op['op_id'] as String, () => _apply(op))],
    };
  }

  Map<String, dynamic> _apply(Map op) {
    pushes.add(op);
    final r = {'op_id': op['op_id']};
    if (row['status'] != 'DRAFT') return {...r, 'status': 'conflict', 'error': {'code': 'NOT_DRAFT', 'message': 'Đã xác nhận'}, 'row': row};
    if (op['base_version'] != row['version']) {
      return {...r, 'status': 'conflict', 'error': {'code': 'VERSION_CONFLICT', 'message': 'Đã đổi ở nơi khác'}, 'row': row};
    }
    final b = op['body'] as Map;
    if (b['amount_vnd'] == '0') return {...r, 'status': 'rejected', 'error': {'code': 'VALIDATION', 'message': 'Số tiền phải lớn hơn 0'}};
    row = {...row, for (final k in ['amount_vnd', 'description', 'occurred_on']) k: b[k], 'version': (row['version'] as int) + 1};
    return {...r, 'status': 'applied', 'row': row};
  }

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    if (offline) throw const ApiException('NETWORK', '');
    if (path.contains('/sync/pull')) return {'changes': [], 'next_cursor': 0, 'has_more': false};
    return row;
  }
}

Map<String, dynamic> _txn({int version = 5, String amount = '100000', String note = 'Dầu', String status = 'DRAFT'}) => {
  'id': 't1', 'farm_id': 'f1', 'kind': 'EXPENSE', 'category': 'OTHER_EXPENSE', 'orchard_id': null, 'occurred_on': '2026-12-01',
  'paid_on': null, 'amount_vnd': amount, 'description': note, 'status': status, 'version': version,
};

void main() {
  late AppDatabase db;
  late _Server api;
  late FinanceRepository finance;
  late SyncService sync;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    api = _Server(_txn());
    finance = FinanceRepository(api, db);
    sync = SyncService(api, db, OrchardRepository(api, db), CatalogRepository(api, db), CropCycleRepository(api, db),
        ActivityRepository(api, db), finance);
    await finance.saveServerRow(LedgerKind.financeTxn, _txn());
  });

  Future<void> edit(String amount) => finance.saveTransaction('f1',
      kind: 'EXPENSE', category: 'OTHER_EXPENSE', amount: double.parse(amount), occurredOn: '2026-12-01', description: 'Dầu', confirm: false, editId: 't1');
  Future<SyncOutboxData> op() async => (await db.select(db.syncOutbox).get()).single;
  Future<LedgerRecord> local() => db.select(db.ledgerRecords).getSingle();

  /// Máy khác sửa trước, máy này sửa theo bản cũ rồi đồng bộ.
  Future<void> makeConflict() async {
    api.row = _txn(version: 8, amount: '150000');
    await edit('200000');
    await sync.run('f1');
    expect((await op()).state, 'CONFLICT');
  }

  group('đồng bộ', () {
    tearDown(() => db.close());

    test('giữ của tôi: gửi lại theo version mới và ghi đè', () async {
      await makeConflict();
      await sync.keepMine((await op()).seq);
      await sync.run('f1');
      expect((await op()).state, 'DONE');
      expect((api.row['amount_vnd'], api.row['version']), ('200000', 9));
      expect((await local()).amount, '200000');
    });

    test('lấy bản kia: dùng bản mới nhất trên máy chủ, kể cả khi nó đổi tiếp sau lúc xung đột', () async {
      await makeConflict();
      api.row = _txn(version: 11, amount: '170000');
      final seq = (await op()).seq;
      await sync.refreshConflict(seq);
      await sync.discard(seq);
      expect(((await local()).amount, (await local()).serverVersion, api.row['amount_vnd']), ('170000', 11, '170000'));
    });

    test('mất mạng khi mở so sánh: vẫn còn bản nhận lúc xung đột', () async {
      await makeConflict();
      api.offline = true;
      await sync.refreshConflict((await op()).seq);
      expect(((jsonDecode((await op()).payload) as Map)['server_row'] as Map)['version'], 8);
    });

    test('bị từ chối: thử lại dùng op_id mới; sửa lại nội dung thì gửi bản đã sửa', () async {
      await edit('0');
      await sync.run('f1');
      final first = await op();
      expect((first.state, first.lastError), ('FAILED', 'Số tiền phải lớn hơn 0'));
      await sync.retry(first.seq);
      expect((await op()).idempotencyKey, isNot(first.idempotencyKey));
      await sync.run('f1');
      expect(api.pushes, hasLength(2));

      await edit('90000');
      await sync.run('f1');
      expect(((await op()).state, api.row['amount_vnd']), ('DONE', '90000'));
    });

    test('sửa tiếp khi đang xung đột: vẫn một thao tác, vẫn chờ người dùng chọn', () async {
      await makeConflict();
      await edit('250000');
      final o = await op();
      expect((o.state, ((jsonDecode(o.payload) as Map)['body'] as Map)['amount_vnd']), ('CONFLICT', '250000'));
    });

    test('hoạt động máy khác sửa: lần mở sửa sau thấy nội dung mới', () async {
      final repo = ActivityRepository(api, db);
      final id = await repo.save('f1', const ActivityDraft(activityTypeId: 'a', activityTypeCode: 'SPRAY', activityTypeName: 'Phun thuốc',
          performedOn: '2026-12-01', orchardIds: ['o1'], orchardNames: ['Vườn A'], notes: 'cũ'), confirm: false);
      await (db.update(db.activities)).write(const ActivitiesCompanion(syncState: Value('SYNCED')));
      await repo.saveServerActivity({'id': id, 'farm_id': 'f1', 'activity_type_code': 'SPRAY', 'activity_type_name': 'Phun thuốc',
          'performed_on': '2026-12-02', 'status': 'DRAFT', 'targets': [], 'notes': 'mới', 'version': 3});
      expect((await repo.editPayload('f1', id))!['notes'], 'mới');
    });
  });

  group('so sánh', () {
    tearDown(() => db.close());

    test('phiếu bán: chỉ ra đúng ô khác, bỏ qua thứ tự dòng và cách viết số', () {
      final fields = compareVersions(
        entityType: 'sale',
        names: const {'o1': 'Vườn A', 'g1': 'Loại 1', 'g2': 'Loại 2'},
        mine: {'buyer_id': null, 'orchard_id': 'o1', 'sold_on': '2026-12-01', 'sale_type': 'BY_WEIGHT', 'total_vnd': null, 'notes': null,
          'confirm': false, 'items': [
            {'grade_id': 'g1', 'weight_kg': '100', 'unit_price_vnd': '60000'}, {'grade_id': 'g2', 'weight_kg': '10', 'unit_price_vnd': '40000'}]},
        server: {'buyer_id': 'b1', 'buyer_name': 'Cô Ba', 'orchard_id': 'o1', 'sold_on': '2026-12-01', 'sale_type': 'BY_WEIGHT', 'notes': '',
          'status': 'DRAFT', 'total_vnd': '6400000', 'items': [
            {'grade_id': 'g2', 'weight_kg': '10.000', 'unit_price_vnd': '40000.00'}, {'grade_id': 'g1', 'weight_kg': '100.000', 'unit_price_vnd': '60000'}]},
      );
      expect([for (final f in fields) if (f.differs) (f.label, f.mine, f.server)], [('Người mua', 'Để trống', 'Cô Ba')]);
    });

    test('hoạt động: khu vực, vật tư; công nhân không so tiền công', () {
      Map<String, dynamic> body(String qty, String? block, String rate) => {
        'performed_on': '2026-12-01', 'targets': [{'orchard_id': 'o1', 'block_id': block}],
        'products': [{'product_id': 'p1', 'quantity': qty, 'unit_id': 'u1'}], 'labors': [{'workdays': '2', 'rate_vnd': rate}],
      };
      final fields = compareVersions(entityType: 'activity', showMoney: false, mine: body('2', 'b1', '300000'),
          server: body('3', null, '0'), names: const {'o1': 'Vườn A', 'b1': 'Lô 1', 'p1': 'NPK', 'u1': 'bao'});
      expect([for (final f in fields) if (f.differs) (f.label, f.mine, f.server)],
          [('Nơi làm', 'Vườn A (Lô 1)', 'Vườn A'), ('Thuốc, phân', 'NPK 2 bao', 'NPK 3 bao')]);
    });
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final seq = (await op()).seq;
    final router = GoRouter(initialLocation: '/x', routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('gốc')), routes: [
        GoRoute(path: 'x', builder: (_, _) => ConflictScreen(seq: seq)),
      ]),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'F', role: 'OWNER')),
        isGuestProvider.overrideWithValue(false),
      ],
      child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
  }

  testWidgets('màn so sánh: hiện chỗ khác, bấm "Giữ của tôi" thì lưu lên máy chủ', (tester) async {
    await makeConflict();
    await pump(tester);
    expect(find.text('1 chỗ khác nhau'), findsOneWidget);
    expect(find.text('200.000đ'), findsOneWidget);
    expect(find.text('150.000đ'), findsOneWidget);
    await tester.tap(find.text('Giữ của tôi'));
    await tester.pumpAndSettle();
    expect(find.text('gốc'), findsOneWidget);
    expect(api.row['amount_vnd'], '200000');
    await close(tester);
  });

  testWidgets('bản kia đã xác nhận: chỉ còn "Lấy bản kia"', (tester) async {
    await makeConflict();
    api.row = _txn(version: 9, amount: '150000', status: 'CONFIRMED');
    await pump(tester);
    expect(find.text('Giữ của tôi'), findsNothing);
    await tester.tap(find.text('Lấy bản kia'));
    await tester.pumpAndSettle();
    expect(((await local()).status, (await local()).amount), ('CONFIRMED', '150000'));
    await close(tester);
  });

  testWidgets('trình đọc màn hình đọc được số trên biểu đồ và đồng hồ độ ẩm', (tester) async {
    final handle = tester.ensureSemantics();
    final month = MonthPoint.fromJson(const {'month': '2026-11', 'expense_vnd': '500000', 'revenue_vnd': '900000'});
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: ListView(children: [
          const Center(child: MoistureGauge(value: 54, level: SensorLevel.low, range: '60–80%')),
          MonthBars(points: [month]),
          const LineChart(labels: ['T11'], series: [LineSeries('Chi phí', [500], Colors.red)]),
        ]),
      ),
    ));
    expect(find.bySemanticsLabel(RegExp(r'^Độ ẩm đất 54%, .*, ngưỡng 60–80%$')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Tháng 11: .*500.000đ, .*900.000đ')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Biểu đồ chi phí. T11: chi phí 500')), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Tháng 11')));
    await tester.pump();
    expect(tester.getSemantics(find.bySemanticsLabel(RegExp('^Tháng 11'))).flagsCollection.isSelected.toString(), contains('rue'));
    handle.dispose();
    await db.close();
  });
}
