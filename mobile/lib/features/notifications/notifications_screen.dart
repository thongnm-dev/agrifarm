import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../auth/presentation/auth_controller.dart';
import '../inventory/data/inventory_repository.dart';
import '../iot/data/iot_repository.dart';
import '../iot/domain/iot.dart';
import '../shared_providers.dart';
import '../task/domain/task.dart';
import '../task/presentation/task_providers.dart';
import '../task/presentation/task_widgets.dart';
import '../weather/data/weather_repository.dart';
import '../weather/domain/weather.dart';
import '../../core/widgets/app_tile.dart';
import '../../core/widgets/page_width.dart';
import '../../core/widgets/empty_state.dart';

/// Lô vật tư hết hạn trong 30 ngày (cần mạng; mất mạng thì bỏ qua).
final expiringLotsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  try {
    return await ref.watch(inventoryRepositoryProvider).lots(farm.id, expiringDays: 30);
  } catch (_) {
    return const [];
  }
});

/// Cảnh báo cảm biến đang mở và thiết bị mất kết nối (Tổng quan, tab Tưới đã hiện; chuông cũng phải đếm).
({List<IotAlert> alerts, List<IotDevice> offline}) _iotItems(Ref ref) {
  final ov = ref.watch(iotOverviewProvider).value?.value;
  return (alerts: ov?.alerts ?? const [], offline: [for (final d in ov?.devices ?? const <IotDevice>[]) if (!d.online) d]);
}

final _iotItemsProvider = Provider.autoDispose(_iotItems);

/// Số mục cần chú ý trên chuông: việc tới hạn/quá hạn của tôi (hoặc chưa giao), gợi ý thời tiết, vật tư sắp hết hạn,
/// cảnh báo cảm biến và thiết bị mất kết nối.
final notificationCountProvider = Provider.autoDispose<int>((ref) {
  final me = ref.watch(currentUserIdProvider);
  final tasks = ref.watch(openTasksProvider(null)).value ?? const <FarmTask>[];
  final due = tasks.where((t) => t.isDue() && (t.assigneeId == null || t.assigneeId == me)).length;
  final weather = ref.watch(weatherOverviewProvider).value?.value.items ?? const [];
  final lots = ref.watch(expiringLotsProvider).value ?? const [];
  final iot = ref.watch(_iotItemsProvider);
  return due + groupAdvisories(weather).length + lots.length + iot.alerts.length + iot.offline.length;
});

/// WF-16 Thông báo (Phase 2): việc tới hạn và quá hạn, cảnh báo cảm biến/thiết bị, gợi ý thời tiết theo vườn.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = (ref.watch(openTasksProvider(null)).value ?? const <FarmTask>[]).where((t) => t.isDue()).toList();
    final weather = groupAdvisories(ref.watch(weatherOverviewProvider).value?.value.items ?? const []);
    final lots = ref.watch(expiringLotsProvider).value ?? const [];
    final iot = ref.watch(_iotItemsProvider);
    final header = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: tasks.isEmpty && weather.isEmpty && lots.isEmpty && iot.alerts.isEmpty && iot.offline.isEmpty
          ? const EmptyState(
              icon: Icons.notifications_none,
              title: 'Chưa có thông báo',
              message: 'Việc tới hạn, cảnh báo cảm biến, thời tiết xấu và vật tư sắp hết hạn sẽ hiện ở đây.',
            )
          : ListView(padding: pagePadding(context), children: [
              if (tasks.isNotEmpty) ...[
                Text('Việc tới hạn', style: header),
                for (final t in tasks) TaskTile(task: t, dense: true),
                const SizedBox(height: 16),
              ],
              if (iot.alerts.isNotEmpty || iot.offline.isNotEmpty) ...[
                Text('Cảm biến và tưới', style: header),
                for (final a in iot.alerts)
                  AppTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.water_drop_outlined, color: AppColors.warning),
                    title: Text(a.message),
                    subtitle: Text([?a.orchardName, 'từ ${timeAgo(a.openedAt)}'].join(' · ')),
                    onTap: () => context.push('/iot/sensors/${a.sensorId}'),
                  ),
                for (final d in iot.offline)
                  AppTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cloud_off, color: AppColors.error),
                    title: Text('${d.name} mất kết nối'),
                    subtitle: Text([
                      if (d.location.isNotEmpty) d.location,
                      d.lastSeenAt == null ? 'chưa từng gửi số đo' : 'lần cuối ${timeAgo(d.lastSeenAt)}',
                    ].join(' · ')),
                    onTap: () => context.push('/iot/devices/${d.id}'),
                  ),
                const SizedBox(height: 16),
              ],
              if (weather.isNotEmpty) ...[
                Text('Thời tiết', style: header),
                for (final g in weather)
                  AppTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(g.icon, color: AppColors.warning),
                    title: Text(g.title),
                    subtitle: Text([
                      g.first.message,
                      if (g.orchards.length > 1) g.orchards.map((o) => o.$2).join(', '),
                    ].join('\n')),
                    onTap: () => context.push('/weather?orchard=${g.orchards.first.$1}'),
                  ),
                const SizedBox(height: 16),
              ],
              if (lots.isNotEmpty) ...[
                Text('Vật tư sắp hết hạn', style: header),
                for (final l in lots)
                  AppTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_busy_outlined, color: AppColors.warning),
                    title: Text(l['product_name'] as String? ?? ''),
                    subtitle: Text('${l['warehouse_name'] ?? ''} · ${expiryLabel(l['days_left'])}'),
                    onTap: () => context.push('/stock/lots?expiring=1'),
                  ),
              ],
            ]),
    );
  }
}
