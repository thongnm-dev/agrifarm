import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../guest/presentation/guest_providers.dart';
import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show canConfirm, canWrite;
import '../domain/task.dart';
import 'task_providers.dart';
import '../../../core/widgets/app_tile.dart';

const _muted = TextStyle(fontSize: 12, color: AppColors.textSecondary);

Color dueColor(FarmTask t) {
  if (!t.isOpen) return AppColors.textSecondary;
  final d = t.daysUntil();
  if (d < 0) return AppColors.error;
  if (d == 0) return AppColors.warning;
  if (d == 1) return Colors.blue;
  return AppColors.textSecondary;
}

/// Người dùng hiện tại được đánh dấu xong việc này không: quản lý trở lên luôn được;
/// công nhân chỉ việc giao cho mình hoặc chưa giao cho ai (khớp kiểm tra ở server).
bool canAct(WidgetRef ref, FarmTask t) {
  final role = ref.read(currentFarmProvider).role;
  if (!canWrite(role)) return false;
  if (canConfirm(role)) return true;
  return t.assigneeId == null || t.assigneeId == ref.read(currentUserIdProvider);
}

/// "Ghi nhận" từ việc: mở form hoạt động đúng loại và vườn; việc không gắn loại hoạt động thì đánh dấu xong.
Future<void> recordFromTask(BuildContext context, WidgetRef ref, FarmTask t) async {
  if (t.activityTypeCode != null) {
    await context.push(Uri(path: '/activities/new', queryParameters: {
      'type': t.activityTypeCode,
      'orchard': ?t.orchardId,
      'task': t.id,
    }).toString());
    return;
  }
  await completeWithUndo(context, ref, t);
}

/// Đánh dấu xong và cho "Hoàn tác" vài giây: nút "Xong" nằm sát danh sách nên dễ bấm nhầm.
Future<void> completeWithUndo(BuildContext context, WidgetRef ref, FarmTask t) async {
  final repo = ref.read(taskRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  await repo.complete(t);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('Đã xong: ${t.title}'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Hoàn tác',
        onPressed: () async {
          final ok = await repo.undoComplete(t);
          if (!ok) {
            messenger.showSnackBar(const SnackBar(content: Text('Việc đã gửi lên máy chủ nên không hoàn tác được')));
          }
        },
      ),
    ));
}

/// Bảng chi tiết việc với các thao tác theo quyền.
Future<void> showTaskSheet(BuildContext context, WidgetRef ref, FarmTask t) {
  final role = ref.read(currentFarmProvider).role;
  final act = t.isOpen && canAct(ref, t);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.title, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('${dueLabel(t)} · ${taskSubtitle(t)}', style: TextStyle(color: dueColor(t))),
        if (t.activityTypeName != null) Text('Loại: ${t.activityTypeName}', style: _muted),
        if (t.notes != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.notes!)),
        if (!t.isOpen)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              t.status == 'DONE' ? 'Đã xong${t.doneByName == null ? '' : ' · ${t.doneByName}'}' : 'Đã hủy',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        if (t.syncState != SyncState.synced && !ref.read(isGuestProvider))
          const Padding(padding: EdgeInsets.only(top: 4), child: Text('Chờ đồng bộ', style: _muted)),
        const SizedBox(height: 16),
        if (act && t.activityTypeCode != null)
          FilledButton.icon(
            icon: const Icon(Icons.edit_note),
            label: Text('Ghi nhận ${t.activityTypeName?.toLowerCase() ?? 'hoạt động'}'),
            onPressed: () {
              Navigator.pop(ctx);
              recordFromTask(context, ref, t);
            },
          ),
        if (act) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('Đánh dấu đã xong'),
            onPressed: () async {
              Navigator.pop(ctx);
              await completeWithUndo(context, ref, t);
            },
          ),
        ],
        if (t.isOpen && canConfirm(role))
          Row(children: [
            TextButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Sửa'),
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/tasks/${t.id}/edit');
              },
            ),
            const Spacer(),
            TextButton.icon(
              icon: const Icon(Icons.close, color: AppColors.error),
              label: Text(t.repeatDays == null ? 'Hủy việc' : 'Hủy việc và dừng lặp',
                  style: const TextStyle(color: AppColors.error)),
              onPressed: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text(t.repeatDays == null ? 'Hủy việc này?' : 'Hủy việc và dừng lặp?'),
                    content: Text(t.title),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Không')),
                      TextButton(
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Hủy việc', style: TextStyle(color: AppColors.error)),
                      ),
                    ],
                  ),
                );
                if (ok == true) await ref.read(taskRepositoryProvider).cancel(t);
              },
            ),
          ]),
      ]),
    ),
  );
}

class TaskTile extends ConsumerWidget {
  const TaskTile({super.key, required this.task, this.dense = false});
  final FarmTask task;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = task;
    final showRecord = t.isDue() && canAct(ref, t);
    final dueText = Text(dueLabel(t),
        style: TextStyle(color: dueColor(t), fontWeight: FontWeight.w600, fontSize: 13), maxLines: 2);
    final titleText = Text(t.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(decoration: t.status == 'CANCELLED' ? TextDecoration.lineThrough : null));
    // Chữ lớn (từ 120%): cột hạn bên trái chiếm chỗ làm tên việc bị cắt ("Phun thuốc p..."),
    // nên đưa hạn lên dòng trên tên việc và để tên việc dùng hết chiều ngang.
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.2;
    return AppTile(
      dense: dense,
      contentPadding: dense ? EdgeInsets.zero : null,
      leading: large
          ? null
          : SizedBox(
              // Be Vietnam Pro rộng hơn Roboto: 86 cho "Ngày mai", "Hôm nay" nằm một dòng.
              width: 86,
              child: Row(children: [
                Icon(Icons.circle, size: 10, color: dueColor(t)),
                const SizedBox(width: 6),
                Expanded(child: dueText),
              ]),
            ),
      title: large
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.circle, size: 10, color: dueColor(t)),
                const SizedBox(width: 6),
                Flexible(child: dueText),
              ]),
              titleText,
            ])
          : titleText,
      subtitle: Text(taskSubtitle(t), maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: showRecord
          ? OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(80, 36)),
              onPressed: () => recordFromTask(context, ref, t),
              child: Text(t.activityTypeCode == null ? 'Xong' : 'Ghi nhận'),
            )
          : (t.status == 'DONE' ? const Icon(Icons.check_circle, color: AppColors.secondary) : null),
      onTap: () => showTaskSheet(context, ref, t),
    );
  }
}

/// "Công việc sắp tới" trên Tổng quan (L1): ba việc gần nhất, "Ghi nhận" với việc tới hạn.
class UpcomingTasksCard extends ConsumerWidget {
  const UpcomingTasksCard({super.key, this.orchardId});
  final String? orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentFarmProvider).role;
    final tasks = ref.watch(openTasksProvider(orchardId)).value ?? const <FarmTask>[];
    if (tasks.isEmpty && !canConfirm(role)) return const SizedBox.shrink();
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final listPath = orchardId == null ? '/tasks' : '/tasks?orchard=$orchardId';
    final newPath = orchardId == null ? '/tasks/new' : '/tasks/new?orchard=$orchardId';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.event_available, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text('Công việc sắp tới', style: title)),
          if (tasks.isNotEmpty) TextButton(onPressed: () => context.push(listPath), child: const Text('Xem tất cả')),
        ]),
        for (final t in tasks.take(3)) TaskTile(task: t, dense: true),
        if (tasks.isEmpty)
          AppTile(
            leading: const Icon(Icons.add_task, color: AppColors.primary),
            title: const Text('Chưa có việc nào sắp tới'),
            subtitle: const Text('Thêm việc cần làm để được nhắc và ghi nhận nhanh'),
            onTap: () => context.push(newPath),
          )
        else if (canConfirm(role))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push(newPath),
              icon: const Icon(Icons.add),
              label: const Text('Thêm việc'),
            ),
          ),
      ]),
    );
  }
}

/// "Nhắc nhở hôm nay" ở danh sách vườn (L2): việc tới hạn hôm nay và việc quá hạn. Ẩn khi không có.
class TodayRemindersCard extends ConsumerWidget {
  const TodayRemindersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = (ref.watch(openTasksProvider(null)).value ?? const <FarmTask>[]).where((t) => t.isDue()).toList();
    if (due.isEmpty) return const SizedBox.shrink();
    return Card(
      color: AppColors.secondary.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.lightbulb_outline, color: AppColors.primary),
            const SizedBox(width: 8),
            const Expanded(
                child: Text('Nhắc nhở hôm nay', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary))),
            TextButton(onPressed: () => context.push('/tasks'), child: const Text('Xem tất cả')),
          ]),
          for (final t in due.take(3)) TaskTile(task: t, dense: true),
          if (due.length > 3) Text('và ${due.length - 3} việc khác', style: _muted),
        ]),
      ),
    );
  }
}
