import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart' show canConfirm, money;
import '../../shared_providers.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

final productMovementsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, productId) {
  final farm = ref.watch(currentFarmProvider);
  ref.watch(syncGenerationProvider);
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
    final category = (ref.watch(catalogKindProvider('product_category')).value ?? const [])
        .where((c) => c.id == product?.categoryId)
        .firstOrNull
        ?.name;
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    final data = ref.watch(productMovementsProvider(productId));
    return Scaffold(
      appBar: AppBar(
        title: Text(product?.name ?? 'Thẻ kho', overflow: TextOverflow.ellipsis),
        actions: [
          if (product != null && manage)
            IconButton(
              tooltip: 'Sửa sản phẩm',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/stock/products/$productId/edit'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(productMovementsProvider(productId)),
        child: ListView(
          padding: pagePadding(context, top: 8, bottom: 32),
          children: [
            if (product != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: _Figure(
                          'Đang có',
                          formatBigQty(product.stockQty, product.baseUnitCode),
                          note: formatPacks(product.stockQty, product.conversions),
                          color: product.stockQty < 0 ? AppColors.error : null,
                        ),
                      ),
                      if (product.avgCost > 0)
                        Expanded(child: _Figure('Giá bình quân', '${formatVnd(product.avgCost)}/$unit')),
                    ]),
                    if (manage) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/stock/products/$productId/count'),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('Kiểm kê'),
                      ),
                    ],
                  ]),
                ),
              ),
            if (product != null) _ProductDetails(product: product, categoryName: category, unit: unit),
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
                  : [for (final m in items) _MovementRow(m: m, product: product)],
            ),
          ],
        ),
      ),
    );
  }
}

/// Thông tin sản phẩm. Thời gian cách ly quyết định ngày được thu hoạch nên thuốc chưa ghi thì nhắc.
class _ProductDetails extends StatelessWidget {
  const _ProductDetails({required this.product, required this.categoryName, required this.unit});
  final ProductInfo product;
  final String? categoryName;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final rows = [
      if (categoryName != null) ('Nhóm', categoryName!),
      if (p.isPesticide) ...[
        if (p.activeIngredient != null) ('Hoạt chất', p.activeIngredient!),
        if (p.formulation != null) ('Dạng thuốc', p.formulation!),
        ('Cách ly', p.phiDays == null ? 'Chưa ghi' : '${p.phiDays} ngày trước thu hoạch'),
      ],
      for (final c in p.conversions) ('Đóng gói', '1 ${unitLabel(c.unitCode)} = ${formatQty(c.factorToBase)} $unit'),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 100, child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
                Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.color, this.note});
  final String label;
  final String value;
  final Color? color;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        Text(value, style: TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w800, color: color)),
        if (note != null) Text(note!, style: AppText.muted),
      ]);
}

/// Một dòng thẻ kho: loại + nơi dùng, ngày, số lượng có dấu (+ nhập, − xuất).
class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.m, required this.product});
  final Map<String, dynamic> m;
  final ProductInfo? product;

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
    final packs = formatPacks(qty.abs(), product?.conversions ?? const []);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.outline))),
      child: Row(children: [
        Icon(inflow ? Icons.south_west : Icons.north_east, color: inflow ? AppColors.secondary : AppColors.chartCost),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(details, style: AppText.muted),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(
            '${inflow ? '+' : '−'}${formatBigQty(qty.abs(), product?.baseUnitCode)}',
            style: TextStyle(fontWeight: FontWeight.w700, color: inflow ? AppColors.successText : AppColors.textPrimary),
          ),
          if (packs != null) Text(packs, style: AppText.muted),
        ]),
      ]),
    );
  }
}
