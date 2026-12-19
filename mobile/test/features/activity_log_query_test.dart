import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> add(int i, String type) => db.into(db.activities).insert(ActivitiesCompanion.insert(
    id: 'a$i',
    farmId: 'f1',
    typeCode: type,
    typeName: type,
    performedOn: '2026-01-${(i % 28 + 1).toString().padLeft(2, '0')}',
    status: 'CONFIRMED',
    orchardIds: '["o1"]',
    orchardNames: 'Vườn A',
    syncState: const Value('SYNCED'),
  ));

  test('lọc loại trong truy vấn: bản cũ ngoài trang mới nhất vẫn thấy khi lọc', () async {
    // 150 lần bón phân mới hơn, 5 lần phun thuốc cũ nhất: trước đây lọc sau LIMIT 100 nên không thấy phun thuốc.
    for (var i = 0; i < 5; i++) {
      await add(i, 'SPRAY');
    }
    for (var i = 5; i < 155; i++) {
      await add(i + 1000, 'FERTILIZE');
    }
    final repo = ActivityRepository(ApiClient(storage: TokenStorage(), onSessionExpired: () {}), db);
    final spray = await repo.watch('f1', typeCode: 'SPRAY', limit: 100).first;
    expect(spray, hasLength(5));
    final all = await repo.watch('f1', limit: 100).first;
    expect(all, hasLength(100));
  });

  test('CSDL mới có chỉ mục cho danh sách theo ngày', () async {
    final rows = await db.customSelect("SELECT name FROM sqlite_master WHERE type='index'").get();
    final names = rows.map((r) => r.read<String>('name')).toSet();
    expect(names, containsAll(['activities_farm_date_idx', 'ledger_records_farm_kind_date_idx']));
  });
}
