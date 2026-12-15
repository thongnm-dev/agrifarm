import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';

/// WF-02 Tổng quan. Bản đầu chỉ có khối có nguồn dữ liệu ở Phase 1a hiện tại
/// (thẻ trang trại, vườn); thu chi, giai đoạn, hoạt động gần đây thêm theo module.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(currentFarmProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final area = orchards.fold<double>(
        0, (sum, o) => sum + (double.tryParse(o.areaHa ?? '') ?? 0));
    final trees = orchards.fold<int>(0, (sum, o) => sum + o.treeCount);
    final preparing = orchards
        .where((o) => o.displayStatus == OrchardDisplayStatus.preparing)
        .length;

    return RefreshIndicator(
      onRefresh: () => syncNow(ref, context),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(farm.name,
                style: const TextStyle(
                    color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Row(children: [
              _Stat(label: 'Vườn', value: '${orchards.length}'),
              _Stat(label: 'Diện tích', value: area == 0 ? '—' : '${formatNumber(area)} ha'),
              _Stat(label: 'Số cây', value: formatNumber(trees)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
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
        if (orchards.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.add_circle_outline, color: AppColors.primary),
              title: const Text('Thêm vườn đầu tiên'),
              onTap: () => context.push('/orchards/new'),
            ),
          ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        ]),
      );
}
