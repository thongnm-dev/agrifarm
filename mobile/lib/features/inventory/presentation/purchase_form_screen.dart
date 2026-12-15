import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../shared_providers.dart';
import '../data/purchase_repository.dart';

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
  final _supplier = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _supplier.dispose();
    super.dispose();
  }

  Future<void> _addLine() async {
    final p = await pickProduct(context);
    if (p == null || !mounted) return;
    final allUnits = ref.read(unitsProvider).value ?? const [];
    final units = unitsForProduct(p, allUnits);
    if (units.isEmpty) return;
    var unit = units.firstWhere((u) => u.id == p.baseUnitId, orElse: () => units.first);
    final qty = TextEditingController();
    final price = TextEditingController();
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
                      decoration: const InputDecoration(labelText: 'Số lượng'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 110,
                    child: DropdownButtonFormField<String>(
                      initialValue: unit.id,
                      items: [for (final u in units) DropdownMenuItem(value: u.id, child: Text(u.code))],
                      onChanged: (v) => setLocal(() => unit = units.firstWhere((u) => u.id == v)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: price,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Đơn giá', suffixText: 'đ/${unit.code}'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx, true),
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
        ),
      ),
    );
  }

  Future<void> _save(bool confirm) async {
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng thêm ít nhất một sản phẩm')));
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
          supplierName: _supplier.text.trim().isEmpty ? null : _supplier.text.trim(),
          confirm: confirm,
        );
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final total = _lines.fold<double>(0, (s, l) => s + l.amount);
    return Scaffold(
      appBar: AppBar(title: const Text('Nhập kho vật tư')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Mua mới')),
              ButtonSegment(value: true, label: Text('Tồn đầu kỳ')),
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
          const SizedBox(height: 16),
          for (var i = 0; i < _lines.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(_lines[i].productName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  '${formatQty(_lines[i].quantity)} ${_lines[i].unitCode} × ${formatVnd(_lines[i].unitPrice)}',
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
          if (!_opening)
            TextField(
              controller: _supplier,
              decoration: const InputDecoration(labelText: 'Nơi mua'),
            ),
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
                ? 'Tồn đầu kỳ chỉ ghi số vật tư đang có, không tính là khoản chi.'
                : 'Tiền mua vật tư được ghi riêng, chỉ tính vào chi phí khi vật tư được dùng.',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: _saving ? null : () => _save(false), child: const Text('Lưu nháp')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(onPressed: _saving ? null : () => _save(true), child: const Text('XÁC NHẬN')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
