import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../ledger/presentation/supplier_picker.dart';
import '../../shared_providers.dart';
import '../data/inventory_repository.dart';
import 'warehouse_screens.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/form_widgets.dart' show FormActionBar;
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

final ordersProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, bool>((ref, openOnly) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(inventoryRepositoryProvider).orders(farm.id, status: openOnly ? 'OPEN' : null);
});

final orderProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(inventoryRepositoryProvider).order(farm.id, id);
});

/// Đơn đặt hàng nhà cung cấp: đơn chờ hàng trước, đơn quá ngày dự kiến tô đỏ.
class PurchaseOrdersScreen extends ConsumerStatefulWidget {
  const PurchaseOrdersScreen({super.key});

  @override
  ConsumerState<PurchaseOrdersScreen> createState() => _PurchaseOrdersScreenState();
}

class _PurchaseOrdersScreenState extends ConsumerState<PurchaseOrdersScreen> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ordersProvider(_open));
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    return Scaffold(
      appBar: AppBar(title: const Text('Đơn đặt hàng')),
      floatingActionButton: manage
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/purchase-orders/new');
                ref.invalidate(ordersProvider);
              },
              icon: const Icon(Icons.add),
              label: const Text('Tạo đơn'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ChipScrollRow(
              padding: pagePadding(context, top: 0, bottom: 0),
              children: [
                ChoiceChip(label: const Text('Đang chờ hàng'), selected: _open, onSelected: (_) => setState(() => _open = true)),
                ChoiceChip(label: const Text('Tất cả'), selected: !_open, onSelected: (_) => setState(() => _open = false)),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => LoadError(what: 'đơn đặt hàng', error: e, onRetry: () => ref.refresh(ordersProvider(_open).future)),
              data: (orders) => orders.isEmpty
                  ? EmptyState(
                      icon: Icons.local_shipping_outlined,
                      title: _open ? 'Không có đơn đang chờ hàng' : 'Chưa có đơn đặt hàng',
                      message: 'Tạo đơn khi đặt vật tư với nhà cung cấp. Khi hàng về, bấm "Nhận hàng" để nhập kho.',
                    )
                  : ListView(
                      padding: pagePadding(context, top: 8, bottom: 96),
                      children: [for (final o in orders) OrderTile(order: o)],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class OrderTile extends ConsumerWidget {
  const OrderTile({super.key, required this.order});
  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overdue = order['overdue'] == true;
    return AppTile(
      margin: const EdgeInsets.only(bottom: 8),
      title: Text(order['supplier_name'] as String? ?? 'Nhà cung cấp', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        [
          'Đặt ${formatDate(order['ordered_on'] as String)}',
          if (order['expected_on'] != null) 'dự kiến ${formatDate(order['expected_on'] as String)}',
          orderStatusLabel(order['status'] as String?),
        ].join(' · '),
        style: TextStyle(color: overdue ? AppColors.error : null),
      ),
      trailing: Text(formatVnd(money(order['total_vnd'])), style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: () async {
        await context.push('/purchase-orders/${order['id']}');
        ref.invalidate(ordersProvider);
      },
    );
  }
}

/// Tạo đơn đặt hàng: nhà cung cấp, ngày dự kiến nhận, kho nhận, các dòng sản phẩm.
class PurchaseOrderFormScreen extends ConsumerStatefulWidget {
  const PurchaseOrderFormScreen({super.key});

  @override
  ConsumerState<PurchaseOrderFormScreen> createState() => _PurchaseOrderFormScreenState();
}

class _PurchaseOrderFormScreenState extends ConsumerState<PurchaseOrderFormScreen> {
  Map<String, dynamic>? _supplier;
  String? _warehouseId;
  DateTime _ordered = DateTime.now();
  DateTime? _expected;
  final List<OrderLineDraft> _lines = [];
  bool _saving = false;

  Future<void> _addLine() async {
    final p = await pickProduct(context);
    if (p == null || !mounted) return;
    final allUnits = await loadUnits(ref);
    if (!mounted) return;
    final units = unitsForProduct(p, allUnits);
    if (units.isEmpty) {
      showSnack(context, unitsMissingText);
      return;
    }
    var unit = units.firstWhere((u) => u.id == p.baseUnitId, orElse: () => units.first);
    final qty = TextEditingController();
    final price = TextEditingController();
    String? qtyError;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ControllerScope(controllers: [qty, price], child: StatefulBuilder(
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
                decoration: InputDecoration(labelText: 'Đơn giá dự kiến', suffixText: 'đ/${unitLabel(unit.code)}'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () {
                // Không đóng hộp thoại khi số lượng sai, tránh mất dòng sản phẩm mà không biết.
                final q = double.tryParse(parseDecimalInput(qty.text) ?? '');
                if (q == null || q <= 0) {
                  setLocal(() => qtyError = 'Cần nhập');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Thêm'),
            ),
          ],
        ),
      )),
    );
    final q = double.tryParse(parseDecimalInput(qty.text) ?? '');
    final pr = double.tryParse(price.text.replaceAll('.', '').replaceAll(',', '').trim()) ?? 0;
    if (ok != true || q == null || q <= 0) return;
    setState(
      () => _lines.add(
        OrderLineDraft(productId: p.id, productName: p.name, quantity: q, unitId: unit.id, unitCode: unit.code, unitPrice: pr),
      ),
    );
  }

  Future<void> _save(bool confirm) async {
    if (_supplier == null || _lines.isEmpty) {
      showSnack(context, 'Chọn nhà cung cấp và thêm ít nhất một sản phẩm');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .createOrder(
            ref.read(currentFarmProvider).id,
            supplierId: _supplier!['id'] as String,
            orderedOn: isoDate(_ordered),
            expectedOn: _expected == null ? null : isoDate(_expected!),
            warehouseId: _warehouseId,
            lines: List.of(_lines),
            confirm: confirm,
          );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, apiErrorText(e));
      }
    }
  }

  Widget _date(String label, DateTime? value, ValueChanged<DateTime> onPick, {DateTime? last}) => InkWell(
    onTap: () async {
      final d = await showDatePicker(
        context: context,
        initialDate: value ?? DateTime.now(),
        firstDate: DateTime(2015),
        lastDate: last ?? DateTime.now().add(const Duration(days: 365)),
        locale: const Locale('vi'),
      );
      if (d != null) onPick(d);
    },
    child: InputDecorator(
      isEmpty: value == null,
      decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_today)),
      child: Text(value == null ? '' : DateFormat('dd/MM/yyyy').format(value)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final whs = (ref.watch(warehousesProvider).value ?? const []).where((w) => w['archived'] != true).toList();
    final total = _lines.fold<double>(0, (s, l) => s + l.amount);
    return Scaffold(
      appBar: AppBar(title: const Text('Đơn đặt hàng mới')),
      body: ListView(
        padding: pagePadding(context),
        children: [
          AppTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.store_outlined),
            title: Text(_supplier?['name'] as String? ?? 'Chọn nhà cung cấp'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final s = await pickSupplier(context, ref);
              if (s != null && mounted) setState(() => _supplier = s);
            },
          ),
          const SizedBox(height: 12),
          _date('Ngày đặt', _ordered, (d) => setState(() => _ordered = d), last: DateTime.now()),
          const SizedBox(height: 8),
          _date('Dự kiến nhận', _expected, (d) => setState(() => _expected = d)),
          if (whs.length > 1) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
                  isExpanded: true,
              initialValue: _warehouseId,
              decoration: const InputDecoration(labelText: 'Nhận vào kho'),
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
                subtitle: Text('${formatQty(_lines[i].quantity)} ${unitLabel(_lines[i].unitCode)} × ${formatVnd(_lines[i].unitPrice)}'),
                trailing: IconButton(onPressed: () => setState(() => _lines.removeAt(i)), icon: const Icon(Icons.delete_outline)),
              ),
            ),
          TextButton.icon(onPressed: _addLine, icon: const Icon(Icons.add), label: const Text('Thêm sản phẩm')),
          Row(
            children: [
              const Expanded(child: Text('Tổng tiền dự kiến', style: TextStyle(fontWeight: FontWeight.w600))),
              Text(formatVnd(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ],
          ),
          const Text(
            'Đơn đặt chưa ghi kho hay tiền. Khi nhận hàng, app tạo phiếu nhập kho tương ứng.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
      // Nút lưu cố định ở đáy như các form khác.
      bottomNavigationBar: FormActionBar(
        children: [
          OutlinedButton(onPressed: _saving ? null : () => _save(false), child: const Text('Lưu nháp')),
          FilledButton(onPressed: _saving ? null : () => _save(true), child: const Text('Đã đặt hàng')),
        ],
      ),
    );
  }
}

/// Chi tiết đơn: số đặt, đã nhận, còn lại; nhận hàng tạo phiếu nhập.
class PurchaseOrderDetailScreen extends ConsumerWidget {
  const PurchaseOrderDetailScreen({super.key, required this.orderId});
  final String orderId;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
    try {
      await action();
      ref.invalidate(orderProvider(orderId));
    } catch (e) {
      if (context.mounted) showSnack(context, apiErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderProvider(orderId));
    final farm = ref.watch(currentFarmProvider);
    final manage = canConfirm(farm.role);
    final repo = ref.read(inventoryRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Đơn đặt hàng')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'đơn đặt hàng', error: e, onRetry: () => ref.refresh(orderProvider(orderId).future)),
        data: (o) {
          final status = o['status'] as String?;
          final items = (o['items'] as List? ?? const []).cast<Map<String, dynamic>>();
          final open = status == 'ORDERED' || status == 'PARTIAL';
          return ListView(
            padding: pagePadding(context, top: 8, bottom: 32),
            children: [
              Text(o['supplier_name'] as String? ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(
                [
                  'Đặt ${formatDate(o['ordered_on'] as String)}',
                  if (o['expected_on'] != null) 'dự kiến ${formatDate(o['expected_on'] as String)}',
                  if (o['warehouse_name'] != null) 'kho ${o['warehouse_name']}',
                ].join(' · '),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  Chip(label: Text(orderStatusLabel(status))),
                  if (o['overdue'] == true)
                    const Chip(label: Text('Quá ngày dự kiến', style: TextStyle(color: AppColors.error))),
                ],
              ),
              const SizedBox(height: 8),
              for (final it in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(it['product_name'] as String? ?? ''),
                  subtitle: Text(
                    'Đặt ${formatQty(qtyOf(it['quantity']))} ${unitLabel(it['unit_code'] as String?)} × ${formatVnd(money(it['unit_price']))}'
                    '${qtyOf(it['remaining_quantity']) > 0 && status != 'DRAFT' ? ' · còn ${formatQty(qtyOf(it['remaining_quantity']))}' : ''}',
                  ),
                  trailing: Text(formatVnd(money(it['amount_vnd']))),
                ),
              const Divider(),
              Row(
                children: [
                  const Expanded(child: Text('Tổng', style: TextStyle(fontWeight: FontWeight.w800))),
                  Text(formatVnd(money(o['total_vnd'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                ],
              ),
              const SizedBox(height: 16),
              if (manage && status == 'DRAFT')
                FilledButton(
                  onPressed: () => _run(context, ref, () => repo.markOrdered(farm.id, o)),
                  child: const Text('Đánh dấu đã đặt hàng'),
                ),
              if (manage && open)
                FilledButton.icon(
                  onPressed: () => _run(context, ref, () => showReceiveDialog(context, ref, o)),
                  icon: const Icon(Icons.move_to_inbox_outlined),
                  label: const Text('Nhận hàng'),
                ),
              if (manage && (status == 'DRAFT' || status == 'ORDERED'))
                TextButton(
                  onPressed: () => _run(context, ref, () => repo.cancelOrder(farm.id, orderId)),
                  child: const Text('Hủy đơn'),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Nhận hàng: số nhận mặc định là phần còn lại của từng dòng; có thể chọn mua chịu.
Future<void> showReceiveDialog(BuildContext context, WidgetRef ref, Map<String, dynamic> order) async {
  final items = (order['items'] as List).cast<Map<String, dynamic>>();
  final ctrls = {
    for (final it in items) it['id'] as String: TextEditingController(text: formatQty(qtyOf(it['remaining_quantity']))),
  };
  var credit = false;
  var date = DateTime.now();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ControllerScope(controllers: [...ctrls.values], child: StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Nhận hàng'),
        content: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final it in items)
                TextField(
                  controller: ctrls[it['id']],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: it['product_name'] as String?, suffixText: unitLabel(it['unit_code'] as String?)),
                ),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now(),
                    locale: const Locale('vi'),
                  );
                  if (d != null) setLocal(() => date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Ngày nhận', suffixIcon: Icon(Icons.calendar_today)),
                  child: Text(DateFormat('dd/MM/yyyy').format(date)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mua chịu (trả sau)'),
                value: credit,
                onChanged: (v) => setLocal(() => credit = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Nhập kho'),
          ),
        ],
      ),
    )),
  );
  final qtys = {for (final e in ctrls.entries) e.key: double.tryParse(parseDecimalInput(e.value.text) ?? '') ?? 0};
  if (ok != true) return;
  if (qtys.values.every((q) => q <= 0)) {
    if (context.mounted) showSnack(context, 'Chưa nhập số lượng nhận');
    return;
  }
  await ref
      .read(inventoryRepositoryProvider)
      .receive(
        ref.read(currentFarmProvider).id,
        order['id'] as String,
        receivedOn: isoDate(date),
        quantities: qtys,
        onCredit: credit,
        dueOn: credit ? isoDate(date.add(const Duration(days: 30))) : null,
      );
  if (context.mounted) showSnack(context, 'Đã nhập kho. Tồn kho cập nhật sau khi đồng bộ.');
}
