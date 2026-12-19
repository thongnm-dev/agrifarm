import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/form_widgets.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';

/// Một sản phẩm trong nhóm trùng tên, theo dữ liệu server.
class DuplicateProduct {
  const DuplicateProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.stockQty,
    required this.baseUnitId,
  });

  final String id;
  final String name;
  final String category;
  final String unit;
  final String stockQty;
  final String baseUnitId;

  factory DuplicateProduct.fromJson(Map<String, dynamic> j) => DuplicateProduct(
    id: j['id'] as String,
    name: j['name'] as String,
    category: j['category_name'] as String? ?? '',
    unit: j['base_unit_code'] as String? ?? '',
    stockQty: '${j['stock_qty'] ?? '0'}',
    baseUnitId: j['base_unit_id'] as String? ?? '',
  );
}

final duplicateGroupsProvider = FutureProvider.autoDispose<List<List<DuplicateProduct>>>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  final res = await ref.watch(apiClientProvider).get('/farms/${farm.id}/products/duplicates');
  return [
    for (final g in (res['items'] as List? ?? const []).cast<Map<String, dynamic>>())
      (g['products'] as List).cast<Map<String, dynamic>>().map(DuplicateProduct.fromJson).toList(),
  ];
});

/// Gộp sản phẩm trùng (Cài đặt, chỉ chủ trang trại). Lịch sử nhập, dùng và tồn kho
/// của bản bị gộp chuyển sang bản giữ lại; giá bình quân được tính lại.
class DuplicateProductsScreen extends ConsumerWidget {
  const DuplicateProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(duplicateGroupsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Gộp sản phẩm trùng')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(duplicateGroupsProvider.future),
        child: groups.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              const SizedBox(height: 80),
              EmptyState(
                icon: Icons.cloud_off,
                title: 'Chưa tải được',
                message: '${e is ApiException ? e.message : e}\nKéo xuống để thử lại.',
              ),
            ],
          ),
          data: (items) => items.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 80),
                    EmptyState(
                      icon: Icons.check_circle_outline,
                      title: 'Không có sản phẩm trùng',
                      message: 'Sản phẩm trùng là các sản phẩm cùng tên sau khi bỏ dấu và khoảng trắng.',
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'Chọn sản phẩm giữ lại. Phiếu nhập, hoạt động và tồn kho của các sản phẩm còn lại '
                      'sẽ chuyển sang sản phẩm đó. Chỉ gộp được khi cùng đơn vị gốc.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    for (final g in items) _GroupCard(products: g),
                  ],
                ),
        ),
      ),
    );
  }
}

class _GroupCard extends ConsumerStatefulWidget {
  const _GroupCard({required this.products});
  final List<DuplicateProduct> products;

  @override
  ConsumerState<_GroupCard> createState() => _GroupCardState();
}

class _GroupCardState extends ConsumerState<_GroupCard> {
  late String _keep = widget.products.first.id;
  bool _busy = false;

  Future<void> _merge() async {
    final keep = widget.products.firstWhere((p) => p.id == _keep);
    final others = widget.products.where((p) => p.id != _keep).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Gộp vào "${keep.name}"?'),
        content: Text(
          '${others.map((p) => '"${p.name}"').join(', ')} sẽ bị ẩn và toàn bộ lịch sử chuyển sang "${keep.name}". '
          'Không hoàn tác được.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(style: dialogButtonStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('Gộp')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final farm = ref.read(currentFarmProvider);
    final api = ref.read(apiClientProvider);
    final failed = <String>[];
    for (final p in others) {
      try {
        await api.post('/farms/${farm.id}/products/${p.id}/merge', body: {'into_id': keep.id});
      } on ApiException catch (e) {
        failed.add('${p.name}: ${e.message}');
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failed.isEmpty ? 'Đã gộp vào "${keep.name}"' : 'Chưa gộp được ${failed.join('; ')}')),
    );
    // Kéo thay đổi về máy: sản phẩm bị gộp biến mất, tồn kho bản giữ lại cập nhật.
    await syncNow(ref, context);
    ref.invalidate(duplicateGroupsProvider);
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RadioGroup<String>(
            groupValue: _keep,
            onChanged: (v) {
              if (!_busy && v != null) setState(() => _keep = v);
            },
            child: Column(
              children: [
                for (final p in widget.products)
                  RadioListTile<String>(
                    value: p.id,
                    title: Text(p.name),
                    subtitle: Text('${p.category} · tồn ${p.stockQty} ${p.unit}'),
                    secondary: p.id == _keep ? const Chip(label: Text('Giữ lại')) : null,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: FilledButton.icon(
              onPressed: _busy ? null : _merge,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.merge_type),
              label: Text('Gộp ${widget.products.length - 1} sản phẩm'),
            ),
          ),
        ],
      ),
    ),
  );
}
