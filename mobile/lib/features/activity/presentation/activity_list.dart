import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../shared_providers.dart';
import '../domain/activity.dart';

IconData activityIcon(String code) => switch (code) {
  'SPRAY' => Icons.water_drop_outlined,
  'FERTILIZE' => Icons.grass,
  'ROOT_TREATMENT' => Icons.healing_outlined,
  'PRUNE' => Icons.content_cut,
  'IRRIGATE' => Icons.shower_outlined,
  'WEED' => Icons.yard_outlined,
  'FLOWERING_PREPARATION' || 'FLOWER_INDUCTION' => Icons.local_florist_outlined,
  _ => Icons.event_note_outlined,
};

/// Một dòng nhật ký (WF-25).
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.entry});
  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final cost = e.totalCost ?? e.provisionalCost;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        minVerticalPadding: 12,
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Icon(activityIcon(e.typeCode), color: AppColors.primary),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(e.typeName, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (e.isDraft) const _Badge('Nháp', AppColors.warning),
            if (e.syncState != SyncState.synced)
              _Badge(
                e.syncState == SyncState.pending ? 'Chờ đồng bộ' : 'Lỗi đồng bộ',
                e.syncState == SyncState.pending ? AppColors.textSecondary : AppColors.error,
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${formatDate(e.performedOn)} · ${e.orchardNames}'),
            if (e.summary.isNotEmpty) Text(e.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
            if (cost != null && cost > 0)
              Text(
                '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}',
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700),
    ),
  );
}

/// WF-25 Nhật ký chăm sóc, lọc theo loại.
class ActivityLogScreen extends ConsumerStatefulWidget {
  const ActivityLogScreen({super.key, this.orchardId, this.title = 'Nhật ký chăm sóc'});
  final String? orchardId;
  final String title;

  @override
  ConsumerState<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends ConsumerState<ActivityLogScreen> {
  String? _type;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(activitiesProvider(widget.orchardId));
    final types = ref.watch(catalogKindProvider('activity_type')).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: const Text('Tất cả'),
                    selected: _type == null,
                    onSelected: (_) => setState(() => _type = null),
                  ),
                ),
                for (final t in types)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(t.name),
                      selected: _type == t.code,
                      onSelected: (_) => setState(() => _type = t.code),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: items.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) {
                final shown = _type == null ? list : list.where((e) => e.typeCode == _type).toList();
                if (shown.isEmpty) {
                  return const EmptyState(
                    icon: Icons.event_note_outlined,
                    title: 'Chưa có hoạt động',
                    message: 'Bấm "+ Ghi nhận" để ghi lần phun thuốc, bón phân đầu tiên.',
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [for (final e in shown) ActivityTile(entry: e)],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
