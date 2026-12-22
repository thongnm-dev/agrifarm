import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show money;
import '../../shared_providers.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

final productMovementsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, productId) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(inventoryRepositoryProvider).movements(farm.id, productId);
});

/// Thẻ kho một vật tư: nhập khi nào, dùng cho vườn nào, còn bao nhiêu.
/// Trước đây dòng ở Kho vật tư không bấm được nên không tra được hàng đã đi đâu.
class ProductMovementsScreen extends ConsumerWidget {
  const ProductMovementsScreen({super.key, required this.productId});
  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = (ref.watch(productsProvider).value ?? const []).where((p) => p.id == productId).firstOrNull;
    final unit = unitLabel(product?.baseUnitCode);
    final data = ref.watch(productMovementsProvider(productId));
    return Scaffold(
      appBar: AppBar(title: Text(product?.name ?? 'Thẻ kho', overflow: TextOverflow.ellipsis)),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(productMovementsProvider(productId)),
        child: ListView(
          padding: pagePadding(context, top: 8, bottom: 32),
          children: [
            if (product != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Expanded(child: _Figure('Đang có', '${formatQty(product.stockQty)} $unit')),
                    if (product.avgCost > 0)
                      Expanded(child: _Figure('Giá bình quân', '${formatVnd(product.avgCost)}/$unit')),
                  ]),
                ),
              ),
            const SizedBox(height: 16),
            const Text('Nhập, xuất gần đây', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            ...data.when(
              loading: () => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
              error: (e, _) => [LoadError(what: 'lần nhập, xuất', error: e, onRetry: () => ref.refresh(productMovementsProvider(productId).future), compact: true)],
              data: (items) => items.isEmpty
                  ? [
                      const EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'Chưa có lần nhập hay xuất nào',
                        message: 'Nhập kho hoặc ghi nhật ký có dùng vật tư này thì sẽ hiện ở đây.',
                      ),
                    ]
                  : [for (final m in items) _MovementRow(m: m, unit: unit)],
            ),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ]);
}

/// Một dòng thẻ kho: loại + nơi dùng, ngày, số lượng có dấu (+ nhập, − xuất).
class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.m, required this.unit});
  final Map<String, dynamic> m;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final qty = money(m['base_quantity']);
    final type = m['type'] as String? ?? '';
    final orchard = m['orchard_name'] as String?;
    final title = switch (type) {
      'RECEIPT' => 'Nhập kho',
      'OPENING' => 'Hàng có sẵn ban đầu',
      'ISSUE' => orchard == null ? 'Xuất dùng' : 'Dùng cho $orchard',
      'COUNT' || 'ADJUSTMENT' => 'Kiểm kê điều chỉnh',
      'TRANSFER' => qty >= 0 ? 'Chuyển vào ${m['warehouse_name'] ?? ''}' : 'Chuyển khỏi ${m['warehouse_name'] ?? ''}',
      _ => type,
    };
    final details = [
      formatListDate(m['occurred_on'] as String),
      if (m['lot_code'] != null) 'lô ${m['lot_code']}',
      if (m['reason'] is String && (m['reason'] as String).isNotEmpty) m['reason'] as String,
    ].join(' · ');
    final inflow = qty >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.outline))),
      child: Row(children: [
        Icon(inflow ? Icons.south_west : Icons.north_east, color: inflow ? AppColors.secondary : AppColors.chartCost),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(details, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ]),
        ),
        Text(
          '${inflow ? '+' : '−'}${formatQty(qty.abs())} $unit',
          style: TextStyle(fontWeight: FontWeight.w700, color: inflow ? AppColors.successText : AppColors.textPrimary),
        ),
      ]),
    );
  }
}
