import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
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

final catalogKindProvider = StreamProvider.family<List<CatalogEntry>, String>((ref, kind) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(catalogRepositoryProvider).watchKind(farm.id, kind);
});

/// Danh mục giai đoạn sinh trưởng, chờ đọc xong từ máy. Dùng trong hộp thoại/lúc lưu thay cho
/// `ref.read(...).value`: provider chưa ai theo dõi thì `.value` còn null và danh sách rỗng
/// (lỗi cũ: hộp "Chuyển giai đoạn" không có lựa chọn, hoạt động lưu thiếu giai đoạn).
/// Phải giữ một listener trong lúc chờ: Riverpod 3 tạm dừng provider không ai nghe nên `.future` không xong.
Future<List<CatalogEntry>> growthStages(WidgetRef ref) async {
  final provider = catalogKindProvider('growth_stage');
  final sub = ref.listenManual(provider, (_, _) {});
  try {
    return await ref.read(provider.future).timeout(const Duration(seconds: 3));
  } catch (_) {
    return ref.read(provider).value ?? const <CatalogEntry>[];
  } finally {
    sub.close();
  }
}

final unitsProvider = StreamProvider<List<UnitInfo>>((ref) => ref.watch(catalogRepositoryProvider).watchUnits());

final productsProvider = StreamProvider<List<ProductInfo>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(catalogRepositoryProvider).watchProducts(farm.id);
});

final cropCyclesProvider = StreamProvider.family<List<CropCycleInfo>, String>(
  (ref, orchardId) => ref.watch(cropCycleRepositoryProvider).watchForOrchard(orchardId),
);

final openCyclesProvider = StreamProvider<Map<String, CropCycleInfo>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(cropCycleRepositoryProvider).watchOpenByOrchard(farm.id);
});

/// Nhật ký chăm sóc; orchardId = null là cả trang trại.
/// Lọc nhật ký: theo vườn, theo loại hoạt động, và số dòng mới nhất cần đọc.
/// Lọc loại trong câu truy vấn (không lọc sau LIMIT) để lọc "Phun thuốc" vẫn thấy cả bản cũ.
typedef ActivityQuery = ({String? orchardId, String? typeCode, int limit});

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
