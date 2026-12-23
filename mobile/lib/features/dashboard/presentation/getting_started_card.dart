import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/database/app_database.dart' show CachedResponsesCompanion;
import '../../../core/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../../task/presentation/task_providers.dart';

String _hiddenKey(String farmId) => 'getting_started_hidden:$farmId';

/// Người dùng đã bấm "Ẩn" thẻ Bắt đầu trên máy này chưa.
final gettingStartedHiddenProvider = StreamProvider.autoDispose<bool>((ref) {
  final farm = ref.watch(currentFarmProvider);
  final db = ref.watch(databaseProvider);
  return (db.select(db.cachedResponses)..where((t) => t.key.equals(_hiddenKey(farm.id))))
      .watchSingleOrNull()
      .map((r) => r != null);
});

/// Một bước trong thẻ Bắt đầu.
class GettingStartedStep {
  const GettingStartedStep(this.title, this.hint, this.route, {required this.done});
  final String title;
  final String hint;
  final String route;
  final bool done;
}

/// Các bước cho trang trại mới, theo thứ tự nên làm. Tách riêng để kiểm thử.
List<GettingStartedStep> gettingStartedSteps({
  required List<Orchard> orchards,
  required bool hasStock,
  required bool hasTask,
  required bool hasActivity,
}) {
  final noTrees = orchards.where((o) => o.treeCount == 0).firstOrNull;
  return [
    GettingStartedStep(
      'Nhập số cây cho vườn',
      noTrees == null ? 'Đã có số cây' : '${noTrees.name} chưa có số cây',
      noTrees == null ? '/orchards' : '/orchards/${noTrees.id}/edit',
      done: orchards.isNotEmpty && noTrees == null,
    ),
    const GettingStartedStep('Nhập kho thuốc, phân đang có', 'Để khi ghi phun, bón app tự tính chi phí', '/purchases/new',
        done: false),
    const GettingStartedStep('Thêm việc cần làm', 'Được nhắc khi tới hạn, ghi nhận bằng một chạm', '/tasks/new', done: false),
    const GettingStartedStep('Ghi hoạt động đầu tiên', 'Phun thuốc, bón phân, tưới…', '/activities/new?type=SPRAY',
        done: false),
  ].indexed.map((e) {
    final (i, s) = e;
    final done = switch (i) {
      0 => s.done,
      1 => hasStock,
      2 => hasTask,
      _ => hasActivity,
    };
    return GettingStartedStep(s.title, s.hint, s.route, done: done);
  }).toList();
}

/// Thẻ "Bắt đầu" trên Tổng quan cho trang trại mới: trước đây sau khi tạo trang trại,
/// Tổng quan toàn số 0 và không gợi ý làm gì tiếp. Tự ẩn khi xong hết, hoặc khi bấm "Ẩn".
class GettingStartedCard extends ConsumerWidget {
  const GettingStartedCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(currentFarmProvider);
    final hidden = ref.watch(gettingStartedHiddenProvider).value ?? true;
    if (hidden) return const SizedBox.shrink();
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final products = ref.watch(productsProvider).value ?? const [];
    final open = ref.watch(openTasksProvider(null)).value ?? const [];
    final closed = ref.watch(closedTasksProvider).value ?? const [];
    final activities = ref.watch(activitiesProvider((orchardId: null, typeCode: null, limit: 1))).value ?? const [];
    final steps = gettingStartedSteps(
      orchards: orchards,
      hasStock: products.any((p) => p.stockQty > 0),
      hasTask: open.isNotEmpty || closed.isNotEmpty,
      hasActivity: activities.isNotEmpty,
    );
    final doneCount = steps.where((s) => s.done).length;
    // Trang trại đã dùng đều đặn (có cả việc và nhật ký) thì không nhắc nữa, kể cả khi
    // còn vườn chưa có số cây: thẻ chỉ dành cho những ngày đầu.
    if (doneCount == steps.length || (steps[2].done && steps[3].done)) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.flag_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Bắt đầu ($doneCount/${steps.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              TextButton(
                onPressed: () => ref
                    .read(databaseProvider)
                    .into(ref.read(databaseProvider).cachedResponses)
                    .insertOnConflictUpdate(
                      CachedResponsesCompanion.insert(key: _hiddenKey(farm.id), body: '1', fetchedAt: DateTime.now()),
                    ),
                child: const Text('Ẩn'),
              ),
            ]),
            for (final s in steps)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: s.done ? null : () => context.push(s.route),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Icon(
                      s.done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: s.done ? AppColors.secondary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          s.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: s.done ? AppColors.textSecondary : null,
                            decoration: s.done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (!s.done)
                          Text(s.hint, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                      ]),
                    ),
                    if (!s.done) const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
