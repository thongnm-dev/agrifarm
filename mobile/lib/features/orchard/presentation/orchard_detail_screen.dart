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
import '../../guest/presentation/account_required.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../harvest/presentation/harvest_section.dart';
import '../../iot/data/iot_repository.dart';
import '../../iot/domain/iot.dart';
import '../../iot/presentation/orchard_iot.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/finance_widgets.dart';
import '../../weather/data/weather_repository.dart';
import '../../shared_providers.dart';
import '../../task/presentation/task_widgets.dart';
import '../../weather/presentation/weather_widgets.dart';
import '../domain/orchard.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/soft_widgets.dart';
import 'orchard_card.dart';
import 'orchard_providers.dart';
import 'orchard_status_actions.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/collapsing_fab.dart';
import '../../../core/widgets/page_width.dart';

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
    return CollapsingFab(builder: (context, extended) => Scaffold(
      floatingActionButton: canWrite(role) && orchard.value?.archived != true
          ? FloatingActionButton.extended(
              isExtended: extended,
              tooltip: 'Ghi nhận',
              onPressed: () => showQuickActions(context, orchardId: orchardId, role: role, simple: ref.watch(simpleModeProvider).value ?? false),
              icon: const Icon(Icons.add),
              label: const Text('Ghi nhận'),
            )
          : null,
      body: orchard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'thông tin vườn', error: e, onRetry: () => ref.refresh(orchardProvider(orchardId).future)),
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
                            padding: pagePadding(context, top: 12, bottom: 96),
                            sliver: SliverToBoxAdapter(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                OrchardStatusBanner(orchard: o),
                                views[i],
                              ]),
                            ),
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
    ));
  }
}

/// Đầu trang có ảnh vườn: thu lại thành thanh tiêu đề khi cuộn, thanh tab luôn ghim.
class _CoverAppBar extends ConsumerWidget {
  const _CoverAppBar({required this.orchard, required this.canEdit});
  final Orchard orchard;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = orchard;
    Widget round(Widget child) => Padding(
      padding: const EdgeInsets.all(6),
      child: Material(color: Colors.black.withValues(alpha: 0.28), shape: const CircleBorder(), child: child),
    );
    Widget roundButton(IconData icon, String tip, VoidCallback onTap) =>
        round(IconButton(tooltip: tip, icon: Icon(icon, color: Colors.white), onPressed: onTap));
    // Chữ lớn: khối tên, diện tích, trạng thái cao hơn nên ảnh cũng cao theo; tab trượt ngang thay vì cắt chữ.
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final largeText = scale > 1.15;
    final expandedHeight = 230 + (scale - 1).clamp(0.0, 1.0) * 110;
    return SliverLayoutBuilder(builder: (context, constraints) => SliverAppBar(
      pinned: true,
      expandedHeight: expandedHeight,
      // Ảnh đã thu lại thì tên vườn lên thanh tiêu đề, để cuộn sâu vẫn biết đang ở vườn nào.
      title: constraints.scrollOffset > expandedHeight - 130
          ? Text(
              o.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: AppText.title, fontWeight: FontWeight.w700),
            )
          : null,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: false,
      leading: roundButton(Icons.arrow_back, 'Quay lại', () => Navigator.of(context).maybePop()),
      actions: [
        if (canEdit && !o.archived)
          roundButton(Icons.edit_outlined, 'Sửa vườn', () => context.push('/orchards/${o.id}/edit')),
        if (canEdit)
          round(PopupMenuButton<Future<void> Function(BuildContext, WidgetRef, Orchard)>(
            tooltip: 'Thao tác khác',
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (run) => run(context, ref, o),
            itemBuilder: (_) => [
              if (o.archived || o.paused) const PopupMenuItem(value: reopenOrchard, child: Text('Mở lại vườn')),
              if (!o.archived && !o.paused) const PopupMenuItem(value: pauseOrchard, child: Text('Tạm ngưng vườn')),
              if (!o.archived) const PopupMenuItem(value: archiveOrchard, child: Text('Lưu trữ vườn')),
            ],
          )),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Stack(fit: StackFit.expand, children: [
          OrchardCover(seed: o.name.hashCode),
          // Lớp tối nằm ngay sau khối chữ nên luôn phủ hết chữ, dù tên dài hay chữ phóng to.
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 36, 16, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: AppColors.photoScrim,
                  stops: [0, 0.4, 1],
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                o.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: AppText.display, height: 1.2, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(
                  [if (o.areaHa != null) formatHectare(o.areaHa), '${formatNumber(o.treeCount)} cây'].join(' · '),
                  style: const TextStyle(color: Colors.white, fontSize: AppText.body),
                ),
                StatusPill(o.displayStatus.label, dot: true, onDark: true),
              ]),
            ]),
            ),
          ),
        ]),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          color: AppColors.surface,
          child: TabBar(
            isScrollable: largeText,
            tabAlignment: largeText ? TabAlignment.start : TabAlignment.fill,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: const TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w700, fontSize: AppText.label),
            unselectedLabelStyle: const TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w500, fontSize: AppText.label),
            labelPadding: EdgeInsets.symmetric(horizontal: largeText ? 12 : 2),
            tabs: [for (final t in OrchardDetailScreen.tabs) Tab(text: t)],
          ),
        ),
      ),
    ));
  }
}

/// Tab Tổng quan: số liệu vườn, thời tiết, chu kỳ canh tác, lần xử lý gần nhất, việc sắp tới, giống và số cây.
class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.orchard});
  final Orchard orchard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = orchard;
    final role = ref.watch(currentFarmProvider).role;
    final blocks = ref.watch(blocksProvider(o.id));
    final lastSpray = ref.watch(activitiesProvider((orchardId: o.id, typeCode: 'SPRAY', limit: 1))).value?.firstOrNull;
    // Hai ô đầu như mockup: độ ẩm đất (cảm biến) và nhiệt độ (cảm biến, không có thì lấy dự báo).
    // Vườn chưa có cảm biến và chưa có GPS thì hiện diện tích, số cây.
    final iot = ref.watch(iotOverviewProvider).value?.value.orchard(o.id);
    final weatherNow = o.hasLocation ? ref.watch(orchardWeatherProvider(o.id)).value?.value.current : null;
    final temp = iot?.airTemp ?? weatherNow?.tempC;
    final withMoney = canSeeMoney(role) && !(ref.watch(simpleModeProvider).value ?? false);
    final dash = withMoney ? ref.watch(dashboardDataProvider((orchardId: o.id, chart: '6m'))).value : null;
    final months = ((dash?.value['monthly'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(MonthPoint.fromJson)
        .toList();
    final now = DateTime.now();
    final thisMonth = months
        .where((m) => m.month == '${now.year}-${now.month.toString().padLeft(2, '0')}')
        .firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StatGrid(children: [
        if (iot?.soilMoisture != null)
          StatTile(
            icon: Icons.water_drop,
            iconColor: AppColors.water,
            iconBackground: AppColors.waterSoft,
            color: AppColors.waterTile,
            label: 'Độ ẩm đất',
            value: '${formatSensorNumber(iot!.soilMoisture!)}%',
            onTap: () => context.go('/iot?orchard=${o.id}'),
          )
        else
          StatTile(icon: Icons.straighten, label: 'Diện tích', value: formatHectare(o.areaHa)),
        if (temp != null)
          StatTile(
            icon: Icons.thermostat,
            iconColor: AppColors.heat,
            iconBackground: AppColors.heatSoft,
            color: AppColors.heatTile,
            label: iot?.airTemp != null ? 'Nhiệt độ' : 'Nhiệt độ (dự báo)',
            value: '${formatSensorNumber(temp)}°C',
          )
        else
          StatTile(icon: Icons.park, label: 'Số cây', value: '${formatNumber(o.treeCount)} cây'),
      ]),
      if (o.plantingAreaCode != null || o.address != null)
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Text(
            [
              if (o.plantingAreaCode != null) 'Mã vùng trồng ${o.plantingAreaCode}',
              if (o.address != null) o.address!,
            ].join(' · '),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      const SizedBox(height: 6),
      OrchardWeatherCard(orchardId: o.id, hasLocation: o.hasLocation),
      CropCycleCard(orchardId: o.id),
      if (withMoney && months.isNotEmpty) ...[
        const SectionHeader('Thống kê nhanh'),
        SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: _MiniMoney(
                  dot: expenseColor,
                  label: 'Chi phí tháng này',
                  value: formatVnd(thisMonth?.expense ?? 0),
                ),
              ),
              Expanded(
                child: _MiniMoney(
                  dot: revenueColor,
                  label: 'Doanh thu tháng này',
                  value: formatVnd(thisMonth?.revenue ?? 0),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            const Text('Thu chi 6 tháng gần nhất', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            MonthBars(points: months),
          ]),
        ),
      ],
      if (lastSpray != null)
        SoftCard(
          onTap: () => context.push('/orchards/${o.id}/activities'),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Lần xử lý gần nhất', style: TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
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
      ...blocks.when(
        loading: () => [const LinearProgressIndicator()],
        error: (e, _) => [LoadError(what: 'số cây', error: e, onRetry: () => ref.refresh(blocksProvider(o.id).future), compact: true)],
        data: (items) => items.length > 1
            // Vườn cũ đã chia khu: vẫn hiện từng khu để không mất số liệu riêng.
            ? [const SectionHeader('Khu vực'), for (final b in items) _BlockTile(block: b, canEdit: canConfirm(role))]
            : [const SectionHeader('Cây trong vườn'), _TreesCard(orchard: o, block: items.firstOrNull, canEdit: canConfirm(role))],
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

class _MiniMoney extends StatelessWidget {
  const _MiniMoney({required this.dot, required this.label, required this.value});
  final Color dot;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      Container(width: 9, height: 9, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: AppText.muted)),
    ]),
    const SizedBox(height: 2),
    FittedBox(child: Text(value, style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700))),
  ]);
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
      for (final (i, e) in recent.indexed)
        ActivityTimelineRow(entry: e, showOrchard: false, first: i == 0, last: i == recent.length - 1),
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
class _IrrigationTab extends ConsumerWidget {
  const _IrrigationTab({required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isGuestProvider)) return const AccountRequiredView(feature: 'Cảm biến và máy bơm');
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
      if (withMoney && !ref.watch(isGuestProvider)) ...[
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

/// Giống, số cây, năm trồng của vườn; bấm để sửa ngay ở form vườn.
class _TreesCard extends StatelessWidget {
  const _TreesCard({required this.orchard, required this.block, required this.canEdit});
  final Orchard orchard;
  final OrchardBlock? block;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final o = orchard;
    final year = block?.plantedYear?.toString() ?? o.plantedOn?.split('-').first;
    final details = [
      ?block?.varietyName,
      if (year != null) 'trồng năm $year',
      if (o.bearingCount > 0) '${formatNumber(o.bearingCount)} cây đang cho trái',
    ].join(' · ');
    final pending = block != null && block!.syncState != SyncState.synced;
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: canEdit ? () => context.push('/orchards/${o.id}/edit') : null,
      child: ListTile(
        minVerticalPadding: 12,
        leading: const IconBadge(Icons.park_outlined),
        trailing: canEdit ? const Icon(Icons.chevron_right) : null,
        title: Text(
          o.treeCount > 0 ? '${formatNumber(o.treeCount)} cây' : 'Chưa ghi số cây',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: details.isEmpty && !pending
            ? (canEdit ? const Text('Bấm để nhập số cây, giống và năm trồng') : null)
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (details.isNotEmpty) Text(details),
                if (pending) PendingSyncLabel(state: block!.syncState),
              ]),
      ),
    );
  }
}

class _BlockTile extends StatelessWidget {
  const _BlockTile({required this.block, required this.canEdit});
  final OrchardBlock block;
  final bool canEdit;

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
      onTap: canEdit ? () => context.push('/orchards/${b.orchardId}/blocks/${b.id}') : null,
      child: ListTile(
        minVerticalPadding: 12,
        trailing: canEdit ? const Icon(Icons.chevron_right) : null,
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
