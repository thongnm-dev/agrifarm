import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/empty_state.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../shared_providers.dart';
import '../data/inventory_repository.dart';
import 'stock_count_screen.dart';
import 'warehouse_screens.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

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
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentFarmProvider).role;
    final guest = ref.watch(isGuestProvider);
    final whs = (ref.watch(warehousesProvider).value ?? const []).where((w) => w['archived'] != true).toList();
    final products = ref.watch(productsProvider).value ?? const <ProductInfo>[];
    final found = products.where((p) => matchesSearch(p.name, _query)).toList();
    final sorted = [...found.where((p) => p.stockQty < 0), ...found.where((p) => p.stockQty >= 0)];
    final value = products.fold<double>(0, (s, p) => s + (p.stockQty > 0 ? p.stockQty * p.avgCost : 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho vật tư'),
        // Các việc ít dùng gom vào menu có chữ thay vì 4 biểu tượng trơn: người ít dùng điện thoại
        // không đoán được biểu tượng, và tiêu đề không bị cắt.
        actions: [
          PopupMenuButton<VoidCallback>(
            tooltip: 'Thêm lựa chọn',
            onSelected: (f) => f(),
            itemBuilder: (_) => [
              if (canWrite(role))
              PopupMenuItem(
                value: () => showNewProductDialog(context, ref),
                child: const ListTile(leading: Icon(Icons.add_box_outlined), title: Text('Thêm sản phẩm')),
              ),
              if (canConfirm(role) && products.isNotEmpty)
                PopupMenuItem(
                  value: () => startStockCount(context),
                  child: const ListTile(leading: Icon(Icons.fact_check_outlined), title: Text('Kiểm kê')),
                ),
              if (!guest)
              PopupMenuItem(
                value: () => context.push('/stock/lots'),
                child: const ListTile(leading: Icon(Icons.event_busy_outlined), title: Text('Lô và hạn dùng')),
              ),
              if (canConfirm(role) && whs.length > 1)
                PopupMenuItem(
                  value: () => showTransferDialog(context, ref, fromWarehouseId: _warehouseId),
                  child: const ListTile(leading: Icon(Icons.swap_horiz), title: Text('Chuyển kho')),
                ),
              if (canSeeMoney(role))
                PopupMenuItem(
                  value: () => context.push('/purchases'),
                  child: const ListTile(leading: Icon(Icons.inventory_outlined), title: Text('Phiếu nhập kho')),
                ),
              if (canSeeMoney(role) && !guest)
                PopupMenuItem(
                  value: () => context.push('/purchase-orders'),
                  child: const ListTile(leading: Icon(Icons.receipt_long_outlined), title: Text('Đơn đặt hàng')),
                ),
            ],
          ),
        ],
      ),
      // Máy chủ chỉ cho chủ và quản lý nhập kho: công nhân, người xem không thấy nút.
      floatingActionButton: canConfirm(role)
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/purchases/new'),
              icon: const Icon(Icons.add),
              label: const Text('Nhập kho'),
            )
          : null,
      body: products.isEmpty
          ? EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Kho chưa có vật tư',
              message: canConfirm(role)
                  ? 'Bấm "Nhập kho" để ghi thuốc, phân đang có sẵn hoặc vừa mua. App sẽ tự trừ kho mỗi lần phun, bón.'
                  : 'Chủ vườn hoặc quản lý nhập kho xong thì thuốc, phân hiện ở đây.',
            )
          : ListView(
              padding: pagePadding(context, top: 8, bottom: 96),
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
                // Công nhân không được máy chủ gửi giá: không hiện "0đ" sai sự thật.
                if (canSeeMoney(role)) ...[
                // Số tiền đặt dưới nhãn (không ở cuối dòng) để chữ lớn không ép nhãn thành cột chữ dọc.
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Tiền hàng đang có trong kho', style: TextStyle(color: AppColors.textSecondary)),
                      Text(formatVnd(value), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.headline)),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                ],
                // Ít mặt hàng thì nhìn là thấy, không cần ô tìm.
                if (products.length > 5 || _query.isNotEmpty) ...[
                  TextField(
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Tìm thuốc, phân'),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 12),
                ],
                if (sorted.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Không có mặt hàng nào tên "${_query.trim()}"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                // Chạm để xem thẻ kho (nhập, dùng cho vườn nào). Cần mạng.
                for (final p in sorted)
                  AppTile(
                    margin: const EdgeInsets.only(bottom: 8),
                    onTap: () => context.push('/stock/products/${p.id}'),
                    trailing: const Icon(Icons.chevron_right),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Đang có: ${formatQty(p.stockQty)} ${unitLabel(p.baseUnitCode)}'
                            '${p.stockQty < 0 ? '  ⚠ âm: thiếu phiếu nhập' : ''}',
                            style: TextStyle(color: p.stockQty < 0 ? AppColors.error : AppColors.textPrimary),
                          ),
                          if (p.avgCost > 0) Text('Giá bình quân ${formatVnd(p.avgCost)}/${unitLabel(p.baseUnitCode)}'),
                          if (p.stockQty < 0 && canConfirm(role))
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                                onPressed: () => context.push('/stock/products/${p.id}/count'),
                                icon: const Icon(Icons.fact_check_outlined, size: 20),
                                label: const Text('Kiểm kê lại'),
                              ),
                            ),
                          if (p.pendingSync && !guest)
                            const Text('Chờ đồng bộ', style: TextStyle(color: AppColors.warningText, fontSize: AppText.caption)),
                        ],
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
      error: (e, _) => LoadError(what: 'hàng trong kho', error: e, onRetry: () => ref.refresh(warehouseStockProvider(warehouseId).future), compact: true),
      data: (st) {
        final items = (st['items'] as List? ?? const []).cast<Map<String, dynamic>>();
        return Column(
          children: [
            Card(
              child: ListTile(
                title: const Text('Giá trị tồn của kho'),
                trailing: Text(
                  formatVnd(money(st['total_value'])),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.title),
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
                    'Đang có: ${formatQty(qtyOf(p['stock_qty']))} ${unitLabel(p['base_unit_code'] as String?)}',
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
