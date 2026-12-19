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
import '../../dashboard/presentation/dashboard_screen.dart' show dashboardScopeProvider;
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';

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
    if (!e.isNetwork) rethrow;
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
  const HarvestFormScreen({super.key, this.orchardId});
  final String? orchardId;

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

  @override
  void dispose() {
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
    if (items.isEmpty) return _snack('Nhập sản lượng ít nhất một loại');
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
        );
    if (!mounted) return;
    _snack(confirm ? 'Đã lưu và xác nhận thu hoạch' : 'Đã lưu nháp');
    if (thenSell) {
      context.pushReplacement('/sales/new?orchard=$_orchardId&harvest=$id');
    } else {
      context.pop();
    }
  }

  void _snack(String m) => showSnack(context, m);

  String? _orchardError;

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
    final total = _items.values.fold<double>(0, (s, v) => s + v);
    final confirmAllowed = canConfirm(farm.role);
    // Chọn sẵn vườn: vườn đang xem trên Tổng quan, hoặc vườn duy nhất của trang trại.
    if (!_orchardTouched && _orchardId == null && orchards.isNotEmpty) {
      final scope = ref.read(dashboardScopeProvider);
      _orchardId = orchards.length == 1 ? orchards.first.id : orchards.where((o) => o.id == scope).firstOrNull?.id;
    }
    final dirty = total > 0 || _notes.text.trim().isNotEmpty;

    return DiscardGuard(
      dirty: dirty && !_saving,
      child: Scaffold(
      appBar: AppBar(title: const Text('Ghi thu hoạch')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          DropdownButtonFormField<String>(
                  isExpanded: true,
            key: ValueKey('orchard-$_orchardId'),
            initialValue: _orchardId,
            decoration: InputDecoration(labelText: 'Vườn', errorText: _orchardError),
            items: [for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name))],
            onChanged: (v) => setState(() {
              _orchardError = null;
              _orchardTouched = true;
              _orchardId = v;
              _blockId = null;
            }),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Ngày thu hoạch'),
                    child: Text(formatDate(isoDate(_date))),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  key: ValueKey(_orchardId),
                  initialValue: _blockId,
                  decoration: const InputDecoration(labelText: 'Khu vực'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Cả vườn')),
                    for (final b in blocks) DropdownMenuItem(value: b.id, child: Text(b.name)),
                  ],
                  onChanged: (v) => setState(() => _blockId = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (warnings != null)
            ...warnings.when(
              loading: () => const [LinearProgressIndicator()],
              error: (_, _) => const [],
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
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ),
              ],
            ),
          const Text('PHÂN LOẠI', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          for (final g in grades)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(child: Text(g.name, style: const TextStyle(fontSize: 16))),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _ctrl(g.id),
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.end,
                      decoration: const InputDecoration(hintText: '0', isDense: true),
                    ),
                  ),
                  // Đơn vị luôn hiện (suffixText chỉ hiện khi đã bấm vào ô).
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Text('kg', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                  ),
                ],
              ),
            ),
          if (grades.isEmpty)
            const Text('Chưa tải được phân loại. Hãy đồng bộ khi có mạng.'),
          const Divider(),
          Row(
            children: [
              const Expanded(child: Text('Tổng', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              Text('${formatQty(total)} kg', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        footer: confirmAllowed && canSeeMoney(farm.role)
            ? TextButton.icon(
                onPressed: _saving ? null : () => _save(confirm: true, thenSell: true),
                icon: const Icon(Icons.storefront),
                label: const Text('Xác nhận và tạo phiếu bán'),
              )
            : null,
        children: [
          OutlinedButton(
            onPressed: _saving ? null : () => _save(confirm: false),
            child: const Text('Lưu nháp'),
          ),
          if (confirmAllowed)
            FilledButton(
              onPressed: _saving ? null : () => _save(confirm: true),
              child: const Text('Xác nhận'),
            ),
        ],
      ),
      ),
    );
  }
}
