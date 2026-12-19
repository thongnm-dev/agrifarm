import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../ledger/presentation/supplier_picker.dart';
import '../../shared_providers.dart';
import '../data/purchase_repository.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';

/// WF-24 Nhập kho: mua mới hoặc tồn đầu kỳ. Tiền mua không tính vào Tổng chi (ADR-017).
class PurchaseFormScreen extends ConsumerStatefulWidget {
  const PurchaseFormScreen({super.key, this.openingBalance = false});
  final bool openingBalance;

  @override
  ConsumerState<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends ConsumerState<PurchaseFormScreen> {
  late bool _opening = widget.openingBalance;
  DateTime _date = DateTime.now();
  final List<PurchaseLineDraft> _lines = [];
  Map<String, dynamic>? _supplier;
  String? _warehouseId; // null = kho chung
  bool _credit = false;
  DateTime? _due;
  bool _saving = false;

  Future<void> _addLine() async {
    final p = await pickProduct(context);
    if (p == null || !mounted) return;
    final allUnits = ref.read(unitsProvider).value ?? const [];
    final units = unitsForProduct(p, allUnits);
    if (units.isEmpty) return;
    var unit = units.firstWhere((u) => u.id == p.baseUnitId, orElse: () => units.first);
    final qty = TextEditingController();
    final price = TextEditingController();
    final lot = TextEditingController();
    DateTime? expires;
    String? qtyError;
    String? priceError;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(p.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qty,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: 'Số lượng', errorText: qtyError),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 110,
                    child: DropdownButtonFormField<String>(
                  isExpanded: true,
                      initialValue: unit.id,
                      items: [for (final u in units) DropdownMenuItem(value: u.id, child: Text(unitLabel(u.code)))],
                      onChanged: (v) => setLocal(() => unit = units.firstWhere((u) => u.id == v)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: price,
                keyboardType: TextInputType.number,
                inputFormatters: const [VndInputFormatter()],
                decoration: InputDecoration(labelText: 'Đơn giá (đ/${unitLabel(unit.code)})', errorText: priceError),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: lot,
                decoration: const InputDecoration(labelText: 'Mã lô (không bắt buộc)'),
              ),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: expires ?? DateTime.now().add(const Duration(days: 365)),
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2050),
                    locale: const Locale('vi'),
                  );
                  if (d != null) setLocal(() => expires = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Hạn dùng (không bắt buộc)', suffixIcon: Icon(Icons.event)),
                  child: Text(expires == null ? 'Không ghi' : DateFormat('dd/MM/yyyy').format(expires!)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () {
                // Không đóng hộp thoại khi nhập sai, tránh mất dòng mà không biết.
                final q = parseDecimalInput(qty.text);
                final pr = double.tryParse(price.text.replaceAll('.', '').replaceAll(',', '').trim());
                setLocal(() {
                  qtyError = q == null || double.parse(q) <= 0 ? 'Nhập số lượng lớn hơn 0' : null;
                  priceError = pr == null ? 'Nhập đơn giá (nhập 0 nếu được tặng)' : null;
                });
                if (qtyError == null && priceError == null) Navigator.pop(ctx, true);
              },
              child: const Text('Thêm'),
            ),
          ],
        ),
      ),
    );
    final q = parseDecimalInput(qty.text);
    final pr = double.tryParse(price.text.replaceAll('.', '').replaceAll(',', '').trim());
    if (ok != true || q == null || pr == null || double.parse(q) <= 0) return;
    final quantity = double.parse(q);
    setState(
      () => _lines.add(
        PurchaseLineDraft(
          productId: p.id,
          productName: p.name,
          quantity: quantity,
          unitId: unit.id,
          unitCode: unit.code,
          unitPrice: pr,
          baseQuantity: quantity * (p.factorFor(unit.id, allUnits) ?? 1),
          lotCode: lot.text.trim().isEmpty ? null : lot.text.trim(),
          expiresOn: expires == null ? null : isoDate(expires!),
        ),
      ),
    );
  }

  Future<void> _save(bool confirm) async {
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng thêm ít nhất một sản phẩm')));
      return;
    }
    final credit = _credit && !_opening;
    if (credit && _supplier == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Mua chịu cần chọn nhà cung cấp để theo dõi công nợ')));
      return;
    }
    setState(() => _saving = true);
    await ref
        .read(purchaseRepositoryProvider)
        .save(
          farmId: ref.read(currentFarmProvider).id,
          purchasedOn: isoDate(_date),
          openingBalance: _opening,
          lines: List.of(_lines),
          supplierId: _opening ? null : _supplier?['id'] as String?,
          warehouseId: _warehouseId,
          supplierName: _opening ? null : _supplier?['name'] as String?,
          onCredit: credit,
          dueOn: credit && _due != null ? isoDate(_due!) : null,
          confirm: confirm,
        );
    if (!mounted) return;
    showSnack(context, confirm ? 'Đã nhập kho' : 'Đã lưu nháp phiếu nhập', success: true);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final total = _lines.fold<double>(0, (s, l) => s + l.amount);
    final whs = (ref.watch(warehousesProvider).value ?? const []).where((w) => w['archived'] != true).toList();
    return DiscardGuard(
      dirty: _lines.isNotEmpty && !_saving,
      child: Scaffold(
      appBar: AppBar(title: const Text('Nhập kho vật tư')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: OneLineLabel('Mua mới')),
              ButtonSegment(value: true, label: OneLineLabel('Đang có sẵn')),
            ],
            selected: {_opening},
            onSelectionChanged: (s) => setState(() => _opening = s.first),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2015),
                lastDate: DateTime.now(),
                locale: const Locale('vi'),
              );
              if (d != null) setState(() => _date = d);
            },
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Ngày nhập', suffixIcon: Icon(Icons.calendar_today)),
              child: Text(DateFormat('dd/MM/yyyy').format(_date)),
            ),
          ),
          if (whs.length > 1) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
                  isExpanded: true,
              initialValue: _warehouseId,
              decoration: const InputDecoration(labelText: 'Nhập vào kho'),
              items: [
                for (final w in whs)
                  DropdownMenuItem(value: w['is_default'] == true ? null : w['id'] as String, child: Text(w['name'] as String)),
              ],
              onChanged: (v) => setState(() => _warehouseId = v),
            ),
          ],
          const SizedBox(height: 16),
          for (var i = 0; i < _lines.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(_lines[i].productName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  [
                    '${formatQty(_lines[i].quantity)} ${unitLabel(_lines[i].unitCode)} × ${formatVnd(_lines[i].unitPrice)}',
                    if (_lines[i].lotCode != null) 'Lô ${_lines[i].lotCode}',
                    if (_lines[i].expiresOn != null) 'HSD ${formatDate(_lines[i].expiresOn!)}',
                  ].join(' · '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(formatVnd(_lines[i].amount)),
                    IconButton(
                      onPressed: () => setState(() => _lines.removeAt(i)),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
          TextButton.icon(onPressed: _addLine, icon: const Icon(Icons.add), label: const Text('Thêm sản phẩm')),
          const SizedBox(height: 8),
          if (!_opening) ...[
            AppTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.store_outlined),
              title: Text(_supplier?['name'] as String? ?? 'Chọn nhà cung cấp (nơi mua)'),
              trailing: _supplier == null
                  ? const Icon(Icons.chevron_right)
                  : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _supplier = null)),
              onTap: () async {
                final s = await pickSupplier(context, ref);
                if (s != null && mounted) setState(() => _supplier = s);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mua chịu (trả sau)'),
              subtitle: const Text('Ghi vào công nợ phải trả, tiền chỉ tính ra khi trả nhà cung cấp'),
              value: _credit,
              onChanged: (v) => setState(() {
                _credit = v;
                _due ??= DateTime.now().add(const Duration(days: 30));
              }),
            ),
            if (_credit)
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _due ?? DateTime.now(),
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                    locale: const Locale('vi'),
                  );
                  if (d != null) setState(() => _due = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Hạn trả', suffixIcon: Icon(Icons.event)),
                  child: Text(_due == null ? 'Không đặt hạn' : DateFormat('dd/MM/yyyy').format(_due!)),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text('Tổng tiền hàng', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              Text(formatVnd(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _opening
                ? 'Ghi số thuốc, phân đang có sẵn trong kho. Không tính là khoản chi.'
                : 'Tiền mua vật tư được ghi riêng, chỉ tính vào chi phí khi vật tư được dùng.',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        children: [
          OutlinedButton(onPressed: _saving ? null : () => _save(false), child: const Text('Lưu nháp')),
          FilledButton(onPressed: _saving ? null : () => _save(true), child: const Text('Lưu')),
        ],
      ),
      ),
    );
  }
}
