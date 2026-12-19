import 'package:drift/drift.dart';

import 'encrypted_connection.dart';

part 'app_database.g.dart';

/// Các cột chung của bản ghi được đồng bộ (ADR-016).
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get farmId => text()();

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  IntColumn get serverVersion => integer().nullable()();
  TextColumn get syncState => text().withDefault(const Constant('PENDING'))();
  DateTimeColumn get localUpdatedAt => dateTime().withDefault(currentDateAndTime)();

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

  /// Tọa độ GPS (độ thập phân, chuỗi) dùng để lấy dự báo thời tiết theo vườn (ADR-013).
  TextColumn get latitude => text().nullable()();
  TextColumn get longitude => text().nullable()();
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

/// Danh mục cấu hình của trang trại: loại hoạt động, mẫu giai đoạn, nhóm sản phẩm, phân loại thu hoạch.
class CatalogItems extends Table {
  TextColumn get id => text()();
  TextColumn get farmId => text()();

  /// activity_type | growth_stage | product_category | harvest_grade
  TextColumn get kind => text()();
  TextColumn get code => text().nullable()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Units extends Table {
  TextColumn get id => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get dimension => text()();
  TextColumn get toCanonical => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Products extends Table with SyncColumns {
  TextColumn get categoryId => text()();
  TextColumn get categoryCode => text().nullable()();
  TextColumn get name => text()();
  TextColumn get baseUnitId => text().nullable()();
  TextColumn get baseUnitCode => text().nullable()();

  /// Tồn và giá bình quân theo lần đồng bộ gần nhất (chuỗi thập phân).
  TextColumn get stockQty => text().withDefault(const Constant('0'))();
  TextColumn get avgCost => text().withDefault(const Constant('0'))();

  /// JSON: [{"unit_id","unit_code","factor_to_base"}]
  TextColumn get conversionsJson => text().withDefault(const Constant('[]'))();
  TextColumn get formulation => text().nullable()();
  TextColumn get activeIngredient => text().nullable()();
  IntColumn get phiDays => integer().nullable()();
}

class CropCycles extends Table with SyncColumns {
  TextColumn get orchardId => text()();
  TextColumn get name => text()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('OPEN'))();
  TextColumn get currentStageCode => text().nullable()();
  TextColumn get currentStageName => text().nullable()();
  TextColumn get currentStageExpectedEnd => text().nullable()();
}

/// Hoạt động canh tác trên máy (WF-07, WF-25). `payload` là dữ liệu form đã gửi.
class Activities extends Table with SyncColumns {
  TextColumn get typeCode => text()();
  TextColumn get typeName => text()();
  TextColumn get performedOn => text()();
  TextColumn get status => text()();

  /// JSON: danh sách id vườn, để lọc theo vườn.
  TextColumn get orchardIds => text()();
  TextColumn get orchardNames => text()();
  TextColumn get summary => text().withDefault(const Constant(''))();

  /// Chi phí do server tính sau khi xác nhận; null nếu chưa có.
  TextColumn get totalCost => text().nullable()();

  /// Chi phí tạm tính trên máy theo giá bình quân đã đồng bộ.
  TextColumn get provisionalCost => text().nullable()();
  TextColumn get payload => text().withDefault(const Constant('{}'))();
}

/// Chứng từ tiền và sản lượng trên máy: thu hoạch (WF-09), phiếu bán (WF-23), khoản thu/chi ghi tay (WF-19).
/// Các cột hiển thị được tính sẵn; `data` là JSON server trả về, hoặc dữ liệu form khi chưa đồng bộ.
class LedgerRecords extends Table with SyncColumns {
  /// harvest | sale | finance_txn
  TextColumn get kind => text()();
  TextColumn get orchardId => text().nullable()();
  TextColumn get occurredOn => text()();
  TextColumn get status => text()();
  TextColumn get title => text()();
  TextColumn get subtitle => text().withDefault(const Constant(''))();

  /// IN (khoản thu) | OUT (khoản chi); null với thu hoạch.
  TextColumn get direction => text().nullable()();
  TextColumn get amount => text().nullable()();

  /// Tổng kg (thu hoạch, phiếu bán).
  TextColumn get quantity => text().nullable()();
  TextColumn get saleId => text().nullable()();
  TextColumn get data => text().withDefault(const Constant('{}'))();
}

/// Việc cần làm / nhắc việc (Phase 2). Đồng bộ như hoạt động; `data` là JSON server trả về.
@DataClassName('TaskRow')
class Tasks extends Table with SyncColumns {
  TextColumn get orchardId => text().nullable()();
  TextColumn get orchardName => text().nullable()();
  TextColumn get title => text()();
  TextColumn get activityTypeCode => text().nullable()();
  TextColumn get activityTypeName => text().nullable()();

  /// yyyy-MM-dd và HH:mm theo giờ địa phương.
  TextColumn get dueOn => text()();
  TextColumn get dueTime => text().nullable()();
  IntColumn get repeatDays => integer().nullable()();
  TextColumn get assigneeId => text().nullable()();
  TextColumn get assigneeName => text().nullable()();
  TextColumn get notes => text().nullable()();

  /// OPEN | DONE | CANCELLED
  TextColumn get status => text().withDefault(const Constant('OPEN'))();
  DateTimeColumn get doneAt => dateTime().nullable()();
  TextColumn get doneByName => text().nullable()();
  TextColumn get activityId => text().nullable()();
}

/// Bản lưu gần nhất của các số liệu tổng hợp chỉ server tính được (Tổng quan, Thu chi, báo cáo),
/// để vẫn xem được khi mất mạng, kèm thời điểm cập nhật.
class CachedResponses extends Table {
  TextColumn get key => text()();
  TextColumn get body => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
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

@DriftDatabase(
  tables: [
    Farms,
    Orchards,
    OrchardBlocks,
    CatalogItems,
    Units,
    Products,
    CropCycles,
    Activities,
    LedgerRecords,
    Tasks,
    CachedResponses,
    SyncOutbox,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? openEncryptedDatabase());

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(catalogItems);
        await m.createTable(units);
        await m.createTable(products);
        await m.createTable(cropCycles);
        await m.createTable(activities);
      }
      if (from < 3) {
        await m.createTable(ledgerRecords);
        await m.createTable(cachedResponses);
      }
      if (from < 4) {
        await m.addColumn(orchards, orchards.latitude);
        await m.addColumn(orchards, orchards.longitude);
      }
      if (from < 5) {
        await m.createTable(tasks);
      }
      if (from < 6) {
        await _createIndexes();
      }
    },
  );

  /// Chỉ mục cho các danh sách đọc theo trang trại và ngày (nhật ký, thu chi, việc) và hàng đợi đồng bộ.
  /// Thiếu chỉ mục, mỗi lần ghi (kể cả khi kéo đồng bộ) làm các màn hình đang mở quét lại toàn bảng.
  Future<void> _createIndexes() async {
    for (final sql in const [
      'CREATE INDEX IF NOT EXISTS activities_farm_date_idx ON activities (farm_id, performed_on DESC)',
      'CREATE INDEX IF NOT EXISTS ledger_records_farm_kind_date_idx ON ledger_records (farm_id, kind, occurred_on DESC)',
      'CREATE INDEX IF NOT EXISTS tasks_farm_status_due_idx ON tasks (farm_id, status, due_on)',
      'CREATE INDEX IF NOT EXISTS sync_outbox_state_idx ON sync_outbox (state, seq)',
    ]) {
      await customStatement(sql);
    }
  }

  /// Xóa toàn bộ dữ liệu trên máy khi đăng xuất, trừ tùy chọn hiển thị của máy
  /// (chế độ đơn giản): người dùng đăng nhập lại không phải bật lại.
  Future<void> clearAll() => transaction(() async {
    for (final table in allTables) {
      if (table == cachedResponses) {
        await (delete(cachedResponses)..where((t) => t.key.like('ui:%').not())).go();
      } else {
        await delete(table).go();
      }
    }
  });
}
