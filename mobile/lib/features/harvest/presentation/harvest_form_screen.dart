import 'dart:convert';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/quick_date_field.dart';
import '../../dashboard/data/dashboard_scope.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_chip_picker.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/page_width.dart';

/// Cảnh báo cách ly: hỏi server, mất mạng thì tính từ nhật ký phun thuốc và PHI sản phẩm trên máy.
final phiWarningsProvider = FutureProvider.autoDispose.family<List<PhiWarning>, ({String orchardId, String? blockId, String date})>((
  ref,
  k,
) async {
  final farm = ref.watch(currentFarmProvider);
  try {
    final res = await ref
        .watch(apiClientProvider)
        .get(
          '/farms/${farm.id}/orchards/${k.orchardId}/phi-warnings',
          query: {'date': k.date, 'block_id': ?k.blockId},
        );
    return [
      for (final w in (res['items'] as List? ?? []).cast<Map<String, dynamic>>())
        PhiWarning(
          productName: w['product_name'] as String,
          performedOn: w['performed_on'] as String,
          phiDays: (w['phi_days'] as num).toInt(),
        ),
    ];
  } on ApiException catch (e) {
    if (!e.useLocal) rethrow;
  }
  final db = ref.read(databaseProvider);
  final acts =
      await (db.select(db.activities)
            ..where(
              (t) => t.farmId.equals(farm.id) & t.status.equals('CONFIRMED') & t.orchardIds.like('%"${k.orchardId}"%'),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.performedOn)])
            ..limit(50))
          .get();
  final products = {for (final p in ref.read(productsProvider).value ?? const <ProductInfo>[]) p.id: p};
  final out = <PhiWarning>[];
  for (final a in acts) {
    final payload = jsonDecode(a.payload) as Map<String, dynamic>;
    for (final line in (payload['products'] as List? ?? const []).cast<Map>()) {
      final p = products[line['product_id']];
      if (p?.phiDays == null) continue;
      final w = PhiWarning(productName: p!.name, performedOn: a.performedOn, phiDays: p.phiDays!);
      if (w.activeOn(k.date)) out.add(w);
    }
  }
  return out;
});

/// WF-09 Ghi thu hoạch: chỉ ghi việc thu hái thực tế theo phân loại. Giá và người mua ở phiếu bán.
class HarvestFormScreen extends ConsumerStatefulWidget {
  const HarvestFormScreen({super.key, this.orchardId, this.editId});
  final String? orchardId;

  /// Sửa bản nháp thu hoạch đã lưu.
  final String? editId;

  @override
  ConsumerState<HarvestFormScreen> createState() => _HarvestFormScreenState();
}

class _HarvestFormScreenState extends ConsumerState<HarvestFormScreen> {
  late String? _orchardId = widget.orchardId;
  late bool _orchardTouched = widget.orchardId != null;
  String? _blockId;
  DateTime _date = DateTime.now();
  final _weights = <String, TextEditingController>{};
  final _notes = TextEditingController();
  bool _saving = false;

  /// Tăng khi gõ vào ô chữ: chỉ phần tổng và chốt "bỏ thông tin đang nhập" dựng lại, không phải cả form.
  final _typed = ValueNotifier(0);
  late bool _editLoading = widget.editId != null;
  String? _editSig;

  String _sig() => [
    _orchardId,
    _blockId,
    isoDate(_date),
    for (final e in _items.entries) '${e.key}:${e.value}',
    _notes.text.trim(),
  ].join('|');

  @override
  void initState() {
    super.initState();
    if (widget.editId != null) _loadEdit(widget.editId!);
  }

  /// Bản nháp trên máy giữ body đã gửi hoặc bản server trả về; hai dạng cùng tên trường.
  Future<void> _loadEdit(String id) async {
    final db = ref.read(databaseProvider);
    final row = await (db.select(db.ledgerRecords)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (!mounted) return;
    if (row == null) {
      context.pop();
      return;
    }
    final data = jsonDecode(row.data) as Map<String, dynamic>;
    setState(() {
      _orchardTouched = true;
      _orchardId = data['orchard_id'] as String? ?? row.orchardId;
      _blockId = data['block_id'] as String?;
      _date = DateTime.tryParse(row.occurredOn) ?? _date;
      for (final i in (data['items'] as List? ?? const []).cast<Map>()) {
        final kg = double.tryParse('${i['weight_kg']}') ?? 0;
        if (kg > 0) _ctrl(i['grade_id'] as String).text = formatDecimalInput('${i['weight_kg']}');
      }
      _notes.text = data['notes'] as String? ?? '';
      _editLoading = false;
      _editSig = _sig();
    });
  }

  @override
  void dispose() {
    _typed.dispose();
    for (final c in [..._weights.values, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(String gradeId) => _weights.putIfAbsent(gradeId, TextEditingController.new);

  Map<String, double> get _items => {
    for (final e in _weights.entries)
      if ((double.tryParse(parseDecimalInput(e.value.text) ?? '') ?? 0) > 0) e.key: double.parse(parseDecimalInput(e.value.text)!),
  };

  Future<void> _save({required bool confirm, bool thenSell = false}) async {
    if (_orchardId == null) {
      setState(() => _orchardError = 'Chọn vườn thu hoạch');
      return;
    }
    final items = _items;
    if (items.isEmpty) {
      setState(() => _itemsMissing = true);
      return _snack('Nhập số kg ít nhất một loại');
    }
    try {
      await ensureSeasonOpen(ref, [_orchardId!], isoDate(_date));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return;
    }
    final farm = ref.read(currentFarmProvider);
    final orchards = ref.read(orchardsProvider).value ?? const <Orchard>[];
    setState(() => _saving = true);
    final id = await ref
        .read(financeRepositoryProvider)
        .saveHarvest(
          farm.id,
          orchardId: _orchardId!,
          orchardName: orchards.where((o) => o.id == _orchardId).firstOrNull?.name ?? '',
          blockId: _blockId,
          harvestedOn: isoDate(_date),
          items: items,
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
    showSnack(
      context,
      confirm ? 'Đã lưu thu hoạch' : canConfirm(farm.role) ? 'Đã lưu nháp thu hoạch' : 'Đã lưu thu hoạch, chờ chủ vườn duyệt',
      success: true,
    );
    if (thenSell) {
      context.pushReplacement('/sales/new?orchard=$_orchardId&harvest=$id');
    } else {
      context.pop();
    }
  }

  void _snack(String m) => showSnack(context, m);

  String? _orchardError;
  bool _itemsMissing = false;

  double get _total => _items.values.fold<double>(0, (s, v) => s + v);

  bool get _dirty =>
      widget.editId != null ? !_editLoading && _sig() != _editSig : _total > 0 || _notes.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final grades = ref.watch(catalogKindProvider('harvest_grade')).value ?? const <CatalogEntry>[];
    final blocks = _orchardId == null
        ? const <OrchardBlock>[]
        : ref.watch(blocksProvider(_orchardId!)).value ?? const <OrchardBlock>[];
    final warnings = _orchardId == null
        ? null
        : ref.watch(phiWarningsProvider((orchardId: _orchardId!, blockId: _blockId, date: isoDate(_date))));
    final confirmAllowed = canConfirm(farm.role);
    // Chọn sẵn vườn: vườn đang xem trên Tổng quan, hoặc vườn duy nhất của trang trại.
    if (!_orchardTouched && _orchardId == null && orchards.isNotEmpty) {
      final scope = ref.read(dashboardScopeProvider);
      _orchardId = orchards.length == 1 ? orchards.first.id : orchards.where((o) => o.id == scope).firstOrNull?.id;
    }
    return ValueListenableBuilder(
      valueListenable: _typed,
      builder: (_, _, child) => DiscardGuard(dirty: _dirty && !_saving, child: child!),
      child: Scaffold(
      appBar: AppBar(title: Text(widget.editId == null ? 'Ghi thu hoạch' : 'Sửa bản nháp thu hoạch')),
      body: _editLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: pagePadding(context, top: 8, bottom: 24),
        children: [
          OrchardChipPicker(
            orchards: orchards,
            selectedId: _orchardId,
            errorText: _orchardError,
            onChanged: (v) => setState(() {
              _orchardError = null;
              _orchardTouched = true;
              _orchardId = v;
              _blockId = null;
            }),
          ),
          const SizedBox(height: 12),
          QuickDateField(label: 'Ngày hái', value: _date, onChanged: (d) => setState(() => _date = d)),
          // Chỉ hỏi khu vực khi vườn cũ đang chia từ hai khu; còn lại thì mặc định cả vườn, bớt một ô phải hiểu.
          if (blocks.length > 1) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              key: ValueKey(_orchardId),
              initialValue: _blockId,
              decoration: const InputDecoration(labelText: 'Hái ở khu nào'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Cả vườn')),
                for (final b in blocks) DropdownMenuItem(value: b.id, child: Text(b.name)),
              ],
              onChanged: (v) => setState(() => _blockId = v),
            ),
          ],
          const SizedBox(height: 12),
          if (warnings != null) _PhiWarnings(warnings),
          ..._gradeFields(grades),
          ValueListenableBuilder(
            valueListenable: _typed,
            builder: (_, _, _) => _TotalKg(_total, missing: _itemsMissing && _total <= 0),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            onChanged: (_) => _typed.value++,
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        footer: confirmAllowed && canSeeMoney(farm.role) && widget.editId == null
            ? TextButton.icon(
                onPressed: _saving ? null : () => _save(confirm: true, thenSell: true),
                icon: const Icon(Icons.storefront),
                label: const Text('Lưu và bán luôn'),
              )
            : null,
        // Chủ/quản lý: "Lưu" là nút chính (tính ngay), "Lưu nháp" để xem lại sau.
        // Công nhân chỉ có một nút "Lưu": bản ghi vào dạng nháp chờ chủ vườn duyệt.
        children: [
          if (confirmAllowed) ...[
            OutlinedButton(onPressed: _saving ? null : () => _save(confirm: false), child: const Text('Lưu nháp')),
            FilledButton(onPressed: _saving ? null : () => _save(confirm: true), child: const Text('Lưu')),
          ] else
            FilledButton(onPressed: _saving ? null : () => _save(confirm: false), child: const Text('Lưu')),
        ],
      ),
      ),
    );
  }

  List<Widget> _gradeFields(List<CatalogEntry> grades) => [
      const Text('Số kg theo loại', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      for (final g in grades)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(child: Text(g.name, style: const TextStyle(fontSize: AppText.titleSmall))),
              SizedBox(
                width: 130,
                child: TextField(
                  controller: _ctrl(g.id),
                  onChanged: (_) => _typed.value++,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.end,
                  decoration: const InputDecoration(hintText: '0', isDense: true),
                ),
              ),
              // Đơn vị luôn hiện (suffixText chỉ hiện khi đã bấm vào ô).
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text('kg', style: TextStyle(fontSize: AppText.titleSmall, color: AppColors.textSecondary)),
              ),
            ],
          ),
        ),
      if (grades.isEmpty)
        const Text('Chưa tải được phân loại. Hãy đồng bộ khi có mạng.'),
      ];
}

/// Cảnh báo hái khi chưa hết thời gian cách ly thuốc.
class _PhiWarnings extends StatelessWidget {
  const _PhiWarnings(this.warnings);
  final AsyncValue<List<PhiWarning>> warnings;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: warnings.when(
          loading: () => const [LinearProgressIndicator()],
          error: (_, _) => const [
            // Không kiểm tra được thì phải nói, im lặng dễ bị hiểu là đã an toàn.
            Text(
              'Chưa kiểm tra được thời gian cách ly thuốc. Xem lại nhật ký phun trước khi hái.',
              style: TextStyle(color: AppColors.warningText),
            ),
          ],
          data: (ws) => [
            for (final w in ws)
              Card(
                color: AppColors.warning.withValues(alpha: 0.12),
                child: ListTile(
                  leading: const Icon(Icons.warning_amber, color: AppColors.warning),
                  title: Text('Phun ${w.productName} ngày ${formatDate(w.performedOn)}'),
                  subtitle: Text('Cách ly ${w.phiDays} ngày, an toàn từ ${formatDate(w.safeFrom)}'),
                ),
              ),
            if (ws.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Cảnh báo dựa trên nhật ký đã ghi, không chặn việc lưu.',
                  style: AppText.muted,
                ),
              ),
          ],
        ),
      );
}

class _TotalKg extends StatelessWidget {
  const _TotalKg(this.total, {required this.missing});
  final double total;
  final bool missing;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (missing)
          const Text('Nhập số kg ít nhất một loại', style: TextStyle(color: AppColors.error, fontSize: AppText.caption)),
        const Divider(),
        Row(children: [
          const Expanded(child: Text('Tổng', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.titleSmall))),
          Text('${formatQty(total)} kg', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.titleSmall)),
        ]),
      ]);
}
