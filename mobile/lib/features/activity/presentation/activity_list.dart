import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../guest/presentation/guest_providers.dart';
import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/record_sheet.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../domain/activity.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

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

/// Màu biểu tượng theo loại hoạt động (mockup Nhật ký chăm sóc).
Color activityColor(String code) => switch (code) {
  'SPRAY' => const Color(0xFF2E9E5B),
  'FERTILIZE' => const Color(0xFF6A9E1F),
  'ROOT_TREATMENT' => const Color(0xFF8D6E63),
  'PRUNE' => const Color(0xFF1E7A2E),
  'IRRIGATE' => const Color(0xFF3D8BD9),
  'FLOWERING_PREPARATION' || 'FLOWER_INDUCTION' => const Color(0xFFD9728A),
  _ => AppColors.primary,
};

/// Một dòng nhật ký dạng dòng thời gian (mockup M1-4): biểu tượng màu trên đường dọc bên trái,
/// tên việc, ngày · vườn, vật tư đã dùng, số tiền canh phải. Chạm để xem / xác nhận / hủy.
class ActivityTimelineRow extends ConsumerWidget {
  const ActivityTimelineRow({super.key, required this.entry, this.showOrchard = true, this.first = false, this.last = false});
  final ActivityEntry entry;
  final bool showOrchard;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final cost = e.totalCost ?? e.provisionalCost;
    final color = activityColor(e.typeCode);
    const line = Color(0xFFDCE8D9);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showActivitySheet(context, ref, e),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 40,
            child: Column(children: [
              Container(width: 2, height: 12, color: first ? Colors.transparent : line),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(activityIcon(e.typeCode), color: color, size: 20),
              ),
              Expanded(child: Container(width: 2, color: last ? Colors.transparent : line)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(e.typeName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  if (e.isDraft) const _Badge('Nháp', AppColors.warningText),
                  if (e.syncState != SyncState.synced && !ref.watch(isGuestProvider))
                    _Badge(
                      e.syncState == SyncState.pending ? 'Chờ đồng bộ' : 'Lỗi đồng bộ',
                      e.syncState == SyncState.pending ? AppColors.textSecondary : AppColors.error,
                    ),
                ]),
                const SizedBox(height: 2),
                Text(
                  [formatListDate(e.performedOn), if (showOrchard) e.orchardNames].join(' · '),
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                if (e.summary.isNotEmpty)
                  Text(e.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                if (cost != null && cost > 0)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Một dòng nhật ký (WF-25). Chạm để xem, xác nhận bản nháp hoặc hủy bản ghi sai.
/// [showOrchard] = false khi đã ở trong một vườn (tên vườn lặp lại trên mọi dòng là thừa).
class ActivityTile extends ConsumerWidget {
  const ActivityTile({super.key, required this.entry, this.showOrchard = true});
  final ActivityEntry entry;
  final bool showOrchard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final cost = e.totalCost ?? e.provisionalCost;
    return AppTile(
      margin: const EdgeInsets.only(bottom: 8),
      onTap: () => showActivitySheet(context, ref, e),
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
          if (e.isDraft) const _Badge('Nháp', AppColors.warningText),
          if (e.syncState != SyncState.synced && !ref.watch(isGuestProvider))
            _Badge(
              e.syncState == SyncState.pending ? 'Chờ đồng bộ' : 'Lỗi đồng bộ',
              e.syncState == SyncState.pending ? AppColors.textSecondary : AppColors.error,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text([formatListDate(e.performedOn), if (showOrchard) e.orchardNames].join(' · ')),
          if (e.summary.isNotEmpty) Text(e.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
          if (cost != null && cost > 0)
            Text(
              '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
        ],
      ),
    );
  }
}

/// Chi tiết một hoạt động với thao tác xác nhận / hủy (chỉ chủ vườn và quản lý).
Future<void> showActivitySheet(BuildContext context, WidgetRef ref, ActivityEntry e) {
  final farm = ref.read(currentFarmProvider);
  final cost = e.totalCost ?? e.provisionalCost;
  final repo = ref.read(activityRepositoryProvider);
  return showRecordSheet(
    context,
    title: e.typeName,
    status: e.status,
    lines: [
      ('Ngày làm', formatDate(e.performedOn)),
      ('Vườn', e.orchardNames),
      if (e.summary.isNotEmpty) ('Đã dùng', e.summary.replaceAll(' · ', '\n')),
      if (canSeeMoney(farm.role) && cost != null && cost > 0)
        ('Chi phí', '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}'),
    ],
    canManage: canConfirm(farm.role),
    draftNote: 'Bản nháp chưa trừ kho và chưa tính vào chi phí. Kiểm tra lại rồi bấm Xác nhận.',
    onConfirm: () async {
      await ensureSeasonOpen(ref, e.orchardIds, e.performedOn);
      await repo.confirm(farm.id, e.id);
    },
    onCancel: (reason) async {
      if (e.status == 'CONFIRMED') await ensureSeasonOpen(ref, e.orchardIds, e.performedOn);
      await repo.cancel(farm.id, e.id, reason: reason);
    },
    onEdit: canWrite(farm.role) ? () => context.push('/activities/${e.id}/edit') : null,
  );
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
      style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700),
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
  static const _page = 100;
  String? _type;
  int _limit = _page;

  /// Danh sách đang hiển thị, giữ lại khi đổi bộ lọc để màn hình không chớp vòng xoay.
  List<ActivityEntry>? _shown;

  void _setType(String? t) => setState(() {
    _type = t;
    _limit = _page;
  });

  @override
  Widget build(BuildContext context) {
    final query = (orchardId: widget.orchardId, typeCode: _type, limit: _limit);
    final items = ref.watch(activitiesProvider(query));
    final types = ref.watch(catalogKindProvider('activity_type')).value ?? const [];
    if (items.hasValue) _shown = items.value;
    final list = _shown;
    return Scaffold(
      // Nhật ký của một vườn: ghi tên vườn lên tiêu đề vì các dòng không lặp lại tên vườn nữa.
      appBar: AppBar(
        title: Text(
          widget.orchardId == null
              ? widget.title
              : 'Nhật ký · ${ref.watch(orchardProvider(widget.orchardId!)).value?.name ?? ''}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ChipScrollRow(
              padding: pagePadding(context, top: 0, bottom: 0),
              children: [
                ChoiceChip(label: const Text('Tất cả'), selected: _type == null, onSelected: (_) => _setType(null)),
                for (final t in types)
                  ChoiceChip(label: Text(t.name), selected: _type == t.code, onSelected: (_) => _setType(t.code)),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (list == null) {
                  return items.hasError
                      ? LoadError(what: 'nhật ký', error: items.error, onRetry: () => ref.refresh(activitiesProvider(query).future))
                      : const Center(child: CircularProgressIndicator());
                }
                if (list.isEmpty) {
                  final typeName = types.where((t) => t.code == _type).firstOrNull?.name;
                  final query = {'type': ?_type, 'orchard': ?widget.orchardId};
                  return SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.event_note_outlined,
                      title: typeName == null ? 'Chưa có hoạt động' : 'Chưa ghi lần ${typeName.toLowerCase()} nào',
                      message: 'Ghi lại mỗi lần phun thuốc, bón phân để tính chi phí và thời gian cách ly.',
                      action: canWrite(ref.watch(currentFarmProvider).role)
                          ? FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                              onPressed: () => context.push(
                                Uri(path: '/activities/new', queryParameters: query.isEmpty ? null : query).toString(),
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text('Ghi hoạt động'),
                            )
                          : null,
                    ),
                  );
                }
                // Đủ một trang thì có thể còn bản cũ hơn: thêm nút tải tiếp ở cuối.
                final hasMore = list.length >= _limit;
                // Dựng dần khi cuộn (builder) thay vì dựng sẵn cả trăm thẻ.
                return ListView.builder(
                  padding: pagePadding(context, top: 8, bottom: 96),
                  itemCount: list.length + (hasMore ? 1 : 0),
                  itemBuilder: (context, i) => i < list.length
                      ? ActivityTimelineRow(
                          entry: list[i],
                          showOrchard: widget.orchardId == null,
                          first: i == 0,
                          last: i == list.length - 1 && !hasMore,
                        )
                      : Center(
                          child: TextButton.icon(
                            onPressed: () => setState(() => _limit += _page),
                            icon: const Icon(Icons.expand_more),
                            label: const Text('Xem bản cũ hơn'),
                          ),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
