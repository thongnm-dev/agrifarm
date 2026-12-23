import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../catalog/domain/catalog.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../domain/crop_cycle.dart';
import '../../../core/widgets/controller_scope.dart';

/// Thẻ "Giai đoạn hiện tại" trên chi tiết vườn (WF-05, WF-06).
class CropCycleCard extends ConsumerWidget {
  const CropCycleCard({super.key, required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cycles = ref.watch(cropCyclesProvider(orchardId)).value ?? const <CropCycleInfo>[];
    final open = cycles.where((c) => c.isOpen).firstOrNull;
    final role = ref.watch(currentFarmProvider).role;
    final manage = canConfirm(role);
    // Chốt vụ là khóa sổ nên server chỉ cho chủ trang trại.
    final canClose = canManageFarm(role);
    void close() => context.push('/orchards/$orchardId/close-season');
    if (open == null) {
      final last = cycles.firstOrNull;
      return SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.event_available, color: AppColors.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Vườn đang chuẩn bị vào vụ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(
                  last == null ? 'Chưa có mùa vụ đang mở' : '${last.name} đã chốt ngày ${formatDate(last.endDate ?? last.startDate)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ]),
            ),
          ]),
          if (manage) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: () => showCreateCycleDialog(context, ref, orchardId), child: const Text('Tạo mùa vụ')),
          ],
        ]),
      );
    }
    final stages = ref.watch(catalogKindProvider('growth_stage')).value ?? const <CatalogEntry>[];
    final lastStage = stages.isNotEmpty && open.currentStageCode == stages.last.code;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Chu kỳ canh tác hiện tại', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              Text(open.name, style: const TextStyle(color: AppColors.textSecondary)),
              if (canClose && !lastStage)
                PopupMenuButton<VoidCallback>(
                  tooltip: 'Thêm lựa chọn',
                  onSelected: (f) => f(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: close,
                      child: const ListTile(leading: Icon(Icons.lock_outline), title: Text('Chốt mùa vụ')),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(20)),
            child: Text(
              'Giai đoạn: ${open.currentStageName ?? 'chưa ghi'}',
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryDark),
            ),
          ),
          if (stages.length > 1) ...[
            const SizedBox(height: 14),
            StageTimeline(stages: stages, currentCode: open.currentStageCode),
          ],
          const SizedBox(height: 8),
          Text(
            [
              'Từ ${formatDate(open.startDate)}',
              if (open.currentStageExpectedEnd != null) 'giai đoạn dự kiến xong ${formatDate(open.currentStageExpectedEnd!)}',
            ].join(' · '),
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          // Hai thao tác chung một hàng (xuống dòng khi chữ lớn), không để khoảng trống cao giữa thẻ.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: [
                if (canSeeMoney(ref.watch(currentFarmProvider).role))
                  TextButton.icon(
                    onPressed: () => context.push('/seasons/${open.id}'),
                    icon: const Icon(Icons.assessment_outlined),
                    label: const Text('Báo cáo vụ'),
                  ),
                if (manage)
                  TextButton.icon(
                    onPressed: () => showChangeStageDialog(context, ref, open),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Chuyển giai đoạn'),
                  ),
              ],
            ),
          ),
          // Đang ở giai đoạn cuối: việc kế tiếp là chốt vụ, đưa thành nút chính.
          if (canClose && lastStage) ...[
            const SizedBox(height: 8),
            FilledButton.icon(onPressed: close, icon: const Icon(Icons.lock_outline), label: const Text('Chốt mùa vụ')),
          ],
        ],
      ),
    );
  }
}

/// Dòng mốc giai đoạn (mockup): chấm xanh nối nhau, giai đoạn đã qua và hiện tại tô đậm.
/// Hiện tối đa 4 mốc quanh giai đoạn hiện tại để tên không bị cắt trên máy hẹp.
class StageTimeline extends StatelessWidget {
  const StageTimeline({super.key, required this.stages, required this.currentCode});
  final List<CatalogEntry> stages;
  final String? currentCode;

  @override
  Widget build(BuildContext context) {
    final cur = stages.indexWhere((s) => s.code == currentCode);
    const window = 4;
    var start = cur < 0 ? 0 : (cur - 1).clamp(0, (stages.length - window).clamp(0, stages.length));
    final shown = stages.sublist(start, (start + window).clamp(0, stages.length));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var k = 0; k < shown.length; k++)
          Expanded(
            child: Column(children: [
              Row(children: [
                Expanded(child: Container(height: 3, color: k == 0 ? Colors.transparent : _color(start + k, cur))),
                Container(
                  width: start + k == cur ? 16 : 12,
                  height: start + k == cur ? 16 : 12,
                  decoration: BoxDecoration(
                    color: start + k <= cur ? AppColors.secondary : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: start + k <= cur ? AppColors.secondary : AppColors.outline, width: 2),
                  ),
                ),
                Expanded(
                  child: Container(
                    height: 3,
                    color: k == shown.length - 1 ? Colors.transparent : _color(start + k + 1, cur),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text(
                shown[k].name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: start + k == cur ? FontWeight.w700 : FontWeight.w400,
                  color: start + k <= cur ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ]),
          ),
      ],
    );
  }

  static Color _color(int i, int cur) => i <= cur ? AppColors.secondary : AppColors.outline;
}

Future<DateTime?> _pickDate(BuildContext context, DateTime initial, {DateTime? last}) => showDatePicker(
  context: context,
  initialDate: initial,
  firstDate: DateTime(2015),
  lastDate: last ?? DateTime.now().add(const Duration(days: 365)),
  locale: const Locale('vi'),
);

Future<void> showCreateCycleDialog(BuildContext context, WidgetRef ref, String orchardId) async {
  final stages = await growthStages(ref);
  if (!context.mounted) return;
  final now = DateTime.now();
  final cycles = await loadList(ref, cropCyclesProvider(orchardId));
  if (!context.mounted) return;
  // Ngày trong vụ đã chốt không ghi được nữa nên vụ mới bắt đầu sớm nhất là hôm sau ngày kết thúc vụ trước.
  final lastEnd = cycles.map((c) => c.endDate).whereType<String>().fold<String>('', (a, b) => a.compareTo(b) > 0 ? a : b);
  final afterLast = DateTime.tryParse(lastEnd)?.add(const Duration(days: 1));
  // Vụ vừa chốt cùng năm thì gợi ý tên năm kế tiếp, tránh hai vụ trùng tên.
  var year = now.year;
  while (cycles.any((c) => c.name == 'Vụ $year-${year + 1}')) {
    year++;
  }
  final name = TextEditingController(text: 'Vụ $year-${year + 1}');
  var start = afterLast != null && afterLast.isAfter(now) ? afterLast : now;
  CatalogEntry? stage;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ControllerScope(controllers: [name], child: StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        scrollable: true,
        title: const Text('Tạo mùa vụ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Tên mùa vụ'),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final d = await _pickDate(ctx, start);
                if (d != null) setLocal(() => start = d);
              },
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Ngày bắt đầu'),
                child: Text(DateFormat('dd/MM/yyyy').format(start)),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
                  isExpanded: true,
              initialValue: stage?.id,
              decoration: const InputDecoration(labelText: 'Giai đoạn hiện tại'),
              items: [for (final s in stages) DropdownMenuItem(value: s.id, child: Text(s.name))],
              onChanged: (v) => setLocal(() => stage = stages.firstWhere((s) => s.id == v)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty),
            child: const Text('Tạo'),
          ),
        ],
      ),
    )),
  );
  if (ok != true) return;
  await ref
      .read(cropCycleRepositoryProvider)
      .createCycle(
        farmId: ref.read(currentFarmProvider).id,
        orchardId: orchardId,
        name: name.text.trim(),
        startDate: isoDate(start),
        initialStageId: stage?.id,
        initialStageName: stage?.name,
        initialStageCode: stage?.code,
      );
}

Future<void> showChangeStageDialog(BuildContext context, WidgetRef ref, CropCycleInfo cycle) async {
  final stages = await growthStages(ref);
  if (!context.mounted) return;
  final currentIdx = stages.indexWhere((s) => s.code == cycle.currentStageCode);
  CatalogEntry? stage = currentIdx >= 0 && currentIdx + 1 < stages.length ? stages[currentIdx + 1] : null;
  var started = DateTime.now();
  DateTime? expectedEnd;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        scrollable: true,
        title: const Text('Chuyển giai đoạn'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
                  isExpanded: true,
              initialValue: stage?.id,
              decoration: const InputDecoration(labelText: 'Giai đoạn mới'),
              items: [for (final s in stages) DropdownMenuItem(value: s.id, child: Text(s.name))],
              onChanged: (v) => setLocal(() => stage = stages.firstWhere((s) => s.id == v)),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final d = await _pickDate(ctx, started, last: DateTime.now());
                if (d != null) setLocal(() => started = d);
              },
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Ngày bắt đầu'),
                child: Text(DateFormat('dd/MM/yyyy').format(started)),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final d = await _pickDate(ctx, expectedEnd ?? started.add(const Duration(days: 30)));
                if (d != null) setLocal(() => expectedEnd = d);
              },
              child: InputDecorator(
                isEmpty: expectedEnd == null,
                decoration: const InputDecoration(
                  labelText: 'Dự kiến kết thúc',
                  helperText: 'Không bắt buộc',
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(expectedEnd == null ? '' : DateFormat('dd/MM/yyyy').format(expectedEnd!)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, stage != null),
            child: const Text('Lưu'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || stage == null) return;
  if (expectedEnd != null && expectedEnd!.isBefore(started)) expectedEnd = null;
  await ref
      .read(cropCycleRepositoryProvider)
      .addStage(
        farmId: ref.read(currentFarmProvider).id,
        cycleId: cycle.id,
        templateId: stage!.id,
        templateName: stage!.name,
        templateCode: stage!.code ?? '',
        startedOn: isoDate(started),
        expectedEndDate: expectedEnd == null ? null : isoDate(expectedEnd!),
      );
}
