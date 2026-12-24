import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/quick_date_field.dart';
import '../../dashboard/data/dashboard_scope.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../catalog/domain/catalog.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../../task/presentation/task_providers.dart';
import '../domain/activity.dart';
import 'product_picker.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/page_width.dart';
import '../../orchard/presentation/orchard_chip_picker.dart';

/// Ba loại hiển thị thành tab trên form (WF-07 v1.3); các loại còn lại ở "Khác".
const _tabTypes = ['SPRAY', 'FERTILIZE', 'ROOT_TREATMENT'];

/// WF-07 Ghi nhận hoạt động. Lưu trên máy, đồng bộ sau; chỉ bản xác nhận mới xuất kho.
class ActivityFormScreen extends ConsumerStatefulWidget {
  const ActivityFormScreen({super.key, this.typeCode, this.orchardId, this.taskId, this.editId});

  final String? typeCode;

  /// Sửa bản nháp đã lưu: mở form có sẵn dữ liệu cũ.
  final String? editId;
  final String? orchardId;

  /// Ghi nhận từ việc cần làm: lưu xong thì đánh dấu việc đã xong và gắn hoạt động.
  final String? taskId;

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends ConsumerState<ActivityFormScreen> {
  late String _typeCode = widget.typeCode ?? 'SPRAY';
  late final Set<String> _orchardIds = {?widget.orchardId};

  /// Khu vực đã làm trong vườn; rỗng = cả vườn. Chỉ hỏi khi chọn một vườn có từ hai khu.
  final Set<String> _blockIds = {};

  /// Người dùng đã tự chọn hoặc bỏ chọn vườn: không tự chọn sẵn nữa.
  late bool _orchardTouched = widget.orchardId != null;
  DateTime _date = DateTime.now();
  final List<ActivityProductDraft> _products = [];
  final _targetNote = TextEditingController();
  final _notes = TextEditingController();
  final _workdays = TextEditingController();
  final _rate = TextEditingController();
  bool _saving = false;

  /// Tăng khi gõ vào ô chữ: chỉ phần tổng tiền và chốt "bỏ thông tin đang nhập" dựng lại, không phải cả form.
  final _typed = ValueNotifier(0);

  /// Sửa bản nháp: dữ liệu cũ chờ danh mục sản phẩm, đơn vị tải xong mới điền vào form.
  Map<String, dynamic>? _editData;
  bool _editLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.editId != null) {
      _editLoading = true;
      _orchardTouched = true;
      final farm = ref.read(currentFarmProvider);
      ref.read(activityRepositoryProvider).editPayload(farm.id, widget.editId!).then((data) {
        if (!mounted) return;
        if (data == null) {
          showSnack(context, 'Không mở được bản nháp này. Hãy thử lại khi có mạng.', error: true);
          context.pop();
          return;
        }
        setState(() => _editData = data);
      });
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    for (final c in [_targetNote, _notes, _workdays, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  List<LaborDraft> get _labors {
    final d = double.tryParse(_workdays.text.replaceAll(',', '.'));
    final r = double.tryParse(_rate.text.replaceAll('.', '').replaceAll(',', ''));
    if (d == null || d <= 0 || r == null) return const [];
    return [LaborDraft(workdays: d, rateVnd: r)];
  }

  Future<void> _addProduct() async {
    final prefer = switch (_typeCode) {
      'SPRAY' => 'PESTICIDE',
      'FERTILIZE' => 'FERTILIZER',
      _ => null,
    };
    final p = await pickProduct(context, preferCategory: prefer);
    if (p == null || !mounted) return;
    final line = await _editLine(p);
    if (line != null) setState(() => _products.add(line));
  }

  Future<ActivityProductDraft?> _editLine(ProductInfo p) async {
    final allUnits = await loadUnits(ref);
    if (!mounted) return null;
    final units = unitsForProduct(p, allUnits);
    if (units.isEmpty) {
      _snack(unitsMissingText);
      return null;
    }
    var unit = units.firstWhere((u) => u.id == p.baseUnitId, orElse: () => units.first);
    final qty = TextEditingController();
    final water = TextEditingController();
    final dosage = TextEditingController();
    final isSpray = _typeCode == 'SPRAY';
    String? qtyError;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ControllerScope(controllers: [qty, water, dosage], child: StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(p.name),
          content: SingleChildScrollView(
            // Nhãn nổi của ô đầu tiên nhô lên trên viền, không chừa thì bị cắt khi bàn phím mở.
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                if (isSpray) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: dosage,
                    decoration: const InputDecoration(labelText: 'Nồng độ', hintText: 'Ví dụ 5 g/16 L'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: water,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Lượng nước', suffixText: 'L'),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Đang có: ${p.stockText}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              style: AppButtons.filled,
              onPressed: () {
                // Không đóng hộp thoại khi số lượng sai, tránh mất dòng sản phẩm mà không biết.
                final q = parseDecimalInput(qty.text);
                if (q == null || double.parse(q) <= 0) {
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
    final q = parseDecimalInput(qty.text);
    if (ok != true || q == null || double.parse(q) <= 0) return null;
    final quantity = double.parse(q);
    final factor = p.factorFor(unit.id, allUnits)!;
    final w = parseDecimalInput(water.text);
    return ActivityProductDraft(
      productId: p.id,
      productName: p.name,
      quantity: quantity,
      unitId: unit.id,
      unitCode: unit.code,
      baseQuantity: quantity * factor,
      baseUnitCode: p.baseUnitCode ?? unit.code,
      conversions: p.conversions,
      avgCost: p.avgCost,
      stockQty: p.stockQty,
      waterLiters: w == null ? null : double.parse(w),
      dosageNote: dosage.text.trim().isEmpty ? null : dosage.text.trim(),
      phiDays: p.phiDays,
    );
  }

  Future<void> _repeatLast() async {
    final farm = ref.read(currentFarmProvider);
    final Map<String, dynamic>? last;
    try {
      last = await ref.read(activityRepositoryProvider).lastPayload(farm.id, _typeCode);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.isNetwork ? 'Cần có mạng để lấy lần ghi trước' : e.message, error: true);
      return;
    }
    final units = await loadUnits(ref);
    final products = await loadList(ref, productsProvider);
    if (!mounted) return;
    if (last == null) {
      _snack('Chưa có lần ghi trước cùng loại');
      return;
    }
    final data = last;
    setState(() => _fill(data, products: products, units: units));
  }

  /// Điền form từ body đã gửi server (hoặc bản server trả về, cùng tên trường).
  void _fill(
    Map<String, dynamic> last, {
    required List<ProductInfo> products,
    required List<UnitInfo> units,
    bool full = false,
  }) {
    _orchardIds
      ..clear()
      ..addAll((last['targets'] as List).map((t) => (t as Map)['orchard_id'] as String));
    _blockIds
      ..clear()
      ..addAll((last['targets'] as List).map((t) => (t as Map)['block_id']).whereType<String>());
    _products.clear();
    for (final raw in (last['products'] as List).cast<Map>()) {
      final p = products.where((x) => x.id == raw['product_id']).firstOrNull;
      final u = units.where((x) => x.id == raw['unit_id']).firstOrNull;
      if (p == null || u == null) continue;
      final qty = double.parse('${raw['quantity']}');
      _products.add(
        ActivityProductDraft(
          productId: p.id,
          productName: p.name,
          quantity: qty,
          unitId: u.id,
          unitCode: u.code,
          baseQuantity: qty * (p.factorFor(u.id, units) ?? 1),
          baseUnitCode: p.baseUnitCode ?? u.code,
          conversions: p.conversions,
          avgCost: p.avgCost,
          stockQty: p.stockQty,
          waterLiters: raw['water_liters'] == null ? null : double.tryParse('${raw['water_liters']}'),
          dosageNote: raw['dosage_note'] as String?,
          phiDays: p.phiDays,
        ),
      );
    }
    final labors = (last['labors'] as List).cast<Map>();
    if (labors.isNotEmpty) {
      _workdays.text = formatDecimalInput('${labors.first['workdays']}');
      _rate.text = formatVndInput(num.tryParse('${labors.first['rate_vnd']}') ?? 0);
    }
    _targetNote.text = last['target_note'] as String? ?? '';
    if (full) {
      _typeCode = last['activity_type_code'] as String? ?? _typeCode;
      _date = DateTime.tryParse(last['performed_on'] as String? ?? '') ?? _date;
      _notes.text = last['notes'] as String? ?? '';
    }
  }

  Future<void> _save({required bool confirm}) async {
    final types = ref.read(catalogKindProvider('activity_type')).value ?? const <CatalogEntry>[];
    final type = types.where((t) => t.code == _typeCode).firstOrNull;
    final orchards = ref.read(orchardsProvider).value ?? const <Orchard>[];
    if (type == null) {
      _snack('Chưa tải được danh mục loại hoạt động. Hãy kéo để đồng bộ khi có mạng.');
      return;
    }
    if (_orchardIds.isEmpty) {
      setState(() => _orchardMissing = true);
      _snack('Chọn ít nhất một vườn');
      return;
    }
    try {
      await ensureSeasonOpen(ref, _orchardIds, isoDate(_date));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return;
    }
    final stages = await growthStages(ref);
    final cycle = ref.read(openCyclesProvider).value?[_orchardIds.first];
    final stage = stages.where((s) => s.code == cycle?.currentStageCode).firstOrNull;
    final blocks = _orchardIds.length == 1
        ? (await loadList(ref, blocksProvider(_orchardIds.first))).where((b) => _blockIds.contains(b.id))
        : const <OrchardBlock>[];
    if (!mounted) return;
    setState(() => _saving = true);
    final farm = ref.read(currentFarmProvider);
    final repo = ref.read(activityRepositoryProvider);
    final d = ActivityDraft(
            activityTypeId: type.id,
            activityTypeCode: type.code!,
            activityTypeName: type.name,
            performedOn: isoDate(_date),
            orchardIds: _orchardIds.toList(),
            orchardNames: [for (final id in _orchardIds) orchards.where((o) => o.id == id).firstOrNull?.name ?? ''],
            products: List.of(_products),
            labors: _labors,
            targetNote: _targetNote.text.trim().isEmpty ? null : _targetNote.text.trim(),
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            growthStageId: stage?.id,
            blocks: [for (final b in blocks) (id: b.id, name: b.name)],
          );
    if (widget.editId != null) {
      await repo.update(farm.id, widget.editId!, d, confirm: confirm);
      if (!mounted) return;
      showSnack(context, confirm ? 'Đã lưu và xác nhận' : 'Đã lưu thay đổi', success: true);
      context.pop();
      return;
    }
    final activityId = await repo.save(farm.id, d, confirm: confirm);
    final task = widget.taskId == null ? null : await ref.read(taskRepositoryProvider).watchOne(widget.taskId!).first;
    if (task != null && task.isOpen) await ref.read(taskRepositoryProvider).complete(task, activityId: activityId);
    if (!mounted) return;
    showSnack(
      context,
      [
        confirm
            ? 'Đã lưu ${type.name.toLowerCase()}'
            : canConfirm(farm.role) ? 'Đã lưu nháp' : 'Đã lưu, chờ chủ vườn duyệt',
        if (task != null && task.isOpen) 'việc đã xong',
      ].join(', '),
      success: true,
    );
    context.pop();
  }

  void _snack(String m) => showSnack(context, m);

  bool _orchardMissing = false;

  /// Dấu nội dung form, để biết đã sửa gì so với bản nháp lúc mở (hỏi trước khi bỏ thay đổi).
  String? _editSig;
  String _sig() => [
    _typeCode,
    isoDate(_date),
    (_orchardIds.toList()..sort()).join(','),
    (_blockIds.toList()..sort()).join(','),
    for (final p in _products) '${p.productId}:${p.quantity}:${p.unitId}:${p.dosageNote}:${p.waterLiters}',
    for (final c in [_targetNote, _notes, _workdays, _rate]) c.text.trim(),
  ].join('|');

  bool get _dirty => widget.editId != null
      ? !_editLoading && _sig() != _editSig
      : _products.isNotEmpty || [_targetNote, _notes, _workdays, _rate].any((c) => c.text.trim().isNotEmpty);

  /// Bản tạm chỉ để tính tổng tiền và thời gian cách ly.
  ActivityDraft get _draft => ActivityDraft(
        activityTypeId: '',
        activityTypeCode: _typeCode,
        activityTypeName: '',
        performedOn: '',
        orchardIds: const [],
        orchardNames: const [],
        products: _products,
        labors: _labors,
      );

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(catalogKindProvider('activity_type')).value ?? const <CatalogEntry>[];
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final cycles = ref.watch(openCyclesProvider).value ?? const {};
    // Chọn sẵn vườn: vườn đang xem trên Tổng quan, hoặc vườn duy nhất của trang trại.
    if (!_orchardTouched && _orchardIds.isEmpty && orchards.isNotEmpty) {
      final scope = ref.read(dashboardScopeProvider);
      final pick = orchards.length == 1 ? orchards.first.id : orchards.where((o) => o.id == scope).firstOrNull?.id;
      if (pick != null) _orchardIds.add(pick);
    }
    final edit = _editData;
    final editProducts = edit == null ? null : ref.watch(productsProvider).value;
    final editUnits = edit == null ? null : ref.watch(unitsProvider).value;
    if (edit != null && editProducts != null && editUnits != null) {
      _editData = null;
      _fill(edit, products: editProducts, units: editUnits, full: true);
      _editLoading = false;
      _editSig = _sig();
    }
    final firstCycle = _orchardIds.isEmpty ? null : cycles[_orchardIds.first];
    final phiDays = _draft.phiDays;
    final showTarget = _typeCode == 'SPRAY' || _typeCode == 'ROOT_TREATMENT';

    final manage = canConfirm(ref.watch(currentFarmProvider).role);

    return ValueListenableBuilder(
      valueListenable: _typed,
      builder: (_, _, child) => DiscardGuard(dirty: _dirty && !_saving, child: child!),
      child: Scaffold(
      appBar: AppBar(
        title: Text(widget.editId == null ? 'Ghi hoạt động' : 'Sửa bản nháp'),
      ),
      body: _editLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: pagePadding(context, top: 8, bottom: 24),
        children: [
          _TypeBar(types: types, selected: _typeCode, onSelected: (c) => setState(() => _typeCode = c)),
          // Nút điền lại lần ghi trước đặt ngay trong form (trước đây là chữ nhỏ trên thanh tiêu đề, ít người thấy):
          // phun thuốc, bón phân thường lặp lại cùng thuốc, cùng liều.
          if (widget.editId == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _repeatLast,
              icon: const Icon(Icons.replay),
              label: Text('Điền giống lần ${(types.where((t) => t.code == _typeCode).firstOrNull?.name ?? 'ghi').toLowerCase()} trước'),
            ),
          ),
          const SizedBox(height: 4),
          const _Label('Vườn'),
          ..._orchardFields(orchards),
          const SizedBox(height: 12),
          QuickDateField(label: 'Ngày làm', value: _date, onChanged: (d) => setState(() => _date = d)),
          if (_orchardIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              firstCycle == null
                  ? 'Vườn chưa có mùa vụ đang mở (đang chuẩn bị)'
                  : '${firstCycle.name} · Giai đoạn: ${firstCycle.currentStageName ?? 'chưa ghi'}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 20),
          ..._productFields(),
          const SizedBox(height: 16),
          if (showTarget) ...[
            TextField(
              controller: _targetNote,
              onChanged: (_) => _typed.value++,
              decoration: const InputDecoration(labelText: 'Trị sâu bệnh gì', hintText: 'Ví dụ: nấm hồng, rầy xanh'),
            ),
            const SizedBox(height: 8),
          ],
          if (phiDays != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Thời gian cách ly: $phiDays ngày (theo thông tin thuốc)'),
            ),
          ..._laborFields(),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            onChanged: (_) => _typed.value++,
            minLines: 2,
            maxLines: 5,
            // Chừa chỗ cho thanh nút Lưu nằm trên bàn phím, để dòng đang gõ không bị che.
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 160),
            decoration: const InputDecoration(labelText: 'Ghi chú', alignLabelWithHint: true),
          ),
          ValueListenableBuilder(
            valueListenable: _typed,
            builder: (_, _, _) => _CostTotal(_draft.provisionalCost),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        // Chủ/quản lý: "Lưu" là nút chính (xuất kho, tính chi phí ngay), "Lưu nháp" để xem lại sau.
        // Công nhân chỉ có một nút "Lưu": bản ghi vào dạng nháp chờ chủ vườn duyệt (ADR mục 5).
        children: [
          if (manage) ...[
            OutlinedButton(onPressed: _saving ? null : () => _save(confirm: false), child: const Text('Lưu nháp')),
            FilledButton(onPressed: _saving ? null : () => _save(confirm: true), child: const Text('Lưu')),
          ] else
            FilledButton(onPressed: _saving ? null : () => _save(confirm: false), child: const Text('Lưu')),
        ],
      ),
      ),
    );
  }

  /// Chọn vườn (một hoặc nhiều) và khu vực, nếu vườn cũ đang chia khu.
  List<Widget> _orchardFields(List<Orchard> orchards) => [
      if (orchards.isEmpty) const NeedOrchardCard() else
      ChipScrollRow(
        children: [
          for (final o in orchards)
            FilterChip(
              label: Text(o.name),
              selected: _orchardIds.contains(o.id),
              onSelected: (v) => setState(() {
                _orchardTouched = true;
                _orchardMissing = false;
                v ? _orchardIds.add(o.id) : _orchardIds.remove(o.id);
                _blockIds.clear();
              }),
            ),
        ],
      ),
      if (_orchardMissing && _orchardIds.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('Chọn ít nhất một vườn', style: TextStyle(color: AppColors.error, fontSize: AppText.caption)),
        ),
      if (_orchardIds.length > 1)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'Số lượng và chi phí được chia theo diện tích các vườn.',
            style: AppText.muted,
          ),
        ),
      if (_orchardIds.length == 1)
        _BlockChips(
          orchardId: _orchardIds.first,
          selected: _blockIds,
          onChanged: (ids) => setState(() => _blockIds
            ..clear()
            ..addAll(ids)),
        ),
      ];

  List<Widget> _productFields() => [
      Row(
        children: [
          const Expanded(child: _Label('Thuốc, phân đã dùng')),
          TextButton.icon(onPressed: _addProduct, icon: const Icon(Icons.add), label: const Text('Thêm')),
        ],
      ),
      for (var i = 0; i < _products.length; i++)
        _ProductLineTile(line: _products[i], onRemove: () => setState(() => _products.removeAt(i))),
      if (_products.isEmpty)
        const Text(
          'Bấm "Thêm" để chọn thuốc, phân lấy từ kho. Không dùng gì thì bỏ qua.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ];

  List<Widget> _laborFields() => [
      const _Label('Thuê người làm (nếu có)'),
      Row(
        children: [
          Expanded(
            flex: 2,
            child: TextField(
              controller: _workdays,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Số công', hintText: 'Ví dụ: 2'),
              onChanged: (_) => _typed.value++,
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('×')),
          Expanded(
            flex: 3,
            child: TextField(
              controller: _rate,
              keyboardType: TextInputType.number,
              inputFormatters: const [VndInputFormatter()],
              decoration: const InputDecoration(labelText: 'Tiền 1 công', suffixText: 'đ'),
              onChanged: (_) => _typed.value++,
            ),
          ),
        ],
      ),
      ];
}

/// Thanh chọn loại việc dạng tab như mockup: ba việc hay làm nhất, việc khác trong nút "Khác".
class _TypeBar extends StatelessWidget {
  const _TypeBar({required this.types, required this.selected, required this.onSelected});
  final List<CatalogEntry> types;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final others = types.where((t) => !_tabTypes.contains(t.code)).toList();
    return Row(children: [
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            for (final t in types.where((t) => _tabTypes.contains(t.code)))
              Expanded(
                child: Semantics(
                  container: true,
                  button: true,
                  inMutuallyExclusiveGroup: true,
                  selected: selected == t.code,
                  child: Material(
                  color: selected == t.code ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => onSelected(t.code!),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          t.name,
                          maxLines: 1,
                          style: TextStyle(
                            fontWeight: selected == t.code ? FontWeight.w700 : FontWeight.w500,
                            color: selected == t.code ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                )),
              ),
          ]),
        ),
      ),
      if (others.isNotEmpty) ...[
        const SizedBox(width: 8),
        PopupMenuButton<String>(
          tooltip: 'Việc khác',
          onSelected: onSelected,
          itemBuilder: (_) => [for (final t in others) PopupMenuItem(value: t.code, child: Text(t.name))],
          // Chưa chọn việc khác: chỉ là nút "⋯" gọn để ba tab chính đủ chỗ cho chữ.
          child: Container(
            height: 48,
            constraints: const BoxConstraints(minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: others.any((t) => t.code == selected) ? AppColors.primary : AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(24),
            ),
            child: others.any((t) => t.code == selected)
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(
                      others.firstWhere((t) => t.code == selected).name,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                    const Icon(Icons.arrow_drop_down, color: Colors.white),
                  ])
                : const Icon(Icons.more_horiz, color: AppColors.textPrimary),
          ),
        ),
      ],
    ]);
  }
}

/// Tổng tạm tính. Chưa dùng thuốc phân, chưa thuê người thì ẩn: "0đ (tạm tính)" gây khó hiểu.
class _CostTotal extends StatelessWidget {
  const _CostTotal(this.amount);
  final double amount;

  @override
  Widget build(BuildContext context) {
    if (amount <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tổng chi phí', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('Tạm tính theo giá kho', style: AppText.muted),
            ]),
          ),
          Text(
            formatVnd(amount),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppText.headline),
          ),
        ]),
      ),
    );
  }
}

/// Hàng chip "Cả vườn / Khu 1 / Khu 2": làm một khu thì chi phí và cảnh báo cách ly chỉ tính cho khu đó.
class _BlockChips extends ConsumerWidget {
  const _BlockChips({required this.orchardId, required this.selected, required this.onChanged});
  final String orchardId;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks = ref.watch(blocksProvider(orchardId)).value ?? const <OrchardBlock>[];
    if (blocks.length < 2) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      const _Label('Khu vực'),
      ChipScrollRow(children: [
        FilterChip(label: const Text('Cả vườn'), selected: selected.isEmpty, onSelected: (_) => onChanged(const {})),
        for (final b in blocks)
          FilterChip(
            label: Text(b.name),
            selected: selected.contains(b.id),
            onSelected: (v) => onChanged(v ? {...selected, b.id} : ({...selected}..remove(b.id))),
          ),
      ]),
    ]);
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

class _ProductLineTile extends StatelessWidget {
  const _ProductLineTile({required this.line, required this.onRemove});
  final ActivityProductDraft line;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = line;
    final negative = l.stockAfter < 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.productName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    [
                      '${formatQty(l.quantity)} ${unitLabel(l.unitCode)}',
                      if (l.unitCode != l.baseUnitCode) '= ${formatQty(l.baseQuantity)} ${unitLabel(l.baseUnitCode)}',
                      if (l.avgCost > 0) '${formatVnd(l.avgCost)}/${unitLabel(l.baseUnitCode)} (giá TB trong kho)',
                    ].join(' · '),
                  ),
                  if (l.dosageNote != null || l.waterLiters != null)
                    Text(
                      [
                        if (l.dosageNote != null) 'Nồng độ ${l.dosageNote}',
                        if (l.waterLiters != null) '${formatQty(l.waterLiters!)} L nước',
                      ].join(' · '),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  Text(
                    negative
                        ? 'Kho chỉ còn ${l.stockLabel(l.stockQty)}: tồn sẽ âm'
                        : 'Còn sau khi dùng: ${l.stockLabel(l.stockAfter)}',
                    style: TextStyle(color: negative ? AppColors.warningText : AppColors.textSecondary, fontSize: AppText.caption),
                  ),
                ],
              ),
            ),
            Text(formatVnd(l.provisionalCost), style: const TextStyle(fontWeight: FontWeight.w600)),
            IconButton(tooltip: 'Xóa', onPressed: onRemove, icon: const Icon(Icons.delete_outline)),
          ],
        ),
      ),
    );
  }
}
