import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../activity/presentation/product_picker.dart';
import '../../catalog/domain/catalog.dart';
import '../../shared_providers.dart';

/// WF-12 Kho vật tư: tồn theo lần đồng bộ gần nhất, mặt hàng âm đưa lên đầu.
class StockScreen extends ConsumerWidget {
  const StockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider).value ?? const <ProductInfo>[];
    final sorted = [...products.where((p) => p.stockQty < 0), ...products.where((p) => p.stockQty >= 0)];
    final value = products.fold<double>(0, (s, p) => s + (p.stockQty > 0 ? p.stockQty * p.avgCost : 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho vật tư'),
        actions: [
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
            ),
    );
  }
}
