import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/irrigation_repository.dart';
import '../domain/iot.dart';
import '../domain/irrigation.dart';
import 'irrigation_widgets.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/form_widgets.dart';

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Color ruleStateColor(String state) => switch (state) {
  'ACTIVE' => AppColors.successText,
  'PAUSED' || 'NO_SENSOR' || 'PENDING' => AppColors.warningText,
  _ => AppColors.textSecondary,
};

/// Chip nhỏ "Tự động: …" trên dòng vùng tưới.
class RuleChip extends StatelessWidget {
  const RuleChip({super.key, required this.rule});
  final RuleSummary rule;

  @override
  Widget build(BuildContext context) {
    final color = ruleStateColor(rule.state);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Text('Tự động: ${ruleStateLabel(rule.state).toLowerCase()}',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    );
  }
}

/// Bật lại luật đã bị hệ thống tạm dừng (chủ động, ADR-009 quy tắc 1).
Future<bool> resumeRuleFlow(BuildContext context, WidgetRef ref, String zoneId, {String? detail}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Bật lại tưới tự động?'),
      content: Text([
        ?detail,
        'Bộ điều khiển sẽ tự bật tưới khi độ ẩm xuống dưới ngưỡng, trong khung giờ đã đặt.',
      ].join('\n\n')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Bật lại'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final farm = ref.read(currentFarmProvider);
  try {
    await ref.read(irrigationRepositoryProvider).resumeRule(farm.id, zoneId);
    ref.invalidate(ruleProvider(zoneId));
    ref.invalidate(zonesProvider);
    ref.invalidate(zoneDetailProvider(zoneId));
    if (context.mounted) _snack(context, 'Đã bật lại tưới tự động.');
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, irrigationError(e));
    return false;
  }
}

/// Thẻ "Tưới tự động" trên màn chi tiết vùng.
class ZoneRuleCard extends ConsumerWidget {
  const ZoneRuleCard({super.key, required this.zone, required this.canControl});
  final IrrigationZone zone;
  final bool canControl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = zone.rule;
    final state = r?.state ?? 'NONE';
    final summary = r == null || r.startBelow == null
        ? 'Bộ điều khiển tự bật tưới khi độ ẩm đất xuống dưới ngưỡng bạn đặt.'
        : 'Tưới khi độ ẩm dưới ${formatSensorNumber(r.startBelow!)}%, dừng khi trên ${formatSensorNumber(r.stopAbove!)}%.';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Tưới tự động', style: TextStyle(fontWeight: FontWeight.w700))),
            Text(ruleStateLabel(state), style: TextStyle(color: ruleStateColor(state), fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          Text(summary, style: const TextStyle(color: AppColors.textSecondary)),
          if (r?.pausedDetail != null && r!.paused) ...[
            const SizedBox(height: 8),
            Text(r.pausedDetail!, style: const TextStyle(color: AppColors.warningText)),
          ],
          if (state == 'PENDING') ...[
            const SizedBox(height: 8),
            const Text('Luật chỉ chạy khi bộ điều khiển xác nhận đã nhận cấu hình mới.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
          if (canControl) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => context.push('/iot/zones/${zone.id}/rule'),
                  child: Text(r == null ? 'Cài đặt' : 'Sửa luật'),
                ),
              ),
              if (r != null && r.paused) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => resumeRuleFlow(context, ref, zone.id, detail: r.pausedDetail),
                    child: const Text('Bật lại'),
                  ),
                ),
              ],
            ]),
          ],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Màn cài đặt luật tưới
// ---------------------------------------------------------------------------

class RuleScreen extends ConsumerWidget {
  const RuleScreen({super.key, required this.zoneId, this.zoneName});
  final String zoneId;
  final String? zoneName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ruleProvider(zoneId));
    return Scaffold(
      appBar: AppBar(title: Text(zoneName == null ? 'Tưới tự động' : 'Tưới tự động · $zoneName')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'luật tưới', error: e, onRetry: () => ref.refresh(ruleProvider(zoneId).future)),
        data: (v) => RuleForm(zoneId: zoneId, view: v),
      ),
    );
  }
}

class RuleForm extends ConsumerStatefulWidget {
  const RuleForm({super.key, required this.zoneId, required this.view});
  final String zoneId;
  final RuleView view;

  @override
  ConsumerState<RuleForm> createState() => _RuleFormState();
}

class _RuleFormState extends ConsumerState<RuleForm> {
  late bool _enabled;
  late final TextEditingController _start;
  late final TextEditingController _stop;
  late final TextEditingController _run;
  late final TextEditingController _gap;
  late final TextEditingController _noRise;
  late List<RuleWindow> _windows;
  late Set<String> _stages;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final r = widget.view.rule;
    final maxRunMin = widget.view.maxRunSec ~/ 60;
    // Không gợi ý ngưỡng độ ẩm (ADR-009 quy tắc 1): ô ngưỡng để trống khi chưa có luật.
    _enabled = r?.enabled ?? true;
    _start = TextEditingController(text: r == null ? '' : formatSensorNumber(r.startBelow));
    _stop = TextEditingController(text: r == null ? '' : formatSensorNumber(r.stopAbove));
    _run = TextEditingController(text: '${r == null ? (maxRunMin < 10 ? maxRunMin : 10) : r.runSec ~/ 60}');
    _gap = TextEditingController(text: '${(r?.minGapSec ?? 3600) ~/ 60}');
    _noRise = TextEditingController(text: '${(r?.noRiseSec ?? 1200) ~/ 60}');
    _windows = [...?r?.windows];
    _stages = {...(r?.allowedStages ?? widget.view.defaultStages)};
  }

  @override
  void dispose() {
    for (final c in [_start, _stop, _run, _gap, _noRise]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addWindow() async {
    final from = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 5, minute: 0), helpText: 'Từ');
    if (from == null || !mounted) return;
    final to = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0), helpText: 'Đến');
    if (to == null) return;
    String f(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (f(from) == f(to)) {
      if (mounted) _snack(context, 'Giờ bắt đầu và kết thúc phải khác nhau');
      return;
    }
    setState(() => _windows = [..._windows, RuleWindow(f(from), f(to))]);
  }

  Future<void> _save() async {
    final farm = ref.read(currentFarmProvider);
    setState(() => _saving = true);
    try {
      await ref.read(irrigationRepositoryProvider).saveRule(
            farm.id,
            widget.zoneId,
            enabled: _enabled,
            startBelow: _start.text.trim().replaceAll(',', '.'),
            stopAbove: _stop.text.trim().replaceAll(',', '.'),
            runMin: int.tryParse(_run.text.trim()) ?? 0,
            minGapMin: int.tryParse(_gap.text.trim()) ?? 60,
            noRiseMin: int.tryParse(_noRise.text.trim()) ?? 20,
            windows: _windows,
            allowedStages: [
              for (final s in widget.view.stages)
                if (_stages.contains(s.code)) s.code,
            ],
          );
      ref.invalidate(ruleProvider(widget.zoneId));
      ref.invalidate(zonesProvider);
      ref.invalidate(zoneDetailProvider(widget.zoneId));
      if (mounted) {
        _snack(context, 'Đã lưu. Luật chạy khi bộ điều khiển xác nhận cấu hình mới.');
        context.pop();
      }
    } catch (e) {
      if (mounted) _snack(context, irrigationError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final r = v.rule;
    final current = v.currentStages.map((s) => s.name).join(', ');
    return ScrollWithActionBar(
      action: FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu')),
      child: ListView(padding: pagePadding(context, top: 8, bottom: 32), children: [
      if (r != null)
        Card(
          color: ruleStateColor(v.state).withValues(alpha: 0.10),
          child: ListTile(
            title: Text(ruleStateLabel(v.state), style: TextStyle(color: ruleStateColor(v.state), fontWeight: FontWeight.w700)),
            subtitle: r.pausedDetail != null && v.state == 'PAUSED'
                ? Text(
                    '${r.pausedDetail}${r.pausedAt == null ? '' : '\nTừ ${DateFormat('HH:mm dd/MM').format(r.pausedAt!)}'}')
                : null,
            trailing: v.state == 'PAUSED'
                ? TextButton(
                    onPressed: () => resumeRuleFlow(context, ref, widget.zoneId, detail: r.pausedDetail),
                    child: const Text('Bật lại'),
                  )
                : null,
          ),
        ),
      if (v.usableSensors == 0)
        const Card(
          child: ListTile(
            leading: Icon(Icons.sensors_off, color: AppColors.warning),
            title: Text('Vùng chưa có cảm biến độ ẩm đã hiệu chuẩn trên cùng bộ điều khiển với van. '
                'Gán và hiệu chuẩn cảm biến trước khi bật tưới tự động.'),
          ),
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _enabled,
        onChanged: (x) => setState(() => _enabled = x),
        title: const Text('Bật tưới tự động'),
        subtitle: const Text('Chỉ chạy khi công tắc tủ điện ở Tự động'),
      ),
      const SizedBox(height: 8),
      const Text('Ngưỡng độ ẩm đất (VWC %) do bạn đặt theo kinh nghiệm của vườn.',
          style: TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _start,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Bắt đầu dưới', suffixText: '%', helperText: 'Đất khô hơn thì tưới'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: _stop,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Dừng khi trên', suffixText: '%', helperText: 'Đủ ẩm thì tắt'),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      TextField(
        controller: _run,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Mỗi lần tưới tối đa (phút)',
          helperText: 'Không quá ${v.maxRunSec ~/ 60} phút (giới hạn của vùng)',
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _gap,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Nghỉ giữa hai lần tưới (phút)'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _noRise,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Báo lỗi nếu độ ẩm không tăng sau (phút)',
          helperText: 'Dừng tưới và báo: cảm biến hỏng, van kẹt hoặc vỡ ống',
          helperMaxLines: 2,
        ),
      ),
      const SizedBox(height: 16),
      const Text('Khung giờ được tưới', style: TextStyle(fontWeight: FontWeight.w700)),
      ChipScrollRow(children: [
        if (_windows.isEmpty) const Chip(label: Text('Cả ngày')),
        for (final w in _windows)
          InputChip(label: Text(w.label), onDeleted: () => setState(() => _windows = [..._windows]..remove(w))),
        if (_windows.length < 4)
          ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Thêm khung giờ'), onPressed: _addWindow),
      ]),
      const SizedBox(height: 16),
      const Text('Giai đoạn được tưới tự động', style: TextStyle(fontWeight: FontWeight.w700)),
      if (current.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Hiện tại: $current', style: const TextStyle(color: AppColors.textSecondary)),
        ),
      ChipScrollRow(children: [
        for (final s in v.stages)
          FilterChip(
            label: Text(s.name),
            selected: _stages.contains(s.code),
            onSelected: (on) => setState(() => on ? _stages.add(s.code) : _stages.remove(s.code)),
          ),
      ]),
      if (_stages.any(waterStressStages.contains))
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Bạn đã cho phép tưới tự động trong giai đoạn chuẩn bị làm bông hoặc kích thích ra hoa, '
            'là lúc vườn thường được xiết nước.',
            style: TextStyle(color: AppColors.warningText),
          ),
        )
      else
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Khi vườn chuyển sang giai đoạn không được chọn, tưới tự động tạm dừng và chờ bạn bật lại.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
    ]));
  }
}

// ---------------------------------------------------------------------------
// Nhật ký tưới
// ---------------------------------------------------------------------------

class IrrigationLogScreen extends ConsumerWidget {
  const IrrigationLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(iotLiveProvider);
    final async = ref.watch(irrigationLogProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Nhật ký tưới')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'nhật ký tưới', error: e, onRetry: () => ref.refresh(irrigationLogProvider.future)),
        data: (c) {
          if (c == null) return LoadError(what: 'nhật ký tưới', error: null, onRetry: () => ref.refresh(irrigationLogProvider.future));
          final runs = c.value;
          if (runs.isEmpty) {
            return const EmptyState(
              icon: Icons.water_drop_outlined,
              title: 'Chưa có lần tưới nào',
              message: 'Mỗi lần tưới bằng tay hoặc tự động sẽ được ghi lại ở đây kèm thời lượng và lý do dừng.',
            );
          }
          final byDay = <String, List<IrrigationRun>>{};
          for (final r in runs) {
            byDay.putIfAbsent(DateFormat('dd/MM/yyyy').format(r.startedAt), () => []).add(r);
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(irrigationLogProvider.future),
            child: ListView(padding: pagePadding(context, top: 8, bottom: 32), children: [
              if (c.stale)
                Text('Mất mạng: dữ liệu tải lúc ${DateFormat('HH:mm dd/MM').format(c.fetchedAt)}.',
                    style: const TextStyle(color: AppColors.warningText)),
              for (final e in byDay.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                  child: Text(
                    '${e.key} · ${formatDuration(e.value.fold(0, (s, r) => s + (r.actualSec ?? 0)))}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                  ),
                ),
                Card(
                  child: Column(children: [
                    for (final r in e.value) RunTile(run: r, showZone: true),
                  ]),
                ),
              ],
            ]),
          );
        },
      ),
    );
  }
}
