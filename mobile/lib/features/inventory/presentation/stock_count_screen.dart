import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../shared_providers.dart';
import '../data/inventory_repository.dart';
import 'stock_screen.dart';

const _reasons = ['Ghi sai trước đó', 'Hao hụt', 'Hư hỏng, hết hạn', 'Khác'];

/// Chọn vật tư rồi mở màn kiểm kê (menu của Kho vật tư).
Future<void> startStockCount(BuildContext context) async {
  final p = await pickProduct(context);
  if (p != null && context.mounted) await context.push('/stock/products/${p.id}/count');
}

/// Kiểm kê một vật tư: nhập số đếm được trong kho, app sửa tồn trên sổ theo số đó.
class StockCountScreen extends ConsumerStatefulWidget {
  const StockCountScreen({super.key, required this.productId});
  final String productId;

  @override
  ConsumerState<StockCountScreen> createState() => _StockCountScreenState();
}

class _StockCountScreenState extends ConsumerState<StockCountScreen> {
  final _qty = TextEditingController();
  final _note = TextEditingController();
  String? _unitId;
  String? _reason;
  String? _warehouseId;
  String? _qtyError;
  bool _reasonMissing = false;
  bool _saving = false;

  @override
  void dispose() {
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Số đếm theo đơn vị gốc; null khi chưa nhập hoặc nhập sai.
  double? _counted(ProductInfo p, List<UnitInfo> units) {
    final v = double.tryParse(parseDecimalInput(_qty.text) ?? '');
    final f = _unitId == null ? 1.0 : p.factorFor(_unitId!, units);
    return v == null || v < 0 || f == null ? null : double.parse((v * f).toStringAsFixed(3));
  }

  Future<void> _save(ProductInfo p, double current, double? counted) async {
    setState(() {
      _qtyError = counted == null
          ? 'Nhập số đếm được trong kho'
          : (counted - current).abs() < 0.0005
          ? 'Số đếm khớp với sổ, không cần sửa'
          : null;
      _reasonMissing = _reason == null;
    });
    if (_qtyError != null || _reasonMissing) return;
    setState(() => _saving = true);
    final note = _note.text.trim();
    await ref
        .read(stockCountRepositoryProvider)
        .save(
          farmId: ref.read(currentFarmProvider).id,
          product: p,
          counted: counted!,
          current: current,
          countedOn: isoDate(DateTime.now()),
          reason: note.isEmpty ? _reason! : '$_reason: $note',
          warehouseId: _warehouseId,
        );
    if (!mounted) return;
    showSnack(context, 'Đã sửa tồn kho ${p.name}', success: true);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final p = products.value?.where((p) => p.id == widget.productId).firstOrNull;
    final all = ref.watch(unitsProvider).value ?? const <UnitInfo>[];
    final whs = (ref.watch(warehousesProvider).value ?? const []).where((w) => w['archived'] != true).toList();
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kiểm kê')),
        body: Center(child: products.isLoading ? const CircularProgressIndicator() : const Text('Không tìm thấy vật tư')),
      );
    }
    final units = unitsForProduct(p, all);
    _unitId ??= p.baseUnitId;
    // Nhiều kho: đếm từng kho, so với tồn của kho đó (server tính, cần mạng).
    final many = whs.length > 1;
    if (many) _warehouseId ??= (whs.where((w) => w['is_default'] == true).firstOrNull ?? whs.first)['id'] as String;
    final whStock = many ? ref.watch(warehouseStockProvider(_warehouseId!)) : null;
    final double? current = whStock == null
        ? p.stockQty
        : whStock.value == null
        ? null
        : qtyOf(
            (whStock.value!['items'] as List? ?? const [])
                .cast<Map<String, dynamic>>()
                .where((i) => i['id'] == p.id)
                .firstOrNull?['stock_qty'],
          );
    final unit = unitLabel(p.baseUnitCode);
    final counted = _counted(p, all);
    final diff = counted == null || current == null ? null : counted - current;
    return Scaffold(
      appBar: AppBar(title: const Text('Kiểm kê')),
      body: ListView(
        padding: pagePadding(context, top: 8),
        children: [
          Text(p.name, style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          if (many) ...[
            const _Label('Kho đang đếm'),
            Wrap(spacing: 8, children: [
              for (final w in whs)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(w['name'] as String),
                  selected: _warehouseId == w['id'],
                  onSelected: (_) => setState(() => _warehouseId = w['id'] as String),
                ),
            ]),
            const SizedBox(height: 12),
          ],
          if (whStock != null && whStock.hasError && !whStock.hasValue)
            LoadError(
              what: 'tồn của kho',
              error: whStock.error,
              onRetry: () => ref.refresh(warehouseStockProvider(_warehouseId!).future),
              compact: true,
            )
          else
            SoftCard(
              color: AppColors.surfaceMuted,
              child: Row(children: [
                const Expanded(child: Text('Trên sổ đang có')),
                Text(
                  current == null ? '…' : '${formatQty(current)} $unit',
                  style: TextStyle(
                    fontSize: AppText.title,
                    fontWeight: FontWeight.w800,
                    color: (current ?? 0) < 0 ? AppColors.error : AppColors.textPrimary,
                  ),
                ),
              ]),
            ),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Đếm được *',
                  errorText: _qtyError,
                  errorMaxLines: 3,
                  suffixText: units.length > 1 ? null : unit,
                ),
                onChanged: (_) => setState(() => _qtyError = null),
              ),
            ),
            if (units.length > 1) ...[
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _unitId,
                  decoration: const InputDecoration(labelText: 'Đơn vị'),
                  items: [for (final u in units) DropdownMenuItem(value: u.id, child: Text(unitLabel(u.code)))],
                  onChanged: (v) => setState(() => _unitId = v),
                ),
              ),
            ],
          ]),
          if (diff != null && diff.abs() >= 0.0005)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${diff > 0 ? 'Thừa' : 'Thiếu'} ${formatQty(diff.abs())} $unit so với sổ',
                style: TextStyle(fontWeight: FontWeight.w700, color: diff > 0 ? AppColors.info : AppColors.warningText),
              ),
            ),
          const SizedBox(height: 4),
          // Thừa hàng thường do quên ghi phiếu nhập: nhập kho mới có giá, kiểm kê thì không.
          if (current != null && (current < 0 || (diff ?? 0) > 0))
            SoftCard(
              color: AppColors.warningSoft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  current < 0
                      ? 'Sổ đang âm, thường là do mua hàng về mà quên ghi phiếu nhập.'
                      : 'Hàng thừa thường là do mua về mà quên ghi phiếu nhập.',
                  style: const TextStyle(color: AppColors.warningText),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Nếu đúng vậy, hãy ghi phiếu nhập để có giá tiền và tính đúng chi phí.',
                  style: TextStyle(color: AppColors.warningText),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/purchases/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('Nhập kho bù'),
                ),
              ]),
            ),
          const SizedBox(height: 16),
          const _Label('Vì sao lệch? *'),
          Wrap(spacing: 8, children: [
            for (final r in _reasons)
              ChoiceChip(
                showCheckmark: false,
                label: Text(r),
                selected: _reason == r,
                onSelected: (_) => setState(() {
                  _reason = r;
                  _reasonMissing = false;
                }),
              ),
          ]),
          if (_reasonMissing) const Text('Chọn một lý do', style: TextStyle(color: AppColors.error)),
          const SizedBox(height: 12),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'Ghi chú')),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        children: [
          FilledButton(
            onPressed: _saving || current == null ? null : () => _save(p, current, counted),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
  );
}
