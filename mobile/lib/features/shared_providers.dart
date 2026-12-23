import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart' show LedgerRecord;
import '../core/network/api_exception.dart';
import '../core/providers.dart';
import '../core/util/formatters.dart';
import 'activity/data/activity_repository.dart';
import 'activity/domain/activity.dart';
import 'auth/presentation/auth_controller.dart';
import 'catalog/data/catalog_repository.dart';
import 'catalog/domain/catalog.dart';
import 'crop_cycle/data/crop_cycle_repository.dart';
import 'crop_cycle/domain/crop_cycle.dart';
import 'finance/data/finance_repository.dart';
import 'inventory/data/inventory_repository.dart';
import 'inventory/data/purchase_repository.dart';
import 'inventory/data/stock_count_repository.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(apiClientProvider), ref.watch(databaseProvider)),
);

final cropCycleRepositoryProvider = Provider<CropCycleRepository>(
  (ref) => CropCycleRepository(ref.watch(apiClientProvider), ref.watch(databaseProvider)),
);

final activityRepositoryProvider = Provider<ActivityRepository>(
  (ref) => ActivityRepository(ref.watch(apiClientProvider), ref.watch(databaseProvider)),
);

final purchaseRepositoryProvider = Provider<PurchaseRepository>(
  (ref) => PurchaseRepository(ref.watch(databaseProvider)),
);

final stockCountRepositoryProvider = Provider<StockCountRepository>(
  (ref) => StockCountRepository(ref.watch(databaseProvider)),
);

final catalogKindProvider = StreamProvider.family<List<CatalogEntry>, String>((ref, kind) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(catalogRepositoryProvider).watchKind(farm.id, kind);
});

/// Danh mục giai đoạn sinh trưởng, chờ đọc xong từ máy. Dùng trong hộp thoại/lúc lưu thay cho
/// `ref.read(...).value`: provider chưa ai theo dõi thì `.value` còn null và danh sách rỗng
/// (lỗi cũ: hộp "Chuyển giai đoạn" không có lựa chọn, hoạt động lưu thiếu giai đoạn).
Future<List<CatalogEntry>> growthStages(WidgetRef ref) => loadList(ref, catalogKindProvider('growth_stage'));

/// Đọc một danh sách lưu trên máy khi bấm nút, chờ tối đa 3 giây cho lần đọc đầu.
/// Phải giữ một listener trong lúc chờ: Riverpod 3 tạm dừng provider không ai nghe nên `.future` không xong.
Future<List<T>> loadList<T>(WidgetRef ref, StreamProvider<List<T>> provider) async {
  final sub = ref.listenManual(provider, (_, _) {});
  try {
    return await ref.read(provider.future).timeout(const Duration(seconds: 3));
  } catch (_) {
    return ref.read(provider).value ?? <T>[];
  } finally {
    sub.close();
  }
}

final unitsProvider = StreamProvider<List<UnitInfo>>((ref) => ref.watch(catalogRepositoryProvider).watchUnits());

/// Đơn vị tính cho hộp thoại thêm sản phẩm. Không màn nào hiện danh sách này nên không ai theo dõi
/// [unitsProvider]; đọc `.value` trực tiếp luôn được null và chọn sản phẩm xong không thêm được dòng nào.
Future<List<UnitInfo>> loadUnits(WidgetRef ref) => loadList(ref, unitsProvider);

/// Báo khi sản phẩm không có đơn vị tính nào để nhập số lượng (chưa đồng bộ lần đầu).
const unitsMissingText = 'Chưa tải được đơn vị tính. Kiểm tra mạng rồi thử lại.';

final productsProvider = StreamProvider<List<ProductInfo>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(catalogRepositoryProvider).watchProducts(farm.id);
});

/// Mã sản phẩm theo lần dùng gần nhất trong nhật ký, mới nhất trước.
final recentProductIdsProvider = StreamProvider.autoDispose<List<String>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  final products = ref.watch(productsProvider).value ?? const <ProductInfo>[];
  return ref.watch(activityRepositoryProvider).watchRecentSummaries(farm.id).map((s) => recentProductIds(s, products));
});

final cropCyclesProvider = StreamProvider.family<List<CropCycleInfo>, String>(
  (ref, orchardId) => ref.watch(cropCycleRepositoryProvider).watchForOrchard(orchardId),
);

/// Ném lỗi có câu giải thích nếu ngày [date] rơi vào mùa vụ đã chốt của một trong các vườn.
Future<void> ensureSeasonOpen(WidgetRef ref, Iterable<String> orchardIds, String date) async {
  final closed = await ref.read(cropCycleRepositoryProvider).closedCycleAt(orchardIds, date);
  if (closed == null) return;
  throw ApiException('CYCLE_CLOSED', 'Ngày ${formatDate(date)} thuộc ${closed.name} đã chốt nên không ghi hay sửa được. Hãy chọn ngày khác.');
}

final openCyclesProvider = StreamProvider<Map<String, CropCycleInfo>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(cropCycleRepositoryProvider).watchOpenByOrchard(farm.id);
});

/// Nhật ký chăm sóc; orchardId = null là cả trang trại.
/// Lọc nhật ký: theo vườn, theo loại hoạt động, và số dòng mới nhất cần đọc.
/// Lọc loại trong câu truy vấn (không lọc sau LIMIT) để lọc "Phun thuốc" vẫn thấy cả bản cũ.
typedef ActivityQuery = ({String? orchardId, String? typeCode, int limit});

/// Bộ lọc màn Nhật ký; from/to dạng yyyy-MM-dd, null = không giới hạn.
typedef DiaryQuery = ({String? orchardId, String? typeCode, String? from, String? to, int limit});

final diaryActivitiesProvider = StreamProvider.autoDispose.family<List<ActivityEntry>, DiaryQuery>((ref, q) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(activityRepositoryProvider)
      .watch(farm.id, orchardId: q.orchardId, typeCode: q.typeCode, from: q.from, to: q.to, limit: q.limit);
});

final diaryHarvestsProvider = StreamProvider.autoDispose.family<List<LedgerRecord>, DiaryQuery>((ref, q) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .watch(farm.id, LedgerKind.harvest, orchardId: q.orchardId, from: q.from, to: q.to, limit: q.limit);
});

final activitiesProvider = StreamProvider.autoDispose.family<List<ActivityEntry>, ActivityQuery>((ref, q) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(activityRepositoryProvider)
      .watch(farm.id, orchardId: q.orchardId, typeCode: q.typeCode, limit: q.limit);
});

final financeRepositoryProvider = Provider<FinanceRepository>(
  (ref) => FinanceRepository(ref.watch(apiClientProvider), ref.watch(databaseProvider)),
);

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => InventoryRepository(ref.watch(apiClientProvider), ref.watch(financeRepositoryProvider)),
);

/// Danh sách kho (bản gần nhất khi mất mạng).
final warehousesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(inventoryRepositoryProvider).warehouses(farm.id);
});
