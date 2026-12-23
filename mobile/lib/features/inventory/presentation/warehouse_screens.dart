import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/formatters.dart';
import '../../activity/presentation/product_picker.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../data/inventory_repository.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

String apiErrorText(Object e) => e is ApiException
    ? (e.isNetwork ? 'Cần kết nối mạng để thực hiện thao tác này.' : e.message)
    : 'Đã có lỗi xảy ra, vui lòng thử lại.';

void showSnack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Danh sách kho: kho chung + kho đặt tại vườn. Vật tư dùng cho vườn có kho riêng được xuất từ kho đó.
class WarehousesScreen extends ConsumerWidget {
  const WarehousesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(warehousesProvider);
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    return Scaffold(
      appBar: AppBar(title: const Text('Kho')),
      floatingActionButton: manage
          ? FloatingActionButton.extended(
              onPressed: () => editWarehouse(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Thêm kho'),
            )
          : null,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'danh sách kho', error: e, onRetry: () => ref.refresh(warehousesProvider.future)),
        data: (list) => ListView(
          padding: pagePadding(context, top: 8, bottom: 96),
          children: [
            const Text(
              'Vật tư dùng cho vườn có kho riêng được trừ ở kho của vườn, các vườn khác trừ ở kho chung.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final w in list)
              AppTile(
                margin: const EdgeInsets.only(bottom: 8),
                cardWhenStatic: true,
                leading: Icon(w['is_default'] == true ? Icons.home_work_outlined : Icons.warehouse_outlined),
                title: Text(w['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  w['is_default'] == true
                      ? 'Mặc định, cho các vườn không có kho riêng'
                      : [
                          w['orchard_name'] != null ? 'Tại ${w['orchard_name']}' : 'Không gắn vườn',
                          if (w['archived'] == true) 'Ngừng dùng',
                        ].join(' · '),
                ),
                trailing: manage ? const Icon(Icons.edit_outlined) : null,
                onTap: manage ? () => editWarehouse(context, ref, warehouse: w) : null,
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> editWarehouse(BuildContext context, WidgetRef ref, {Map<String, dynamic>? warehouse}) async {
  final orchards = ref.read(orchardsProvider).value ?? const <Orchard>[];
  final name = TextEditingController(text: warehouse?['name'] as String? ?? '');
  String? orchardId = warehouse?['orchard_id'] as String?;
  var archived = warehouse?['archived'] == true;
  final isDefault = warehouse?['is_default'] == true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ControllerScope(controllers: [name], child: StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        scrollable: true,
        title: Text(warehouse == null ? 'Thêm kho' : 'Sửa kho'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Tên kho', hintText: 'Ví dụ Kho vườn Cái Mơn'),
            ),
            if (!isDefault) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                  isExpanded: true,
                initialValue: orchardId,
                decoration: const InputDecoration(labelText: 'Đặt tại vườn'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Không gắn vườn')),
                  for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
                ],
                onChanged: (v) => setLocal(() => orchardId = v),
              ),
              if (warehouse != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ngừng dùng'),
                  subtitle: const Text('Chỉ được khi kho đã hết hàng'),
                  value: archived,
                  onChanged: (v) => setLocal(() => archived = v),
                ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    )),
  );
  final text = name.text;
  if (ok != true || text.trim().isEmpty || !context.mounted) return;
  try {
    await ref
        .read(inventoryRepositoryProvider)
        .saveWarehouse(
          ref.read(currentFarmProvider).id,
          id: warehouse?['id'] as String?,
          name: text,
          orchardId: orchardId,
          archived: archived,
          version: (warehouse?['version'] as num?)?.toInt() ?? 0,
        );
    ref.invalidate(warehousesProvider);
  } catch (e) {
    if (context.mounted) showSnack(context, apiErrorText(e));
  }
}

final lotsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, ({String? warehouseId, int? expiringDays})>((
  ref,
  k,
) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(inventoryRepositoryProvider)
      .lots(farm.id, warehouseId: k.warehouseId, expiringDays: k.expiringDays);
});

/// Lô hàng và hạn dùng: lô hết hạn trước ở trên. Xuất dùng trong nhật ký được trừ vào lô hết hạn trước (FEFO).
class LotsScreen extends ConsumerStatefulWidget {
  const LotsScreen({super.key, this.expiringOnly = false});
  final bool expiringOnly;

  @override
  ConsumerState<LotsScreen> createState() => _LotsScreenState();
}

class _LotsScreenState extends ConsumerState<LotsScreen> {
  late bool _expiring = widget.expiringOnly;

  @override
  Widget build(BuildContext context) {
    final key = (warehouseId: null as String?, expiringDays: _expiring ? 30 : null);
    final async = ref.watch(lotsProvider(key));
    return Scaffold(
      appBar: AppBar(title: const Text('Lô và hạn dùng')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ChipScrollRow(
              padding: pagePadding(context, top: 0, bottom: 0),
              children: [
                ChoiceChip(label: const Text('Tất cả lô'), selected: !_expiring, onSelected: (_) => setState(() => _expiring = false)),
                ChoiceChip(
                  label: const Text('Sắp hết hạn (30 ngày)'),
                  selected: _expiring,
                  onSelected: (_) => setState(() => _expiring = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => LoadError(what: 'lô hàng', error: e, onRetry: () => ref.refresh(lotsProvider(key).future)),
              data: (lots) => lots.isEmpty
                  ? const EmptyState(
                      icon: Icons.event_available_outlined,
                      title: 'Chưa có lô nào còn hàng',
                      message: 'Khi nhập kho, ghi mã lô và hạn dùng để app nhắc vật tư sắp hết hạn.',
                    )
                  : ListView(padding: pagePadding(context), children: [for (final l in lots) LotTile(lot: l)]),
            ),
          ),
        ],
      ),
    );
  }
}

class LotTile extends StatelessWidget {
  const LotTile({super.key, required this.lot});
  final Map<String, dynamic> lot;

  @override
  Widget build(BuildContext context) {
    final days = lot['days_left'];
    final soon = isExpiringSoon(days);
    final expired = ((days as num?) ?? 1) < 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          expired ? Icons.dangerous_outlined : (soon ? Icons.warning_amber : Icons.inventory_2_outlined),
          color: expired ? AppColors.error : (soon ? AppColors.warning : null),
        ),
        title: Text(lot['product_name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          [
            if (lot['lot_code'] != null) 'Lô ${lot['lot_code']}',
            if (lot['expires_on'] != null) 'HSD ${formatDate(lot['expires_on'] as String)}',
            lot['warehouse_name'] as String? ?? '',
          ].join(' · '),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${formatQty(qtyOf(lot['quantity']))} ${unitLabel(lot['base_unit_code'] as String?)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              expiryLabel(days),
              style: TextStyle(fontSize: AppText.caption, color: expired ? AppColors.error : (soon ? AppColors.warningText : AppColors.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chuyển kho một sản phẩm (theo đơn vị gốc); chọn lô nếu muốn chuyển đúng lô.
Future<void> showTransferDialog(BuildContext context, WidgetRef ref, {String? fromWarehouseId}) async {
  final farm = ref.read(currentFarmProvider);
  final repo = ref.read(inventoryRepositoryProvider);
  final List<Map<String, dynamic>> whs;
  try {
    whs = (await repo.warehouses(farm.id)).where((w) => w['archived'] != true).toList();
  } catch (e) {
    if (context.mounted) showSnack(context, apiErrorText(e));
    return;
  }
  if (!context.mounted) return;
  if (whs.length < 2) {
    showSnack(context, 'Cần ít nhất hai kho để chuyển. Thêm kho trong Cài đặt > Kho.');
    return;
  }
  final product = await pickProduct(context);
  if (product == null || !context.mounted) return;
  String from = fromWarehouseId ?? whs.first['id'] as String;
  String to = whs.firstWhere((w) => w['id'] != from)['id'] as String;
  String? lotId;
  var lots = <Map<String, dynamic>>[];
  Future<void> loadLots(void Function(void Function()) setLocal) async {
    try {
      final l = await repo.lots(farm.id, warehouseId: from, productId: product.id);
      setLocal(() {
        lots = l;
        lotId = null;
      });
    } catch (_) {}
  }

  final qty = TextEditingController();
  final notes = TextEditingController();
  var date = DateTime.now();
  var loaded = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ControllerScope(controllers: [qty, notes], child: StatefulBuilder(
      builder: (ctx, setLocal) {
        if (!loaded) {
          loaded = true;
          loadLots(setLocal);
        }
        return AlertDialog(
          title: Text('Chuyển kho: ${product.name}'),
          content: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: from,
                  decoration: const InputDecoration(labelText: 'Từ kho'),
                  items: [for (final w in whs) DropdownMenuItem(value: w['id'] as String, child: Text(w['name'] as String))],
                  onChanged: (v) {
                    setLocal(() {
                      from = v!;
                      if (to == from) to = whs.firstWhere((w) => w['id'] != from)['id'] as String;
                    });
                    loadLots(setLocal);
                  },
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey('to-$from'),
                  initialValue: to,
                  decoration: const InputDecoration(labelText: 'Đến kho'),
                  items: [
                    for (final w in whs.where((w) => w['id'] != from))
                      DropdownMenuItem(value: w['id'] as String, child: Text(w['name'] as String)),
                  ],
                  onChanged: (v) => setLocal(() => to = v!),
                ),
                if (lots.isNotEmpty)
                  DropdownButtonFormField<String?>(
                  isExpanded: true,
                    key: ValueKey('lot-$from'),
                    initialValue: lotId,
                    decoration: const InputDecoration(labelText: 'Lô'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Không chọn lô')),
                      for (final l in lots)
                        DropdownMenuItem(
                          value: l['lot_id'] as String,
                          child: Text(
                            [
                              l['lot_code'] ?? 'Không mã',
                              if (l['expires_on'] != null) 'HSD ${formatDate(l['expires_on'] as String)}',
                              '${formatQty(qtyOf(l['quantity']))} ${unitLabel(l['base_unit_code'] as String?)}',
                            ].join(' · '),
                          ),
                        ),
                    ],
                    onChanged: (v) => setLocal(() => lotId = v),
                  ),
                TextField(
                  controller: qty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Số lượng', suffixText: unitLabel(product.baseUnitCode)),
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
                    decoration: const InputDecoration(labelText: 'Ngày chuyển', suffixIcon: Icon(Icons.calendar_today)),
                    child: Text(DateFormat('dd/MM/yyyy').format(date)),
                  ),
                ),
                TextField(controller: notes, decoration: const InputDecoration(labelText: 'Ghi chú')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Chuyển'),
            ),
          ],
        );
      },
    )),
  );
  final q = double.tryParse(parseDecimalInput(qty.text) ?? '');
  final note = notes.text.trim();
  if (ok != true || !context.mounted) return;
  if (q == null || q <= 0) {
    showSnack(context, 'Vui lòng nhập số lượng lớn hơn 0');
    return;
  }
  try {
    await repo.transfer(
      farm.id,
      transferredOn: isoDate(date),
      fromWarehouseId: from,
      toWarehouseId: to,
      productId: product.id,
      baseQuantity: q,
      lotId: lotId,
      notes: note.isEmpty ? null : note,
    );
    if (context.mounted) showSnack(context, 'Đã chuyển ${formatQty(q)} ${unitLabel(product.baseUnitCode)}');
  } catch (e) {
    if (context.mounted) showSnack(context, apiErrorText(e));
  }
}
