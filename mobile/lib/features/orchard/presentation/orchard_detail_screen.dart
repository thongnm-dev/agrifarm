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
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/soft_widgets.dart';
import 'orchard_card.dart';
import 'orchard_providers.dart';

/// WF-05 Chi tiết vườn, bố cục theo mockup: ảnh vườn đầu trang (tên, diện tích, trạng thái, nút sửa),
/// bốn tab Tổng quan / Canh tác / Tưới / Báo cáo.
class OrchardDetailScreen extends ConsumerWidget {
  const OrchardDetailScreen({super.key, required this.orchardId, this.initialTab = 0});

  final String orchardId;
  final int initialTab;

  static const tabs = ['Tổng quan', 'Canh tác', 'Tưới', 'Báo cáo'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orchard = ref.watch(orchardProvider(orchardId));
    final role = ref.watch(currentFarmProvider).role;
    final withMoney = canSeeMoney(role) && !(ref.watch(simpleModeProvider).value ?? false);
    return Scaffold(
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
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: Icons.search_off,
                title: 'Không tìm thấy vườn',
                message: 'Vườn có thể đã bị lưu trữ.',
              ),
            );
          }
          final views = <Widget>[
            _OverviewTab(orchard: o),
            _CareTab(orchardId: orchardId),
            _IrrigationTab(orchardId: orchardId),
            _ReportTab(orchardId: orchardId, withMoney: withMoney),
          ];
          return DefaultTabController(
            length: tabs.length,
            initialIndex: initialTab.clamp(0, tabs.length - 1),
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverOverlapAbsorber(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                  sliver: _CoverAppBar(orchard: o, canEdit: canConfirm(role)),
                ),
              ],
              body: TabBarView(
                children: [
                  for (var i = 0; i < views.length; i++)
                    Builder(
                      builder: (context) => CustomScrollView(
                        key: PageStorageKey('orchard-tab-$i'),
                        slivers: [
                          SliverOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context)),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                            sliver: SliverToBoxAdapter(child: views[i]),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Đầu trang có ảnh vườn: thu lại thành thanh tiêu đề khi cuộn, thanh tab luôn ghim.
class _CoverAppBar extends StatelessWidget {
  const _CoverAppBar({required this.orchard, required this.canEdit});
  final Orchard orchard;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final o = orchard;
    Widget roundButton(IconData icon, String tip, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.all(6),
      child: Material(
        color: Colors.black.withValues(alpha: 0.28),
        shape: const CircleBorder(),
        child: IconButton(tooltip: tip, icon: Icon(icon, color: Colors.white), onPressed: onTap),
      ),
    );
    return SliverAppBar(
      pinned: true,
      expandedHeight: 230,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: false,
      leading: roundButton(Icons.arrow_back, 'Quay lại', () => Navigator.of(context).maybePop()),
      actions: [
        if (canEdit) roundButton(Icons.edit_outlined, 'Sửa vườn', () => context.push('/orchards/${o.id}/edit')),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Stack(fit: StackFit.expand, children: [
          OrchardCover(seed: o.name.hashCode),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0x00000000), Color(0x99000000)],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 60,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.name, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                [if (o.areaHa != null) formatHectare(o.areaHa), o.displayStatus.label].join(' · '),
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ]),
          ),
        ]),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          color: AppColors.surface,
          child: TabBar(
            isScrollable: false,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: const TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w700, fontSize: 14),
            unselectedLabelStyle: const TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w500, fontSize: 14),
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [for (final t in OrchardDetailScreen.tabs) Tab(text: t)],
          ),
        ),
      ),
    );
  }
}

/// Tab Tổng quan: số liệu vườn, thời tiết, chu kỳ canh tác, lần xử lý gần nhất, việc sắp tới, khu vực.
class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.orchard});
  final Orchard orchard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = orchard;
    final role = ref.watch(currentFarmProvider).role;
    final blocks = ref.watch(blocksProvider(o.id));
    final lastSpray = ref.watch(activitiesProvider((orchardId: o.id, typeCode: 'SPRAY', limit: 1))).value?.firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StatGrid(children: [
        StatTile(icon: Icons.straighten, label: 'Diện tích', value: formatHectare(o.areaHa)),
        StatTile(icon: Icons.park, label: 'Số cây', value: '${formatNumber(o.treeCount)} cây'),
      ]),
      if (o.bearingCount > 0 || o.plantingAreaCode != null)
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Text(
            [
              if (o.bearingCount > 0) '${formatNumber(o.bearingCount)} cây đang cho trái',
              if (o.plantingAreaCode != null) 'Mã vùng trồng ${o.plantingAreaCode}',
              if (o.address != null) o.address!,
            ].join(' · '),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      const SizedBox(height: 6),
      OrchardWeatherCard(orchardId: o.id, hasLocation: o.hasLocation),
      CropCycleCard(orchardId: o.id),
      if (lastSpray != null)
        SoftCard(
          onTap: () => context.push('/orchards/${o.id}/activities'),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Lần xử lý gần nhất', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  '${formatDate(lastSpray.performedOn)} · ${_daysAgo(lastSpray.performedOn)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                if (lastSpray.summary.isNotEmpty)
                  Text(lastSpray.summary, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const Text('Chi tiết', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
            const Icon(Icons.chevron_right, color: AppColors.primary, size: 18),
          ]),
        ),
      UpcomingTasksCard(orchardId: o.id),
      SectionHeader(
        'Khu vực',
        action: canConfirm(role) ? 'Thêm khu vực' : null,
        onAction: () => context.push('/orchards/${o.id}/blocks/new'),
      ),
      ...blocks.when(
        loading: () => [const LinearProgressIndicator()],
        error: (e, _) => [Text('$e')],
        data: (items) => items.isEmpty
            ? [
                const SoftCard(
                  child: Text('Chưa có khu vực. Thêm khu vực để ghi giống, số cây và năm trồng.'),
                ),
              ]
            : [for (final b in items) _BlockTile(block: b)],
      ),
    ]);
  }

  static String _daysAgo(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return '';
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    return days <= 0 ? 'hôm nay' : days == 1 ? 'hôm qua' : '$days ngày trước';
  }
}

/// Tab Canh tác: nhật ký chăm sóc gần đây của vườn.
class _CareTab extends ConsumerWidget {
  const _CareTab({required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(activitiesProvider((orchardId: orchardId, typeCode: null, limit: 10))).value ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        'Nhật ký chăm sóc',
        action: 'Xem tất cả',
        onAction: () => context.push('/orchards/$orchardId/activities'),
      ),
      ...recent.map((e) => ActivityTile(entry: e, showOrchard: false)),
      if (recent.isEmpty)
        const EmptyState(
          icon: Icons.event_note_outlined,
          title: 'Chưa có hoạt động',
          message: 'Bấm "+ Ghi nhận" để ghi lần phun thuốc, bón phân đầu tiên.',
        ),
    ]);
  }
}

/// Tab Tưới: độ ẩm đất, máy bơm và vùng tưới của vườn.
class _IrrigationTab extends StatelessWidget {
  const _IrrigationTab({required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OrchardIotCard(orchardId: orchardId),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => context.go('/iot?orchard=$orchardId'),
        icon: const Icon(Icons.shower_outlined),
        label: const Text('Mở màn Tưới của vườn'),
      ),
    ]);
  }
}

/// Tab Báo cáo: thu hoạch, sản lượng và báo cáo mùa vụ.
class _ReportTab extends ConsumerWidget {
  const _ReportTab({required this.orchardId, required this.withMoney});
  final String orchardId;
  final bool withMoney;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HarvestSection(orchardId: orchardId),
      if (withMoney) ...[
        const SizedBox(height: 8),
        AppTile(
          leading: const IconBadge(Icons.assessment_outlined),
          title: const Text('Báo cáo các mùa vụ của vườn'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/seasons?orchard=$orchardId'),
        ),
      ],
    ]);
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
    return SoftCard(
      padding: EdgeInsets.zero,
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
