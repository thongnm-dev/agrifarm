import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../settings/data/simple_mode.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../activity/presentation/activity_list.dart';
import '../../../app/app_shell.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../crop_cycle/presentation/crop_cycle_card.dart';
import '../../finance/domain/finance.dart';
import '../../harvest/presentation/harvest_section.dart';
import '../../iot/presentation/orchard_iot.dart';
import '../../shared_providers.dart';
import '../../task/presentation/task_widgets.dart';
import '../../weather/presentation/weather_widgets.dart';
import '../domain/orchard.dart';
import 'orchard_card.dart';
import 'orchard_providers.dart';

/// WF-05 Chi tiết vườn: thẻ vườn và danh sách khu vực (WF-20).
/// Các tab Nhật ký, Mùa vụ, Tài chính, Thu hoạch được thêm cùng module tương ứng.
class OrchardDetailScreen extends ConsumerWidget {
  const OrchardDetailScreen({super.key, required this.orchardId});

  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orchard = ref.watch(orchardProvider(orchardId));
    final blocks = ref.watch(blocksProvider(orchardId));
    final recent = ref.watch(activitiesProvider((orchardId: orchardId, typeCode: null, limit: 3))).value ?? const [];
    final role = ref.watch(currentFarmProvider).role;
    return Scaffold(
      appBar: AppBar(
        title: Text(orchard.value?.name ?? 'Chi tiết vườn'),
        actions: [
          if (canConfirm(role) && orchard.value != null)
            IconButton(
              tooltip: 'Sửa vườn',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/orchards/$orchardId/edit'),
            ),
        ],
      ),
      floatingActionButton: canWrite(role)
          ? FloatingActionButton.extended(
              onPressed: () => showQuickActions(context, orchardId: orchardId, role: role, simple: ref.watch(simpleModeProvider).value ?? false),
              icon: const Icon(Icons.add),
              label: const Text('Ghi nhận'),
            )
          : null,
      body: orchard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (o) {
          if (o == null) {
            return const EmptyState(
              icon: Icons.search_off,
              title: 'Không tìm thấy vườn',
              message: 'Vườn có thể đã bị lưu trữ.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _HeroCard(orchard: o),
              const SizedBox(height: 16),
              OrchardWeatherCard(orchardId: orchardId, hasLocation: o.hasLocation),
              OrchardIotCard(orchardId: orchardId),
              CropCycleCard(orchardId: orchardId),
              UpcomingTasksCard(orchardId: orchardId),
              const SizedBox(height: 20),
              _SectionHeader(
                title: 'Hoạt động gần đây',
                action: 'Xem tất cả',
                onTap: () => context.push('/orchards/$orchardId/activities'),
              ),
              ...recent.take(3).map((e) => ActivityTile(entry: e, showOrchard: false)),
              if (recent.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Chưa có hoạt động', style: TextStyle(color: AppColors.textSecondary)),
                ),
              const SizedBox(height: 12),
              HarvestSection(orchardId: orchardId),
              const SizedBox(height: 12),
              _SectionHeader(
                title: 'Khu vực',
                action: canConfirm(role) ? 'Thêm khu vực' : null,
                onTap: () => context.push('/orchards/$orchardId/blocks/new'),
              ),
              ...blocks.when(
                loading: () => [const LinearProgressIndicator()],
                error: (e, _) => [Text('$e')],
                data: (items) => items.isEmpty
                    ? [
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Chưa có khu vực. Thêm khu vực để ghi giống, số cây và năm trồng.'),
                          ),
                        ),
                      ]
                    : [
                        for (final b in items) ...[_BlockTile(block: b), const SizedBox(height: 8)],
                      ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action, required this.onTap});
  final String title;
  final String? action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
      if (action != null) TextButton(onPressed: onTap, child: Text(action!)),
    ],
  );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.orchard});
  final Orchard orchard;

  @override
  Widget build(BuildContext context) {
    final o = orchard;
    const label = TextStyle(color: Colors.white70, fontSize: 12);
    const value = TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  o.name,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  o.displayStatus.label,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (o.address != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(o.address!, style: const TextStyle(color: Colors.white70)),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Diện tích', style: label),
                    Text(formatHectare(o.areaHa), style: value),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Số cây', style: label),
                    Text(formatNumber(o.treeCount), style: value),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Đang cho trái', style: label),
                    Text(formatNumber(o.bearingCount), style: value),
                  ],
                ),
              ),
            ],
          ),
          if (o.plantingAreaCode != null) ...[
            const SizedBox(height: 12),
            Text('Mã số vùng trồng: ${o.plantingAreaCode}', style: const TextStyle(color: Colors.white70)),
          ],
        ],
      ),
    );
  }
}

class _BlockTile extends StatelessWidget {
  const _BlockTile({required this.block});
  final OrchardBlock block;

  @override
  Widget build(BuildContext context) {
    final b = block;
    final line1 = [
      b.varietyName,
      '${formatNumber(b.treeCount)} cây',
      if (b.plantedYear != null) 'trồng ${b.plantedYear}',
    ].whereType<String>().join(' · ');
    return Card(
      child: ListTile(
        minVerticalPadding: 12,
        title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line1),
            Text('${formatHectare(b.areaHa)} · ${formatNumber(b.bearingCount)} cây cho trái'),
            if (b.syncState != SyncState.synced) PendingSyncLabel(state: b.syncState),
          ],
        ),
      ),
    );
  }
}
