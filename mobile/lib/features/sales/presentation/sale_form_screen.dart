import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/database/app_database.dart' show LedgerRecord;
import '../../../core/network/api_exception.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/quick_date_field.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/transaction_form_screen.dart' show parseVndInput;
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_chip_picker.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/page_width.dart';

final buyersProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(financeRepositoryProvider).buyers(farm.id);
});

/// WF-23 Phiếu bán: theo kg từng loại hoặc bao vườn, gắn các lần thu hoạch, ghi tiền cọc.
/// Phiếu bán đã xác nhận là nguồn doanh thu duy nhất cho lần bán đó (ADR-017).
class SaleFormScreen extends ConsumerStatefulWidget {
  const SaleFormScreen({super.key, this.orchardId, this.harvestId, this.editId});

  /// Sửa phiếu bán nháp.
  final String? editId;
  final String? orchardId;
  final String? harvestId;

  @override
  ConsumerState<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends ConsumerState<SaleFormScreen> {
  late String? _orchardId = widget.orchardId;
  Map<String, dynamic>? _buyer;
  bool _lumpSum = false;
  DateTime _date = DateTime.now();
  late final Set<String> _harvestIds = {?widget.harvestId};
  final _kg = <String, TextEditingController>{};
  final _price = <String, TextEditingController>{};
  final _lump = TextEditingController();
  final _deposit = TextEditingController();
  final _notes = TextEditingController();
  bool _prefilled = false;
  bool _saving = false;

  /// Tăng khi gõ vào ô chữ: chỉ phần tổng và chốt "bỏ thông tin đang nhập" dựng lại, không phải cả form.
  final _typed = ValueNotifier(0);
  late bool _editLoading = widget.editId != null;
  String? _editSig;

  /// Tiền đã nhận của phiếu đang sửa (ghi thêm hoặc xóa ở màn chi tiết phiếu).
  double _paid = 0;

  @override
  void initState() {
    super.initState();
    if (widget.editId != null) _loadEdit(widget.editId!);
  }

  /// Phiếu trên máy giữ body đã gửi hoặc bản máy chủ trả về; hai dạng cùng tên trường, trừ danh sách thu hoạch.
  Future<void> _loadEdit(String id) async {
    final row = await ref.read(financeRepositoryProvider).watchOne(id).first;
    if (!mounted) return;
    if (row == null || row.status != 'DRAFT') {
      showSnack(context, 'Chỉ sửa được phiếu nháp.');
      context.pop();
      return;
    }
    final d = decodeData(row.data);
    final ids = d['harvest_ids'] as List? ?? [for (final h in (d['harvests'] as List? ?? const [])) (h as Map)['id']];
    setState(() {
      _orchardId = row.orchardId;
      if (d['buyer_id'] != null) _buyer = {'id': d['buyer_id'], 'name': d['buyer_name']};
      _lumpSum = d['sale_type'] == 'LUMP_SUM';
      _date = DateTime.tryParse(row.occurredOn) ?? _date;
      _harvestIds.addAll(ids.cast<String>());
      for (final i in (d['items'] as List? ?? const []).cast<Map>()) {
        final grade = i['grade_id'] as String?;
        if (grade == null) continue;
        _c(_kg, grade).text = formatDecimalInput('${i['weight_kg']}');
        _c(_price, grade).text = formatVndInput(money(i['unit_price_vnd']));
      }
      if (_lumpSum && money(d['total_vnd']) > 0) _lump.text = formatVndInput(money(d['total_vnd']));
      _notes.text = d['notes'] as String? ?? '';
      _paid = money(d['paid_vnd']);
      _editLoading = false;
      _editSig = _sig();
    });
  }

  String _sig() => [
    _buyer?['id'], _orchardId, _lumpSum, isoDate(_date), (_harvestIds.toList()..sort()).join(','),
    for (final m in [_kg, _price]) for (final k in m.keys.toList()..sort()) if (m[k]!.text.trim().isNotEmpty) '$k=${m[k]!.text.trim()}',
    _lump.text.trim(), _notes.text.trim(),
  ].join('|');

  @override
  void dispose() {
    _typed.dispose();
    for (final c in [..._kg.values, ..._price.values, _lump, _deposit, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _c(Map<String, TextEditingController> m, String id) => m.putIfAbsent(id, TextEditingController.new);

  List<SaleLineDraft> _lines(List<CatalogEntry> grades) => [
    for (final g in grades)
      if ((double.tryParse(parseDecimalInput(_c(_kg, g.id).text) ?? '') ?? 0) > 0 && parseVndInput(_c(_price, g.id).text) != null)
        SaleLineDraft(
          gradeId: g.id,
          gradeName: g.name,
          weightKg: double.parse(parseDecimalInput(_c(_kg, g.id).text)!),
          unitPrice: parseVndInput(_c(_price, g.id).text)!,
        ),
  ];

  /// Điền sẵn sản lượng theo loại từ các lần thu hoạch đã chọn.
  void _prefillFromHarvests(List<Map<String, dynamic>> harvests) {
    final sums = <String, double>{};
    for (final h in harvests.where((h) => _harvestIds.contains(h['id']))) {
      for (final it in (h['items'] as List? ?? const []).cast<Map>()) {
        final id = it['grade_id'] as String;
        sums[id] = (sums[id] ?? 0) + money(it['weight_kg']);
      }
    }
    for (final e in sums.entries) {
      _c(_kg, e.key).text = formatQty(e.value);
    }
  }

  Future<void> _pickBuyer() async {
    final list = await ref.read(buyersProvider.future);
    if (!mounted) return;
    final nameCtrl = TextEditingController();
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => ControllerScope(controllers: [nameCtrl], child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Người mua', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.title)),
            for (final b in list)
              AppTile(
                leading: const Icon(Icons.person_outline),
                title: Text(b['name'] as String),
                subtitle: b['phone'] == null ? null : Text(b['phone'] as String),
                onTap: () => Navigator.pop(ctx, b),
              ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Người mua mới', hintText: 'Ví dụ Chú Tư (thương lái)'),
                  ),
                ),
                IconButton.filled(
                  icon: const Icon(Icons.add),
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final farm = ref.read(currentFarmProvider);
                    final b = await ref.read(financeRepositoryProvider).createBuyer(farm.id, nameCtrl.text);
                    if (ctx.mounted) Navigator.pop(ctx, b);
                  },
                ),
              ],
            ),
          ],
        ),
      )),
    );
    if (picked != null) setState(() => _buyer = picked);
  }

  Future<void> _save({required bool confirm}) async {
    final grades = ref.read(catalogKindProvider('harvest_grade')).value ?? const <CatalogEntry>[];
    final lines = _lines(grades);
    final lump = parseVndInput(_lump.text);
    if (confirm && !_lumpSum && lines.isEmpty) return _snack('Nhập khối lượng và đơn giá ít nhất một loại');
    if (confirm && _lumpSum && lump == null) return _snack('Nhập tổng giá trị bao vườn');
    final deposit = parseVndInput(_deposit.text);
    final total = _lumpSum ? (lump ?? 0) : saleTotal(lines);
    if (confirm && deposit != null && deposit > total) return _snack('Tiền cọc lớn hơn giá trị phiếu bán');
    if (confirm && _paid > total) return _snack('Tiền đã nhận (${formatVnd(_paid)}) lớn hơn giá trị phiếu bán');
    try {
      await ensureSeasonOpen(ref, [?_orchardId], isoDate(_date));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return;
    }
    final farm = ref.read(currentFarmProvider);
    final orchards = ref.read(orchardsProvider).value ?? const <Orchard>[];
    setState(() => _saving = true);
    final id = await ref
        .read(financeRepositoryProvider)
        .saveSale(
          farm.id,
          buyerId: _buyer?['id'] as String?,
          buyerName: _buyer?['name'] as String?,
          orchardId: _orchardId,
          orchardName: orchards.where((o) => o.id == _orchardId).firstOrNull?.name,
          soldOn: isoDate(_date),
          lumpSum: _lumpSum,
          lines: lines,
          lumpSumTotal: lump,
          harvestIds: _harvestIds.toList(),
          deposit: deposit,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          confirm: confirm,
          editId: widget.editId,
        );
    if (!mounted) return;
    if (widget.editId != null) {
      showSnack(context, confirm ? 'Đã lưu và xác nhận' : 'Đã lưu thay đổi', success: true);
      context.pop();
      return;
    }
    showSnack(context, confirm ? 'Đã lưu phiếu bán' : 'Đã lưu nháp phiếu bán', success: true);
    context.pushReplacement('/sales/$id');
  }

  void _snack(String m) => showSnack(context, m);

  bool get _dirty => widget.editId != null
      ? !_editLoading && _sig() != _editSig
      : _buyer != null ||
          [..._kg.values, ..._price.values, _lump, _deposit, _notes].any((c) => c.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final grades = ref.watch(catalogKindProvider('harvest_grade')).value ?? const <CatalogEntry>[];
    final harvestRows = ref.watch(ledgerProvider((kind: LedgerKind.harvest, orchardId: _orchardId))).value ?? const [];
    final unsold = harvestRows.where((h) => h.status == 'CONFIRMED' && (h.saleId == null || h.saleId == widget.editId || _harvestIds.contains(h.id))).toList();
    final harvestData = [for (final h in unsold) {...decodeData(h.data), 'id': h.id}];
    if (!_prefilled && widget.harvestId != null && harvestData.isNotEmpty) {
      _prefilled = true;
      _prefillFromHarvests(harvestData);
    }
    return ValueListenableBuilder(
      valueListenable: _typed,
      builder: (_, _, child) => DiscardGuard(dirty: _dirty && !_saving, child: child!),
      child: Scaffold(
      appBar: AppBar(title: Text(widget.editId == null ? 'Phiếu bán' : 'Sửa phiếu bán nháp')),
      body: _editLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: pagePadding(context, top: 8, bottom: 24),
        children: [
          AppTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: Text(_buyer?['name'] as String? ?? 'Chọn người mua'),
            subtitle: _buyer == null ? const Text('Không bắt buộc, có thể để trống') : const Text('Người mua'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickBuyer,
          ),
          const SizedBox(height: 12),
          OrchardChipPicker(
            orchards: orchards,
            selectedId: _orchardId,
            noneLabel: 'Không gắn vườn',
            onChanged: (v) => setState(() {
              _orchardId = v;
              _harvestIds.clear();
            }),
          ),
          const SizedBox(height: 12),
          QuickDateField(label: 'Ngày bán', value: _date, onChanged: (d) => setState(() => _date = d)),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: OneLineLabel('Theo kg từng loại')),
              ButtonSegment(value: true, label: OneLineLabel('Bao vườn')),
            ],
            selected: {_lumpSum},
            onSelectionChanged: (v) => setState(() => _lumpSum = v.first),
          ),
          const SizedBox(height: 12),
          ..._harvestFields(unsold, harvestData),
          ..._priceFields(grades),
          const SizedBox(height: 8),
          ValueListenableBuilder(
            valueListenable: _typed,
            builder: (_, _, _) => _AmountRow('Tổng giá trị', _total(grades)),
          ),
          const SizedBox(height: 16),
          ..._paymentFields(grades),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            onChanged: (_) => _typed.value++,
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        children: [
          if (canConfirm(farm.role)) ...[
            OutlinedButton(onPressed: _saving || _editLoading ? null : () => _save(confirm: false), child: const Text('Lưu nháp')),
            FilledButton(onPressed: _saving || _editLoading ? null : () => _save(confirm: true), child: const Text('Lưu')),
          ] else
            FilledButton(onPressed: _saving || _editLoading ? null : () => _save(confirm: false), child: const Text('Lưu')),
        ],
      ),
      ),
    );
  }

  double _total(List<CatalogEntry> grades) => _lumpSum ? (parseVndInput(_lump.text) ?? 0) : saleTotal(_lines(grades));

  /// Các lần thu hoạch chưa bán: tích vào thì điền sẵn số kg.
  List<Widget> _harvestFields(List<LedgerRecord> unsold, List<Map<String, dynamic>> harvestData) => [
      if (unsold.isNotEmpty) ...[
        const Text('Thu hoạch', style: TextStyle(fontWeight: FontWeight.w700)),
        for (var i = 0; i < unsold.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _harvestIds.contains(unsold[i].id),
            title: Text('${formatDate(unsold[i].occurredOn)} · ${unsold[i].subtitle}'),
            subtitle: Text('${formatQty(money(unsold[i].quantity))} kg'),
            onChanged: (v) => setState(() {
              v == true ? _harvestIds.add(unsold[i].id) : _harvestIds.remove(unsold[i].id);
              if (!_lumpSum) _prefillFromHarvests(harvestData);
            }),
          ),
        const Divider(),
      ],
      ];

  List<Widget> _priceFields(List<CatalogEntry> grades) => [
      if (_lumpSum)
        TextField(
          controller: _lump,
          onChanged: (_) => _typed.value++,
          keyboardType: TextInputType.number,
          inputFormatters: const [VndInputFormatter()],
          decoration: const InputDecoration(labelText: 'Tổng giá trị trọn gói', suffixText: 'đ'),
        )
      else
        for (final g in grades)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(width: 82, child: Text(g.name)),
                Expanded(
                  child: TextField(
                    controller: _c(_kg, g.id),
                    onChanged: (_) => _typed.value++,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    // Nhãn luôn hiện để không nhập nhầm giá vào ô kg.
                    decoration: const InputDecoration(labelText: 'Số kg', isDense: true),
                  ),
                ),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('×')),
                Expanded(
                  child: TextField(
                    controller: _c(_price, g.id),
                    onChanged: (_) => _typed.value++,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [VndInputFormatter()],
                    decoration: const InputDecoration(labelText: 'Giá/kg', isDense: true),
                  ),
                ),
              ],
            ),
          ),
      ];

  List<Widget> _paymentFields(List<CatalogEntry> grades) => [
      const Text('Thanh toán', style: TextStyle(fontWeight: FontWeight.w700)),
      if (widget.editId != null)
        Text(
          _paid > 0
              ? 'Đã nhận ${formatVnd(_paid)}. Ghi thêm hoặc xóa ở màn chi tiết phiếu.'
              : 'Chưa nhận tiền. Ghi thanh toán ở màn chi tiết phiếu.',
          style: const TextStyle(color: AppColors.textSecondary),
        )
      else
      TextField(
        controller: _deposit,
        onChanged: (_) => _typed.value++,
        keyboardType: TextInputType.number,
        inputFormatters: const [VndInputFormatter()],
          decoration: const InputDecoration(labelText: 'Tiền cọc / đã nhận', suffixText: 'đ'),
      ),
      const SizedBox(height: 4),
      ValueListenableBuilder(
        valueListenable: _typed,
        builder: (_, _, _) => Text(
          'Còn phải thu: ${formatVnd(_total(grades) - _paid - (parseVndInput(_deposit.text) ?? 0))}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      ];
}

class _AmountRow extends StatelessWidget {
  const _AmountRow(this.label, this.amount);
  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.titleSmall))),
        Text(formatVnd(amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.title)),
      ]);
}
