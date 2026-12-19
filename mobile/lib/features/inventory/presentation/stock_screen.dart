import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart';
import '../../shared_providers.dart';
import '../data/inventory_repository.dart';
import 'warehouse_screens.dart';
import '../../../core/widgets/chip_scroll_row.dart';

final warehouseStockProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, warehouseId) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(inventoryRepositoryProvider).stock(farm.id, warehouseId);
});

/// WF-12 Kho vật tư: tồn theo lần đồng bộ gần nhất, mặt hàng âm đưa lên đầu.
/// Có nhiều kho (Phase 2) thì chọn kho để xem tồn từng kho (cần mạng).
class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  String? _warehouseId;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentFarmProvider).role;
    final whs = (ref.watch(warehousesProvider).value ?? const []).where((w) => w['archived'] != true).toList();
    final products = ref.watch(productsProvider).value ?? const <ProductInfo>[];
    final sorted = [...products.where((p) => p.stockQty < 0), ...products.where((p) => p.stockQty >= 0)];
    final value = products.fold<double>(0, (s, p) => s + (p.stockQty > 0 ? p.stockQty * p.avgCost : 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho vật tư'),
        actions: [
          IconButton(
            tooltip: 'Lô và hạn dùng',
            onPressed: () => context.push('/stock/lots'),
            icon: const Icon(Icons.event_busy_outlined),
          ),
          if (canConfirm(role) && whs.length > 1)
            IconButton(
              tooltip: 'Chuyển kho',
              onPressed: () => showTransferDialog(context, ref, fromWarehouseId: _warehouseId),
              icon: const Icon(Icons.swap_horiz),
            ),
          if (canSeeMoney(role))
            IconButton(
              tooltip: 'Đơn đặt hàng',
              onPressed: () => context.push('/purchase-orders'),
              icon: const Icon(Icons.receipt_long_outlined),
            ),
          IconButton(
            tooltip: 'Thêm sản phẩm',
            onPressed: () => showNewProductDialog(context, ref),
            icon: const Icon(Icons.add_box_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/purchases/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nhập kho'),
      ),
      body: products.isEmpty
          ? const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Kho chưa có vật tư',
              message: 'Nhập vật tư đang có (tồn đầu kỳ) hoặc phiếu mua mới để theo dõi tồn kho và giá bình quân.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                if (whs.length > 1) ...[
                  ChipScrollRow(
                    children: [
                      ChoiceChip(
                        label: const Text('Tất cả kho'),
                        selected: _warehouseId == null,
                        onSelected: (_) => setState(() => _warehouseId = null),
                      ),
                      for (final w in whs)
                        ChoiceChip(
                          label: Text(w['name'] as String),
                          selected: _warehouseId == w['id'],
                          onSelected: (_) => setState(() => _warehouseId = w['id'] as String),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (_warehouseId != null)
                  _WarehouseStock(warehouseId: _warehouseId!)
                else ...[
                Card(
                  child: ListTile(
                    title: const Text('Giá trị tồn'),
                    trailing: Text(formatVnd(value), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    subtitle: const Text('Theo lần đồng bộ gần nhất'),
                  ),
                ),
                const SizedBox(height: 12),
                for (final p in sorted)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tồn: ${formatQty(p.stockQty)} ${p.baseUnitCode ?? ''}'
                            '${p.stockQty < 0 ? '  ⚠ âm: thiếu phiếu nhập' : ''}',
                            style: TextStyle(color: p.stockQty < 0 ? AppColors.error : AppColors.textPrimary),
                          ),
                          if (p.avgCost > 0) Text('Giá bình quân ${formatVnd(p.avgCost)}/${p.baseUnitCode}'),
                          if (p.pendingSync)
                            const Text('Chờ đồng bộ', style: TextStyle(color: AppColors.warning, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _WarehouseStock extends ConsumerWidget {
  const _WarehouseStock({required this.warehouseId});
  final String warehouseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(warehouseStockProvider(warehouseId)).when(
      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Padding(padding: const EdgeInsets.all(24), child: Text(apiErrorText(e))),
      data: (st) {
        final items = (st['items'] as List? ?? const []).cast<Map<String, dynamic>>();
        return Column(
          children: [
            Card(
              child: ListTile(
                title: const Text('Giá trị tồn của kho'),
                trailing: Text(
                  formatVnd(money(st['total_value'])),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
              ),
            ),
            if (items.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Text('Kho này chưa có hàng')),
            for (final p in items)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(p['name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    'Tồn: ${formatQty(qtyOf(p['stock_qty']))} ${p['base_unit_code'] ?? ''}',
                    style: TextStyle(color: qtyOf(p['stock_qty']) < 0 ? AppColors.error : AppColors.textPrimary),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
