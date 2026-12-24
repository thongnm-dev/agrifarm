import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/page_width.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../shared_providers.dart';
import '../domain/catalog.dart';
import 'pesticide_fields.dart';

/// Sửa sản phẩm: tên, nhóm, thông tin thuốc (hoạt chất, dạng, thời gian cách ly), đơn vị và quy cách đóng gói.
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, required this.productId});
  final String productId;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _formulation = TextEditingController();
  final _ingredient = TextEditingController();
  final _phi = TextEditingController();
  ProductInfo? _product;
  String? _categoryId;
  String? _unitId;
  List<UnitConversion> _conversions = const [];
  bool _unitLocked = true;
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _formulation, _ingredient, _phi]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(ProductInfo p) {
    _product = p;
    _name.text = p.name;
    _formulation.text = p.formulation ?? '';
    _ingredient.text = p.activeIngredient ?? '';
    _phi.text = p.phiDays?.toString() ?? '';
    _categoryId = p.categoryId;
    _unitId = p.baseUnitId;
    _conversions = p.conversions;
    ref.read(catalogRepositoryProvider).isProductUsed(p).then((used) {
      if (mounted && !used) setState(() => _unitLocked = false);
    });
  }

  void _changed() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _save(List<CatalogEntry> categories, List<UnitInfo> units) async {
    if (!_form.currentState!.validate()) return;
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    final unit = units.where((u) => u.id == _unitId).firstOrNull;
    if (category == null || unit == null) return showSnack(context, unitsMissingText, error: true);
    setState(() => _saving = true);
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    await ref
        .read(catalogRepositoryProvider)
        .updateProduct(
          farmId: ref.read(currentFarmProvider).id,
          product: _product!,
          name: _name.text.trim(),
          category: category,
          baseUnit: unit,
          conversions: _conversions,
          formulation: text(_formulation)?.toUpperCase(),
          activeIngredient: text(_ingredient),
          phiDays: int.tryParse(_phi.text.trim()),
        );
    if (!mounted) return;
    showSnack(context, 'Đã lưu thay đổi', success: true);
    context.pop();
  }

  /// Các đơn vị cần khai quy đổi: không cùng chiều đo với đơn vị gốc (gói, chai, bao...).
  List<UnitInfo> _packUnits(List<UnitInfo> units) {
    final bare = ProductInfo(id: '', name: '', categoryId: '', baseUnitId: _unitId);
    return units
        .where((u) => u.dimension == 'COUNT' && bare.factorFor(u.id, units) == null && _conversions.every((c) => c.unitId != u.id))
        .toList();
  }

  Future<void> _addConversion(List<UnitInfo> units) async {
    final choices = _packUnits(units);
    if (choices.isEmpty) return;
    final base = unitLabel(units.where((u) => u.id == _unitId).firstOrNull?.code);
    final factor = TextEditingController();
    var unit = choices.where((u) => const {'goi', 'chai', 'bao'}.contains(u.code)).firstOrNull ?? choices.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ControllerScope(controllers: [factor], child: StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          scrollable: true,
          title: const Text('Thêm quy cách đóng gói'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: unit.id,
              decoration: const InputDecoration(labelText: 'Loại bao bì'),
              items: [for (final u in choices) DropdownMenuItem(value: u.id, child: Text(unitLabel(u.code)))],
              onChanged: (v) => setLocal(() => unit = choices.firstWhere((u) => u.id == v)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: factor,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '1 ${unitLabel(unit.code)} có bao nhiêu $base?', suffixText: base),
              onChanged: (_) => setLocal(() {}),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              style: AppButtons.filled,
              onPressed: (double.tryParse(parseDecimalInput(factor.text) ?? '') ?? 0) > 0 ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Thêm'),
            ),
          ],
        ),
      )),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _dirty = true;
      _conversions = [
        ..._conversions,
        UnitConversion(unitId: unit.id, unitCode: unit.code, factorToBase: double.parse(parseDecimalInput(factor.text)!)),
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final categories = ref.watch(catalogKindProvider('product_category')).value ?? const <CatalogEntry>[];
    final units = ref.watch(unitsProvider).value ?? const <UnitInfo>[];
    final found = products.value?.where((p) => p.id == widget.productId).firstOrNull;
    if (_product == null && found != null) _fill(found);
    if (_product == null || categories.isEmpty || units.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sửa sản phẩm')),
        body: Center(
          child: products.hasValue && found == null ? const Text('Không tìm thấy sản phẩm') : const CircularProgressIndicator(),
        ),
      );
    }
    final pesticide = categories.where((c) => c.id == _categoryId).firstOrNull?.code == 'PESTICIDE';
    final baseUnits = units.where((u) => u.dimension != 'LABOR' && u.dimension != 'AREA').toList();
    final base = unitLabel(units.where((u) => u.id == _unitId).firstOrNull?.code);
    return DiscardGuard(
      dirty: _dirty && !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Sửa sản phẩm')),
        body: Form(
          key: _form,
          onChanged: _changed,
          child: ListView(padding: pagePadding(context), children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Tên sản phẩm *'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Nhập tên sản phẩm' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: categories.any((c) => c.id == _categoryId) ? _categoryId : null,
              decoration: const InputDecoration(labelText: 'Nhóm'),
              items: [for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            if (pesticide) ...[
              const SizedBox(height: 12),
              PesticideFields(formulation: _formulation, ingredient: _ingredient, phi: _phi),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _unitId,
              decoration: InputDecoration(
                labelText: 'Đơn vị gốc',
                helperText: _unitLocked
                    ? 'Đã có lần nhập hoặc dùng nên không đổi được đơn vị'
                    : 'Dùng để tính tồn kho và giá bình quân',
                helperMaxLines: 2,
              ),
              items: [
                for (final u in baseUnits) DropdownMenuItem(value: u.id, child: Text('${unitLabel(u.code)} (${u.name})')),
              ],
              // Đổi đơn vị gốc thì các quy đổi cũ không còn đúng.
              onChanged: _unitLocked
                  ? null
                  : (v) => setState(() {
                      if (v != _unitId) _conversions = const [];
                      _unitId = v;
                    }),
            ),
            const SizedBox(height: 20),
            const Text('Quy cách đóng gói', style: TextStyle(fontWeight: FontWeight.w700)),
            const Text(
              'Để nhập kho và ghi lượng dùng theo gói, chai, bao.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            for (final c in _conversions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('1 ${unitLabel(c.unitCode)} = ${formatQty(c.factorToBase)} $base'),
                trailing: IconButton(
                  tooltip: 'Bỏ quy cách này',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() {
                    _dirty = true;
                    _conversions = _conversions.where((x) => x.unitId != c.unitId).toList();
                  }),
                ),
              ),
            const SizedBox(height: 8),
            if (_packUnits(units).isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _addConversion(units),
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm quy cách'),
                ),
              ),
          ]),
        ),
        bottomNavigationBar: FormActionBar(
          children: [FilledButton(onPressed: _saving ? null : () => _save(categories, units), child: const Text('Lưu'))],
        ),
      ),
    );
  }
}
