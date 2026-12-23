import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/quick_date_field.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart' show money;
import '../../guest/presentation/guest_providers.dart';
import '../../ledger/presentation/supplier_picker.dart';
import '../../shared_providers.dart';
import '../data/purchase_repository.dart';
import 'purchases_screen.dart' show purchasesProvider;
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/page_width.dart';

/// WF-24 Nhập kho: mua mới hoặc tồn đầu kỳ. Tiền mua không tính vào Tổng chi (ADR-017).
class PurchaseFormScreen extends ConsumerStatefulWidget {
  const PurchaseFormScreen({super.key, this.openingBalance = false, this.editId});
  final bool openingBalance;

  /// Sửa phiếu nhập nháp.
  final String? editId;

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

  /// Phiếu nháp đang sửa, đúng như lúc mở (giữ version, ghi chú, ngày trả tiền).
  Map<String, dynamic>? _edit;
  String? _editSig;
  bool get _loading => widget.editId != null && _edit == null;

  @override
  void initState() {
    super.initState();
    if (widget.editId != null) _loadEdit(widget.editId!);
  }

  Future<void> _loadEdit(String id) async {
    final farm = ref.read(currentFarmProvider);
    try {
      final p = await ref.read(inventoryRepositoryProvider).purchase(farm.id, id);
      if (!mounted) return;
      final products = await loadList(ref, productsProvider);
      final units = await loadUnits(ref);
      if (!mounted) return;
      setState(() {
        _edit = p;
        _opening = p['is_opening_balance'] == true;
        _date = DateTime.tryParse(p['purchased_on'] as String? ?? '') ?? _date;
        if (p['supplier_name'] != null) _supplier = {'id': p['supplier_id'], 'name': p['supplier_name']};
        _warehouseId = p['warehouse_id'] as String?;
        _credit = p['on_credit'] == true;
        _due = DateTime.tryParse(p['due_on'] as String? ?? '');
        for (final i in (p['items'] as List? ?? const []).cast<Map<String, dynamic>>()) {
          final qty = money(i['quantity']);
          final product = products.where((x) => x.id == i['product_id']).firstOrNull;
          final base = i['base_quantity'] == null
              ? qty * (product?.factorFor(i['unit_id'] as String, units) ?? 1)
              : money(i['base_quantity']);
          // unit_price của máy chủ là giá theo đơn vị gốc: tính lại giá theo đơn vị đã chọn từ thành tiền.
          _lines.add(PurchaseLineDraft(
            productId: i['product_id'] as String,
            productName: i['product_name'] as String? ?? '',
            quantity: qty,
            unitId: i['unit_id'] as String,
            unitCode: i['unit_code'] as String? ?? '',
            unitPrice: qty > 0 ? (money(i['amount_vnd']) / qty).roundToDouble() : 0,
            baseQuantity: base,
            lotCode: i['lot_code'] as String?,
            expiresOn: i['expires_on'] as String?,
            orderItemId: i['order_item_id'] as String?,
          ));
        }
        _editSig = _sig();
      });
    } catch (e) {
      if (!mounted) return;
      showSnack(context, 'Không mở được phiếu nháp này. Hãy thử lại khi có mạng.');
      context.pop();
    }
  }

  String _sig() => jsonEncode(_body(false));

  Map<String, dynamic> _body(bool confirm) {
    final credit = _credit && !_opening;
    return purchaseBody(
      id: widget.editId ?? '',
      purchasedOn: isoDate(_date),
      openingBalance: _opening,
      lines: _lines,
      supplierId: _opening ? null : _supplier?['id'] as String?,
      warehouseId: _warehouseId,
      supplierName: _opening ? null : _supplier?['name'] as String?,
      onCredit: credit,
      dueOn: credit && _due != null ? isoDate(_due!) : null,
      confirm: confirm,
    );
  }

  Future<void> _saveEdit(Map<String, dynamic> old, bool confirm) async {
    final farm = ref.read(currentFarmProvider);
    final body = {..._body(confirm), 'notes': old['notes'], 'version': ?old['version']};
    // Ngày trả tiền ghi riêng (khác ngày nhập) thì giữ.
    if (body['paid_on'] != null && old['paid_on'] != null && old['paid_on'] != old['purchased_on']) {
      body['paid_on'] = old['paid_on'];
    }
    setState(() => _saving = true);
    try {
      if (ref.read(isGuestProvider)) {
        await ref.read(purchaseRepositoryProvider).updateLocal(farm.id, widget.editId!, body);
      } else {
        await ref.read(inventoryRepositoryProvider).updatePurchase(farm.id, widget.editId!, body);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, e.isNetwork ? 'Không có mạng. Hãy thử lại khi có mạng.' : e.message);
      return;
    }
    ref.invalidate(purchasesProvider);
    ref.invalidate(productsProvider);
    if (!mounted) return;
    showSnack(context, confirm ? 'Đã nhập kho' : 'Đã lưu thay đổi', success: true);
    context.pop();
  }

  Future<void> _addLine() async {
    final p = await pickProduct(context);
    if (p == null || !mounted) return;
    final line = await _editLine(p);
    if (line != null && mounted) setState(() => _lines.add(line));
  }

  /// Chạm vào một dòng để sửa số lượng, giá, lô.
  Future<void> _changeLine(int i) async {
    final old = _lines[i];
    final p = (await loadList(ref, productsProvider)).where((p) => p.id == old.productId).firstOrNull;
    if (p == null || !mounted) return;
    final line = await _editLine(p, old: old);
    if (line != null && mounted) setState(() => _lines[i] = line);
  }

  Future<PurchaseLineDraft?> _editLine(ProductInfo p, {PurchaseLineDraft? old}) async {
    final allUnits = await loadUnits(ref);
    if (!mounted) return null;
    final units = unitsForProduct(p, allUnits);
    if (units.isEmpty) {
      showSnack(context, unitsMissingText);
      return null;
    }
    var unit = units.firstWhere((u) => u.id == (old?.unitId ?? p.baseUnitId), orElse: () => units.first);
    final qty = TextEditingController(text: old == null ? '' : formatDecimalInput('${old.quantity}'));
    final price = TextEditingController(text: old == null ? '' : formatVndInput(old.unitPrice));
    final lot = TextEditingController(text: old?.lotCode ?? '');
    DateTime? expires = DateTime.tryParse(old?.expiresOn ?? '');
    String? qtyError;
    String? priceError;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ControllerScope(controllers: [qty, price, lot], child: StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          scrollable: true,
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
                decoration: const InputDecoration(labelText: 'Mã lô (tùy chọn)'),
              ),
              const SizedBox(height: 12),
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
                  decoration: const InputDecoration(labelText: 'Hạn dùng (tùy chọn)', suffixIcon: Icon(Icons.event)),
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
                  qtyError = q == null || double.parse(q) <= 0 ? 'Cần nhập' : null;
                  priceError = pr == null ? 'Nhập đơn giá (nhập 0 nếu được tặng)' : null;
                });
                if (qtyError == null && priceError == null) Navigator.pop(ctx, true);
              },
              child: Text(old == null ? 'Thêm' : 'Xong'),
            ),
          ],
        ),
      )),
    );
    final q = parseDecimalInput(qty.text);
    final pr = double.tryParse(price.text.replaceAll('.', '').replaceAll(',', '').trim());
    if (ok != true || q == null || pr == null || double.parse(q) <= 0) return null;
    final quantity = double.parse(q);
    return PurchaseLineDraft(
      productId: p.id,
      productName: p.name,
      quantity: quantity,
      unitId: unit.id,
      unitCode: unit.code,
      unitPrice: pr,
      baseQuantity: quantity * (p.factorFor(unit.id, allUnits) ?? 1),
      lotCode: lot.text.trim().isEmpty ? null : lot.text.trim(),
      expiresOn: expires == null ? null : isoDate(expires!),
      orderItemId: old?.orderItemId,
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
    final edit = _edit;
    if (edit != null) return _saveEdit(edit, confirm);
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
      dirty: !_saving && (widget.editId == null ? _lines.isNotEmpty : _edit != null && _sig() != _editSig),
      child: Scaffold(
      appBar: AppBar(title: Text(widget.editId == null ? 'Nhập kho vật tư' : 'Sửa phiếu nhập nháp')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: pagePadding(context),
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
          // Cùng kiểu chọn ngày với các form ghi hằng ngày: Hôm nay / Hôm qua / Khác.
          QuickDateField(label: 'Ngày nhập', value: _date, onChanged: (d) => setState(() => _date = d)),
          if (whs.length > 1) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
                  isExpanded: true,
              initialValue: _warehouseId,
              decoration: const InputDecoration(labelText: 'Nhập vào kho'),
              items: [
                for (final w in whs)
                  DropdownMenuItem(value: w['is_default'] == true ? null : w['id'] as String, child: Text(w['name'] as String)),
                if (_warehouseId != null && whs.every((w) => w['id'] != _warehouseId || w['is_default'] == true))
                  DropdownMenuItem(value: _warehouseId, child: const Text('Kho đang ghi trên phiếu')),
              ],
              onChanged: (v) => setState(() => _warehouseId = v),
            ),
          ],
          const SizedBox(height: 16),
          for (var i = 0; i < _lines.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => _changeLine(i),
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
          OutlinedButton(onPressed: _saving || _loading ? null : () => _save(false), child: const Text('Lưu nháp')),
          FilledButton(onPressed: _saving || _loading ? null : () => _save(true), child: const Text('Lưu')),
        ],
      ),
      ),
    );
  }
}
