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
import '../domain/crop_cycle.dart';

/// Thẻ "Giai đoạn hiện tại" trên chi tiết vườn (WF-05, WF-06).
class CropCycleCard extends ConsumerWidget {
  const CropCycleCard({super.key, required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cycles = ref.watch(cropCyclesProvider(orchardId)).value ?? const <CropCycleInfo>[];
    final open = cycles.where((c) => c.isOpen).firstOrNull;
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    if (open == null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.event_available, color: AppColors.warning),
          title: const Text('Vườn đang chuẩn bị vào vụ'),
          subtitle: const Text('Chưa có mùa vụ đang mở'),
          trailing: manage
              ? FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => showCreateCycleDialog(context, ref, orchardId),
                  child: const Text('Tạo mùa vụ'),
                )
              : null,
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timeline, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(open.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Text('Từ ${formatDate(open.startDate)}', style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Giai đoạn hiện tại', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            Text(
              open.currentStageName ?? 'Chưa ghi giai đoạn',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            if (open.currentStageExpectedEnd != null)
              Text('Dự kiến kết thúc ${formatDate(open.currentStageExpectedEnd!)}'),
            const SizedBox(height: 8),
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
          ],
        ),
      ),
    );
  }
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
  final name = TextEditingController(text: 'Vụ ${now.year}-${now.year + 1}');
  var start = now;
  CatalogEntry? stage;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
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
    ),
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
                  labelText: 'Dự kiến kết thúc (không bắt buộc)',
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
