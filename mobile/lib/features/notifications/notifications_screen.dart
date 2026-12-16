import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../task/domain/task.dart';
import '../task/presentation/task_providers.dart';
import '../task/presentation/task_widgets.dart';
import '../weather/data/weather_repository.dart';

/// Số mục cần chú ý trên chuông: việc tới hạn/quá hạn của tôi (hoặc chưa giao) và gợi ý thời tiết.
final notificationCountProvider = Provider<int>((ref) {
  final me = ref.watch(currentUserIdProvider);
  final tasks = ref.watch(openTasksProvider(null)).value ?? const <FarmTask>[];
  final due = tasks.where((t) => t.isDue() && (t.assigneeId == null || t.assigneeId == me)).length;
  final weather = ref.watch(weatherOverviewProvider).value?.value.items ?? const [];
  return due + weather.where((i) => i.advisories.isNotEmpty).length;
});

/// WF-16 Thông báo (Phase 2): việc tới hạn và quá hạn, gợi ý thời tiết theo vườn.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = (ref.watch(openTasksProvider(null)).value ?? const <FarmTask>[]).where((t) => t.isDue()).toList();
    final weather = (ref.watch(weatherOverviewProvider).value?.value.items ?? const [])
        .where((i) => i.advisories.isNotEmpty)
        .toList();
    final header = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: tasks.isEmpty && weather.isEmpty
          ? const Center(child: Text('Chưa có thông báo'))
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (tasks.isNotEmpty) ...[
                Text('Việc tới hạn', style: header),
                for (final t in tasks) TaskTile(task: t, dense: true),
                const SizedBox(height: 16),
              ],
              if (weather.isNotEmpty) ...[
                Text('Thời tiết', style: header),
                for (final w in weather)
                  for (final a in w.advisories)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(a.icon, color: AppColors.warning),
                      title: Text(w.orchardName),
                      subtitle: Text(a.message),
                      onTap: () => context.push('/weather?orchard=${w.orchardId}'),
                    ),
              ],
            ]),
    );
  }
}
