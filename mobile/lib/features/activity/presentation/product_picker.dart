import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../catalog/presentation/pesticide_fields.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/chip_scroll_row.dart';

/// WF-08 Chọn sản phẩm: tìm, lọc theo nhóm, hiển thị tồn và giá bình quân.
Future<ProductInfo?> pickProduct(BuildContext context, {String? preferCategory}) {
  return showModalBottomSheet<ProductInfo>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ProductPicker(preferCategory: preferCategory),
  );
}

class _ProductPicker extends ConsumerStatefulWidget {
  const _ProductPicker({this.preferCategory});
  final String? preferCategory;

  @override
  ConsumerState<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends ConsumerState<_ProductPicker> {
  String _query = '';
  String? _category;

  @override
  void initState() {
    super.initState();
    _category = widget.preferCategory;
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider).value ?? const <ProductInfo>[];
    final categories = ref.watch(catalogKindProvider('product_category')).value ?? const [];
    final shown = products.where((p) {
      if (_category != null && p.categoryCode != _category) return false;
      return matchesSearch(p.name, _query);
    }).toList();
    // Đang tìm thì danh sách đã ngắn, không cần nhóm "Gần đây".
    final recentIds = _query.trim().isEmpty ? ref.watch(recentProductIdsProvider).value ?? const <String>[] : const <String>[];
    final recent = [for (final id in recentIds) ...shown.where((p) => p.id == id)].take(5).toList();
    final others = shown.where((p) => !recent.contains(p)).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: false,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Tìm tên sản phẩm'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ChipScrollRow(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ChoiceChip(
                  label: const Text('Tất cả'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
                for (final c in categories)
                  ChoiceChip(
                    label: Text(c.name),
                    selected: _category == c.code,
                    onSelected: (_) => setState(() => _category = c.code),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                if (recent.isNotEmpty) const _GroupLabel('Dùng gần đây'),
                for (final p in [...recent, ...others]) ...[
                  if (recent.isNotEmpty && p == others.firstOrNull) const _GroupLabel('Tất cả sản phẩm'),
                  AppTile(
                    margin: AppTile.inset,
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      'Đang có ${formatQty(p.stockQty)} ${unitLabel(p.baseUnitCode)}'
                      '${p.avgCost > 0 ? ' · giá TB ${formatVnd(p.avgCost)}/${unitLabel(p.baseUnitCode)}' : ''}',
                      style: TextStyle(color: p.stockQty < 0 ? AppColors.error : AppColors.textSecondary),
                    ),
                    trailing: const Icon(Icons.add_circle_outline, color: AppColors.primary),
                    onTap: () => Navigator.pop(context, p),
                  ),
                ],
                AppTile(
                  margin: AppTile.inset,
                  leading: const Icon(Icons.add, color: AppColors.primary),
                  title: const Text('Thêm sản phẩm mới'),
                  onTap: () async {
                    final created = await showNewProductDialog(
                      context,
                      ref,
                      name: _query.trim(),
                      categoryCode: _category,
                    );
                    if (created != null && context.mounted) Navigator.pop(context, created);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
    child: Text(text, style: const TextStyle(fontSize: AppText.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
  );
}

/// Tạo nhanh sản phẩm (hoạt động cả khi offline). Đơn vị gốc gợi ý theo nhóm/dạng thuốc.
Future<ProductInfo?> showNewProductDialog(
  BuildContext context,
  WidgetRef ref, {
  String name = '',
  String? categoryCode,
}) {
  return showDialog<ProductInfo>(
    context: context,
    builder: (_) => _NewProductDialog(initialName: name, initialCategory: categoryCode),
  );
}

class _NewProductDialog extends ConsumerStatefulWidget {
  const _NewProductDialog({required this.initialName, this.initialCategory});
  final String initialName;
  final String? initialCategory;

  @override
  ConsumerState<_NewProductDialog> createState() => _NewProductDialogState();
}

class _NewProductDialogState extends ConsumerState<_NewProductDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  final _formulation = TextEditingController();
  final _ingredient = TextEditingController();
  final _phi = TextEditingController();
  CatalogEntry? _category;
  String? _unitId;
  bool _unitTouched = false;

  @override
  void dispose() {
    for (final c in [_name, _formulation, _ingredient, _phi]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(catalogKindProvider('product_category')).value ?? const <CatalogEntry>[];
    final units = (ref.watch(unitsProvider).value ?? const <UnitInfo>[])
        .where((u) => u.dimension != 'LABOR' && u.dimension != 'AREA')
        .toList();
    _category ??=
        categories.where((c) => c.code == widget.initialCategory).firstOrNull ??
        (categories.isEmpty ? null : categories.first);
    if (!_unitTouched && units.isNotEmpty) {
      final code = suggestBaseUnitCode(_category?.code, _formulation.text);
      _unitId = units.where((u) => u.code == code).firstOrNull?.id ?? units.first.id;
    }
    final isPesticide = _category?.code == 'PESTICIDE';
    return AlertDialog(
      title: const Text('Thêm sản phẩm'),
      content: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Tên sản phẩm'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
                  isExpanded: true,
              initialValue: _category?.id,
              decoration: const InputDecoration(labelText: 'Nhóm'),
              items: [for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setState(() => _category = categories.firstWhere((c) => c.id == v)),
            ),
            if (isPesticide) ...[
              const SizedBox(height: 12),
              PesticideFields(
                formulation: _formulation,
                ingredient: _ingredient,
                phi: _phi,
                onFormulationChanged: () => setState(() {}),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
                  isExpanded: true,
              initialValue: _unitId,
              decoration: const InputDecoration(
                labelText: 'Đơn vị gốc',
                helperText: 'Dùng để tính tồn kho và giá bình quân',
              ),
              items: [for (final u in units) DropdownMenuItem(value: u.id, child: Text('${unitLabel(u.code)} (${u.name})'))],
              onChanged: (v) => setState(() {
                _unitId = v;
                _unitTouched = true;
              }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: () async {
            final name = _name.text.trim();
            if (name.isEmpty || _category == null || _unitId == null) return;
            final farm = ref.read(currentFarmProvider);
            final unit = units.firstWhere((u) => u.id == _unitId);
            final id = await ref
                .read(catalogRepositoryProvider)
                .createProduct(
                  farmId: farm.id,
                  name: name,
                  categoryId: _category!.id,
                  categoryCode: _category!.code,
                  baseUnit: unit,
                  formulation: isPesticide && _formulation.text.trim().isNotEmpty
                      ? _formulation.text.trim().toUpperCase()
                      : null,
                  activeIngredient: isPesticide && _ingredient.text.trim().isNotEmpty ? _ingredient.text.trim() : null,
                  phiDays: isPesticide ? int.tryParse(_phi.text.trim()) : null,
                );
            if (!context.mounted) return;
            Navigator.pop(
              context,
              ProductInfo(
                id: id,
                name: name,
                categoryId: _category!.id,
                categoryCode: _category!.code,
                baseUnitId: unit.id,
                baseUnitCode: unit.code,
                phiDays: isPesticide ? int.tryParse(_phi.text.trim()) : null,
                pendingSync: true,
              ),
            );
          },
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

/// Đơn vị được phép nhập cho sản phẩm: đơn vị gốc, quy đổi riêng và đơn vị cùng chiều đo.
List<UnitInfo> unitsForProduct(ProductInfo p, List<UnitInfo> all) =>
    all.where((u) => p.factorFor(u.id, all) != null).toList();
