import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../activity/presentation/activity_list.dart';
import '../../orchard/domain/orchard.dart';
import '../../shared_providers.dart';
import '../../orchard/presentation/orchard_providers.dart';

/// WF-02 Tổng quan. Bản đầu chỉ có khối có nguồn dữ liệu ở Phase 1a hiện tại
/// (thẻ trang trại, vườn); thu chi, giai đoạn, hoạt động gần đây thêm theo module.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(currentFarmProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final area = orchards.fold<double>(0, (sum, o) => sum + (double.tryParse(o.areaHa ?? '') ?? 0));
    final trees = orchards.fold<int>(0, (sum, o) => sum + o.treeCount);
    final recent = ref.watch(activitiesProvider(null)).value ?? const [];
    final drafts = recent.where((e) => e.isDraft).length;
    final preparing = orchards.where((o) => o.displayStatus == OrchardDisplayStatus.preparing).length;

    return RefreshIndicator(
      onRefresh: () => syncNow(ref, context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  farm.name,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Stat(label: 'Vườn', value: '${orchards.length}'),
                    _Stat(label: 'Diện tích', value: area == 0 ? '—' : '${formatNumber(area)} ha'),
                    _Stat(label: 'Số cây', value: formatNumber(trees)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Chip Nhật ký luôn đứng đầu (WF mục 2).
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.event_note, size: 18),
                label: const Text('Nhật ký'),
                onPressed: () => context.push('/activities'),
              ),
              ActionChip(
                avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                label: const Text('Kho vật tư'),
                onPressed: () => context.push('/stock'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (drafts > 0)
            Card(
              child: ListTile(
                leading: const Icon(Icons.edit_note, color: AppColors.warning),
                title: Text('$drafts bản nháp chưa xác nhận'),
                subtitle: const Text('Bản nháp không được tính vào chi phí và tồn kho'),
                onTap: () => context.push('/activities'),
              ),
            ),
          if (preparing > 0)
            Card(
              child: ListTile(
                leading: const Icon(Icons.event_note, color: AppColors.warning),
                title: Text('$preparing vườn đang chuẩn bị vào vụ'),
                subtitle: const Text('Chưa có mùa vụ đang chạy'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/orchards'),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hoạt động gần đây',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(onPressed: () => context.push('/activities'), child: const Text('Xem tất cả')),
            ],
          ),
          ...recent.take(5).map((e) => ActivityTile(entry: e)),
          if (recent.isEmpty)
            const Text(
              'Chưa có hoạt động. Bấm "+ Ghi nhận" để bắt đầu.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          if (orchards.isEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.add_circle_outline, color: AppColors.primary),
                title: const Text('Thêm vườn đầu tiên'),
                onTap: () => context.push('/orchards/new'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
