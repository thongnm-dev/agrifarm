import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Các cột chung của bản ghi được đồng bộ (ADR-016).
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get farmId => text()();
  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  IntColumn get serverVersion => integer().nullable()();
  TextColumn get syncState => text().withDefault(const Constant('PENDING'))();
  DateTimeColumn get localUpdatedAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class Farms extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get role => text()();
  IntColumn get serverVersion => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Orchards extends Table with SyncColumns {
  TextColumn get code => text().nullable()();
  TextColumn get name => text()();
  TextColumn get plantingAreaCode => text().nullable()();
  /// Số thập phân lưu dạng chuỗi để không mất độ chính xác.
  TextColumn get areaHa => text().nullable()();
  TextColumn get plantedOn => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('ACTIVE'))();
  /// Trạng thái hiển thị do server tính; null khi chưa đồng bộ.
  TextColumn get displayStatus => text().nullable()();
  IntColumn get blockCount => integer().withDefault(const Constant(0))();
  IntColumn get treeCount => integer().withDefault(const Constant(0))();
  IntColumn get bearingCount => integer().withDefault(const Constant(0))();
}

class OrchardBlocks extends Table with SyncColumns {
  TextColumn get orchardId => text()();
  TextColumn get name => text()();
  TextColumn get varietyName => text().nullable()();
  TextColumn get areaHa => text().nullable()();
  IntColumn get plantedYear => integer().nullable()();
  IntColumn get treeCount => integer().withDefault(const Constant(0))();
  IntColumn get bearingCount => integer().withDefault(const Constant(0))();
}

/// Hàng đợi thao tác chờ đẩy lên server (ADR-016: push bằng hàng đợi thao tác).
class SyncOutbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get farmId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get state => text().withDefault(const Constant('PENDING'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(tables: [Farms, Orchards, OrchardBlocks, SyncOutbox])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'agrifarm'));

  @override
  int get schemaVersion => 1;

  /// Xóa toàn bộ dữ liệu trên máy khi đăng xuất.
  Future<void> clearAll() => transaction(() async {
        for (final table in allTables) {
          await delete(table).go();
        }
      });
}
