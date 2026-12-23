import 'dart:convert';
import 'dart:io';

import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/network/api_exception.dart';
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/features/activity/domain/activity.dart';
import 'package:agrifarm/features/auth/domain/auth_state.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/guest/data/default_catalog.dart';
import 'package:agrifarm/features/guest/data/guest_api.dart';
import 'package:agrifarm/features/guest/data/local_books.dart';
import 'package:agrifarm/features/guest/data/local_farm.dart';
import 'package:agrifarm/features/guest/presentation/account_required.dart';
import 'package:agrifarm/features/guest/presentation/guest_providers.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:agrifarm/features/inventory/data/purchase_repository.dart';
import 'package:agrifarm/features/orchard/data/orchard_repository.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:agrifarm/features/shared_providers.dart';
import 'package:agrifarm/features/task/data/task_repository.dart';
import 'package:agrifarm/features/task/domain/task.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends TokenStorage {
  StoredSession? session;
  @override
  Future<StoredSession?> read() async => session;
  @override
  Future<void> write(StoredSession s) async => session = s;
  @override
  Future<void> clear() async => session = null;
}

/// Server giả: khi chưa đăng nhập, mọi request có xác thực đều là lỗi của test.
class _FakeServer extends ApiClient {
  _FakeServer(this.storage) : super(storage: storage, onSessionExpired: () {});
  final _MemoryStorage storage;
  final calls = <String>[];
  bool offline = false;
  final farms = <Map<String, dynamic>>[];

  void _record(String call) {
    calls.add(call);
    if (offline) throw const ApiException('NETWORK', 'offline');
  }

  @override
  Future<Map<String, dynamic>> post(String path, {Object? body, bool auth = true, String? idempotencyKey}) async {
    if (path == '/auth/login' || path == '/auth/register') {
      calls.add('POST $path');
      return {
        'user': {'id': 'u1', 'full_name': 'Nguyễn Văn Tuấn', 'phone': '+84909123456'},
        'tokens': {'access_token': 'a', 'refresh_token': 'r'},
      };
    }
    expect(storage.session?.isGuest, isFalse, reason: 'không được gọi $path khi chưa đăng nhập');
    _record('POST $path');
    final farm = {...body! as Map<String, dynamic>, 'role': 'OWNER', 'version': 7};
    if (path == '/farms') farms.add(farm);
    return farm;
  }

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    expect(storage.session?.isGuest, isFalse, reason: 'không được gọi $path khi chưa đăng nhập');
    _record('GET $path');
    if (path == '/farms') return {'items': farms};
    if (path.endsWith('/catalog')) return serverCatalog;
    throw StateError(path);
  }

  static final serverCatalog = () {
    var i = 0;
    return defaultCatalogJson(() => 'server-${i++}');
  }();
}

void main() {
  late AppDatabase db;
  late _MemoryStorage storage;
  late _FakeServer server;
  late ProviderContainer c;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    storage = _MemoryStorage();
    server = _FakeServer(storage);
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      tokenStorageProvider.overrideWithValue(storage),
      apiClientProvider.overrideWithValue(server),
    ]);
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  AuthController auth() => c.read(authControllerProvider.notifier);
  AuthState? state() => c.read(authControllerProvider).value;

  Future<String> startGuestFarm() async {
    await c.read(authControllerProvider.future);
    await auth().continueAsGuest();
    final id = await c.read(localFarmStoreProvider).create('Vườn nhà');
    await c.read(farmRepositoryProvider).setPreferredFarm(id);
    c.invalidate(authControllerProvider);
    await c.read(authControllerProvider.future);
    return id;
  }

  Future<String> catalogId(String farmId, String kind, String code) async => (await (db.select(db.catalogItems)
            ..where((t) => t.farmId.equals(farmId) & t.kind.equals(kind) & (t.code.equals(code) | t.name.equals(code))))
          .getSingle())
      .id;

  Future<UnitRow> unit(String code) async {
    final u = await (db.select(db.units)..where((t) => t.code.equals(code))).getSingle();
    return (id: u.id, code: u.code);
  }

  test('danh mục mặc định trên máy giống danh mục server tạo', () {
    final go = File('../backend/internal/farm/defaults.go').readAsStringSync();
    List<(String?, String)> goList(String name) {
      final body = go.substring(go.indexOf('var $name')).split('\n}').first;
      return [
        for (final m in RegExp(r'\{"([A-Z_]+)", "([^"]+)"\}').allMatches(body)) (m.group(1), m.group(2)!),
      ];
    }

    expect(defaultCatalog['growth_stage_templates'], goList('defaultGrowthStages'));
    expect(defaultCatalog['activity_types'], goList('defaultActivityTypes'));
    expect(defaultCatalog['product_categories'], goList('defaultProductCategories'));
    final grades = go.split('defaultHarvestGrades = []string{').last.split('}').first;
    expect(defaultCatalog['harvest_grades']!.map((g) => '"${g.$2}"').join(', '), grades);

    final sql = File('../backend/migrations/00001_init.sql').readAsStringSync();
    final units = [
      for (final m in RegExp(r"\('([0-9a-f-]{36})', NULL, '(\w+)',\s*'([^']+)',\s*'(\w+)',\s*(\w+)\)").allMatches(sql))
        [m.group(1), m.group(2), m.group(3), m.group(4), m.group(5) == 'NULL' ? null : m.group(5)],
    ];
    expect(units, isNotEmpty);
    expect(
      [
        for (final u in defaultCatalogJson(() => '')['units'] as List)
          [u['id'], u['code'], u['name'], u['dimension'], u['to_canonical']],
      ],
      units,
    );
  });

  test('vào app không đăng nhập: tạo trang trại không gọi server, mở lại app vẫn còn', () async {
    final id = await startGuestFarm();
    expect(server.calls, isEmpty);
    final s = state()! as SignedIn;
    expect(s.isGuest, isTrue);
    expect(s.farm!.id, id);
    expect(s.farm!.role, 'OWNER');
    expect(await db.isLocalFarm(id), isTrue);
  });

  test('ApiClient không gửi request khi không đăng nhập', () async {
    storage.session = const StoredSession.guest();
    final api = ApiClient(storage: storage, onSessionExpired: () => fail('không được đăng xuất'));
    for (final call in [
      () => api.get('/farms/x/weather/overview'),
      () => api.post('/farms/x/members/invitations'),
      () => api.put('/farms/x/finance/allocation'),
      () => api.getBytes('/farms/x/exports/diary'),
    ]) {
      await expectLater(call(), throwsA(isA<ApiException>().having((e) => e.isGuest, 'isGuest', isTrue)));
    }
  });

  test('phiên không đăng nhập đọc lại đúng từ bộ nhớ máy', () {
    final s = StoredSession.fromJson(jsonDecode(jsonEncode(const StoredSession.guest().toJson())) as Map<String, dynamic>);
    expect(s.isGuest, isTrue);
  });

  test('tồn kho, chi phí và tổng thu chi tính trên máy', () async {
    final farm = await startGuestFarm();
    final api = GuestApi(db);
    final orchards = OrchardRepository(server, db);
    final a = await orchards.createOrchard(farm, const OrchardDraft(name: 'Vườn A', areaHa: '1'));
    final b = await orchards.createOrchard(farm, const OrchardDraft(name: 'Vườn B', areaHa: '3'));
    final g = await unit('g'), kg = await unit('kg');
    final units = await c.read(catalogRepositoryProvider).watchUnits().first;
    final npk = await c.read(catalogRepositoryProvider).createProduct(
          farmId: farm,
          name: 'NPK',
          categoryId: await catalogId(farm, 'product_category', 'FERTILIZER'),
          categoryCode: 'FERTILIZER',
          baseUnit: units.firstWhere((u) => u.id == kg.id),
        );
    final today = isoDate(DateTime.now());
    PurchaseLineDraft line(double qty, double price) => PurchaseLineDraft(
        productId: npk, productName: 'NPK', quantity: qty, unitId: kg.id, unitCode: 'kg', unitPrice: price, baseQuantity: qty);
    final purchases = PurchaseRepository(db);
    // 100 kg giá 10.000 + 100 kg giá 20.000 → bình quân 15.000.
    await purchases.save(farmId: farm, purchasedOn: today, openingBalance: true, lines: [line(100, 10000)], confirm: true);
    await purchases.save(farmId: farm, purchasedOn: today, openingBalance: false, lines: [line(100, 20000)], confirm: true);
    final draft = await purchases.save(farmId: farm, purchasedOn: today, openingBalance: false, lines: [line(50, 30000)], confirm: false);

    // Bón 40.000 g (= 40 kg) cho hai vườn 1 ha và 3 ha, công 400.000.
    final act = await c.read(activityRepositoryProvider).save(
          farm,
          ActivityDraft(
            activityTypeId: await catalogId(farm, 'activity_type', 'FERTILIZE'),
            activityTypeCode: 'FERTILIZE',
            activityTypeName: 'Bón phân',
            performedOn: today,
            orchardIds: [a, b],
            orchardNames: const ['Vườn A', 'Vườn B'],
            products: [
              ActivityProductDraft(
                productId: npk,
                productName: 'NPK',
                quantity: 40000,
                unitId: g.id,
                unitCode: 'g',
                baseQuantity: 40,
                baseUnitCode: 'kg',
                avgCost: 0,
                stockQty: 200,
              ),
            ],
            labors: const [LaborDraft(workdays: 2, rateVnd: 200000)],
          ),
          confirm: true,
        );
    final finance = FinanceRepository(server, db);
    // Tiền điện chung 100.000 → chia 25.000 / 75.000 theo diện tích.
    await finance.saveTransaction(farm, kind: 'EXPENSE', category: 'ELECTRICITY', amount: 100000, occurredOn: today, confirm: true);
    await finance.saveSale(farm, orchardId: a, orchardName: 'Vườn A', soldOn: today, lumpSum: true, lumpSumTotal: 5000000, confirm: true);
    await api.refreshStock(farm);

    final p = await (db.select(db.products)..where((t) => t.id.equals(npk))).getSingle();
    expect(double.parse(p.stockQty), 160);
    expect(double.parse(p.avgCost), 15000);
    expect((await (db.select(db.activities)..where((t) => t.id.equals(act))).getSingle()).totalCost, '1000000');

    final all = (await api.handle('GET', '/farms/$farm/finance/summary', {'period': 'month'}))!;
    expect(all['material_vnd'], 600000);
    expect(all['labor_vnd'], 400000);
    expect(all['other_expense_vnd'], 100000);
    expect(all['profit_vnd'], 5000000 - 1100000);
    expect(all['stock_purchase_vnd'], 2000000, reason: 'chỉ tiền mua, không gồm hàng có sẵn và phiếu nháp');
    expect(all['draft_count'], 1);
    final one = (await api.handle('GET', '/farms/$farm/finance/summary', {'period': 'month', 'orchard_id': a}))!;
    expect(one['expense_vnd'], 150000 + 100000 + 25000);
    expect(one['allocated_vnd'], 25000);
    final report = (await api.handle('GET', '/farms/$farm/finance/report', {'period': 'month'}))!;
    expect((report['by_category'] as List).first, containsPair('name', 'Phân bón'));
    expect((report['by_orchard'] as List).map((o) => o['name']), ['Vườn A', 'Vườn B']);

    // Hủy hoạt động ghi sai: hàng trở lại kho. Xác nhận phiếu nháp: hàng vào kho.
    await c.read(activityRepositoryProvider).cancel(farm, act, reason: 'nhầm');
    await api.handle('POST', '/farms/$farm/purchases/$draft/confirm', const {});
    await api.refreshStock(farm);
    final after = await (db.select(db.products)..where((t) => t.id.equals(npk))).getSingle();
    expect(double.parse(after.stockQty), 250);
    expect((await LocalBooks.load(db, farm)).purchases().where((p) => p['status'] == 'DRAFT'), isEmpty);
    expect(server.calls, isEmpty);
  });

  test('kiểm kê trên máy: sửa số lượng, giữ giá bình quân, không tính vào chi phí', () async {
    final farm = await startGuestFarm();
    final api = GuestApi(db);
    final kg = await unit('kg');
    final units = await c.read(catalogRepositoryProvider).watchUnits().first;
    final npk = await c.read(catalogRepositoryProvider).createProduct(
          farmId: farm,
          name: 'NPK',
          categoryId: await catalogId(farm, 'product_category', 'FERTILIZER'),
          categoryCode: 'FERTILIZER',
          baseUnit: units.firstWhere((u) => u.id == kg.id),
        );
    final today = isoDate(DateTime.now());
    await PurchaseRepository(db).save(farmId: farm, purchasedOn: today, openingBalance: false, confirm: true, lines: [
      PurchaseLineDraft(
          productId: npk, productName: 'NPK', quantity: 100, unitId: kg.id, unitCode: 'kg', unitPrice: 10000, baseQuantity: 100),
    ]);
    await api.refreshStock(farm);
    final p = (await c.read(catalogRepositoryProvider).watchProducts(farm).first).single;
    await c.read(stockCountRepositoryProvider).save(
        farmId: farm, product: p, counted: 92.5, current: p.stockQty, countedOn: today, reason: 'Hao hụt');
    // Tồn sửa ngay, tính lại theo sổ vẫn ra cùng số.
    expect((await c.read(catalogRepositoryProvider).watchProducts(farm).first).single.stockQty, 92.5);
    await api.refreshStock(farm);
    final after = (await c.read(catalogRepositoryProvider).watchProducts(farm).first).single;
    expect((after.stockQty, after.avgCost), (92.5, 10000));
    final books = await LocalBooks.load(db, farm);
    expect(books.movements(npk).map((m) => (m['type'], m['base_quantity'], m['reason'])),
        containsAll([('ADJUSTMENT', -7.5, 'Hao hụt'), ('RECEIPT', 100.0, null)]));
    expect(books.summary(books.scope('month'))['expense_vnd'], 0);
  });

  test('kỳ mùa vụ chỉ tính vụ hiện tại của vườn', () async {
    final farm = await startGuestFarm();
    final a = await OrchardRepository(server, db).createOrchard(farm, const OrchardDraft(name: 'Vườn A', areaHa: '1'));
    Future<void> cycle(String id, String start, String? end, String status) => db.into(db.cropCycles).insert(
        CropCyclesCompanion.insert(id: id, farmId: farm, orchardId: a, name: id, startDate: start, endDate: Value(end), status: Value(status)));
    await cycle('Vụ cũ', '2024-01-01', '2024-12-31', 'CLOSED');
    await cycle('Vụ mới', '2025-01-01', null, 'OPEN');
    final finance = FinanceRepository(server, db);
    for (final (d, v) in [('2024-06-01', 1.0), ('2025-06-01', 10.0)]) {
      await finance.saveTransaction(farm,
          kind: 'EXPENSE', category: 'WATER', amount: v, occurredOn: d, orchardId: a, orchardName: 'Vườn A', confirm: true);
    }
    final books = await LocalBooks.load(db, farm, now: DateTime(2025, 7, 15));
    final s = books.scope('season');
    expect((s.label, s.from, s.to), ('Vụ mới', '2025-01-01', '2025-07-15'));
    expect(books.summary(s)['expense_vnd'], 10);
    expect(books.scope('quarter').from, '2025-07-01');
    expect(books.monthly(books.scope('last6m')).map((m) => m['month']).first, '2025-02');
  });

  test('việc lặp lại tạo việc kế tiếp trên máy, hoàn tác thì bỏ', () async {
    final farm = await startGuestFarm();
    final tasks = TaskRepository(db);
    final id = await tasks.create(farm, const TaskDraft(title: 'Tưới', dueOn: '2025-01-01', repeatDays: 3));
    final t = (await tasks.watchOne(id).first)!;
    await tasks.complete(t);
    final next = (await tasks.watchOpen(farm).first).single;
    final n = DateTime.now();
    expect(next.dueOn, isoDate(DateTime(n.year, n.month, n.day + 3)));
    expect(next.id, TaskRepository.nextId(id));
    expect(await tasks.undoComplete(t), isTrue);
    expect((await tasks.watchOpen(farm).first).single.id, id);
    expect(await db.select(db.syncOutbox).get(), hasLength(1));
  });

  test('id việc kế tiếp trùng với cách server tính (uuid.NewSHA1)', () {
    expect(TaskRepository.nextId('6ba7b810-9dad-11d1-80b4-00c04fd430c8'), 'fe26847b-d0ef-52b5-bc54-58afc236d3f3');
  });

  test('đăng ký từ chế độ không đăng nhập: chuyển trang trại và đổi mã danh mục sang mã server', () async {
    final farm = await startGuestFarm();
    final grade = await catalogId(farm, 'harvest_grade', 'Loại 1');
    final a = await OrchardRepository(server, db).createOrchard(farm, const OrchardDraft(name: 'Vườn A'));
    await FinanceRepository(server, db).saveHarvest(farm,
        orchardId: a, orchardName: 'Vườn A', harvestedOn: '2025-06-01', items: {grade: 100}, confirm: true);

    await auth().register(phone: '0909123456', password: 'matkhau123', fullName: 'Nguyễn Văn Tuấn', privacyConsent: true);

    final s = state()! as SignedIn;
    expect(s.isGuest, isFalse);
    expect(s.farm!.id, farm);
    expect(await db.isLocalFarm(farm), isFalse);
    final serverGrade = ((_FakeServer.serverCatalog['harvest_grades'] as List).first as Map)['id'];
    final ops = await db.select(db.syncOutbox).get();
    expect(ops, hasLength(2), reason: 'dữ liệu đã ghi vẫn chờ đẩy lên');
    expect(ops.last.payload, contains('"grade_id":"$serverGrade"'));
    expect((await db.select(db.ledgerRecords).get()).single.data, contains('$serverGrade'));
  });

  test('mất mạng ngay sau khi đăng nhập: giữ trang trại trên máy, lần đồng bộ sau đưa lên', () async {
    final farm = await startGuestFarm();
    server
      ..farms.add({'id': 'khac', 'name': 'Trang trại khác', 'role': 'OWNER', 'version': 1})
      ..offline = true;
    await auth().login('0909123456', 'matkhau123');
    expect((state()! as SignedIn).farm!.id, farm);
    expect(await db.isLocalFarm(farm), isTrue);

    server.offline = false;
    await auth().refreshFarm();
    expect((state()! as SignedIn).farm!.id, farm, reason: 'không bị thay bằng trang trại có sẵn trong tài khoản');
    await c.read(localFarmStoreProvider).ensureUploaded(farm);
    await c.read(localFarmStoreProvider).ensureUploaded(farm);
    expect(server.calls.where((e) => e == 'POST /farms'), hasLength(2), reason: '1 lần lỗi mạng, 1 lần thành công');
    expect(await db.isLocalFarm(farm), isFalse);
  });

  test('xóa dữ liệu của tài khoản cũ còn trên máy khi chọn dùng không đăng nhập', () async {
    await c.read(authControllerProvider.future);
    await db.into(db.farms).insert(FarmsCompanion.insert(id: 'cu', name: 'Cũ', role: 'OWNER', serverVersion: const Value(3)));
    expect(await db.hasAccountData(), isTrue);
    await auth().continueAsGuest(discardAccountData: true);
    expect((state()! as SignedIn).farm, isNull);
    expect(await db.hasAccountData(), isFalse);
  });

  test('màn cần tài khoản được chuyển hướng, màn ghi chép thì không', () {
    for (final p in ['/weather', '/iot/devices', '/settings/members', '/ledgers', '/sync', '/stock/lots']) {
      expect(guestRedirect(p), startsWith('/account'), reason: p);
    }
    for (final p in ['/', '/iot', '/stock', '/stock/products/x', '/purchases/new', '/reports', '/settings', '/harvests', '/tasks']) {
      expect(guestRedirect(p), isNull, reason: p);
    }
  });
}

typedef UnitRow = ({String id, String code});
