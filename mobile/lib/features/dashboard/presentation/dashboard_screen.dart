import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/util/formatters.dart';
import '../../activity/presentation/activity_list.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../crop_cycle/domain/crop_cycle.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/finance_widgets.dart';
import '../../iot/presentation/orchard_iot.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../../task/presentation/task_widgets.dart';
import '../../weather/data/weather_repository.dart';
import '../../weather/presentation/weather_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import 'getting_started_card.dart';
import '../../settings/data/simple_mode.dart';
import '../../../core/widgets/collapsible_rows.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../auth/domain/auth_state.dart';
import '../data/dashboard_scope.dart';
import '../../drafts/presentation/drafts_providers.dart';
import '../../../core/widgets/page_width.dart';
import '../../finance/presentation/ledger_sheet.dart';
import '../../../core/widgets/load_error.dart';

/// WF-02 Tổng quan: thẻ phạm vi, việc sắp tới, lối tắt, thời tiết, thu chi mùa vụ, giai đoạn hiện tại,
/// biểu đồ chi phí và doanh thu, hoạt động gần đây. Khối thời tiết (theo GPS vườn) và cảm biến ẩn khi chưa có dữ liệu.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String _chart = '6m';

  Future<void> _pickScope(List<Orchard> orchards) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          AppTile(margin: AppTile.inset, leading: const Icon(Icons.select_all), title: const Text('Tất cả vườn'), onTap: () => Navigator.pop(ctx, '')),
          for (final o in orchards)
            AppTile(margin: AppTile.inset, leading: const Icon(Icons.park_outlined), title: Text(o.name), onTap: () => Navigator.pop(ctx, o.id)),
        ],
      ),
    );
    if (v != null) ref.read(dashboardScopeProvider.notifier).set(v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    // Chế độ đơn giản: giữ việc cần làm, thời tiết, tưới, giai đoạn và hoạt động gần đây;
    // ẩn lối tắt, số liệu thu chi và biểu đồ.
    final simple = ref.watch(simpleModeProvider).value ?? false;
    final withMoney = canSeeMoney(farm.role) && !simple;
    final savedScope = ref.watch(dashboardScopeProvider);
    final loaded = ref.watch(orchardsProvider);
    final orchards = loaded.value ?? const <Orchard>[];
    final selected = orchards.where((o) => o.id == savedScope).firstOrNull;
    // Vườn đang chọn vừa được lưu trữ (có thể từ máy khác): số liệu về cả trang trại, khớp với tiêu đề.
    final scope = loaded.hasValue ? selected?.id : savedScope;
    final inScope = selected == null ? orchards : [selected];
    final area = inScope.fold<double>(0, (sum, o) => sum + (double.tryParse(o.areaHa ?? '') ?? 0));
    final trees = inScope.fold<int>(0, (sum, o) => sum + o.treeCount);
    final cycles = ref.watch(openCyclesProvider).value ?? const <String, CropCycleInfo>{};
    final localRecent = ref.watch(activitiesProvider((orchardId: scope, typeCode: null, limit: 5))).value ?? const [];
    final dash = ref.watch(dashboardDataProvider((orchardId: scope, chart: _chart)));
    final data = dash.value;
    final summaryJson = data?.value['summary'] as Map<String, dynamic>?;
    final months = ((data?.value['monthly'] as List?) ?? const []).cast<Map<String, dynamic>>().map(MonthPoint.fromJson).toList();
    final recent = ((data?.value['recent'] as List?) ?? const []).cast<Map<String, dynamic>>();
    // Thẻ "Tổng chi phí tháng này" luôn dùng biểu đồ 6 tháng, dù biểu đồ dưới đang xem theo vụ.
    final dash6 = _chart == '6m' ? dash : ref.watch(dashboardDataProvider((orchardId: scope, chart: '6m')));
    final months6 = ((dash6.value?.value['monthly'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(MonthPoint.fromJson)
        .toList();
    final harvestKg = data?.value['harvest_kg'] == null ? null : money(data!.value['harvest_kg']);
    final drafts = ref.watch(draftsProvider(scope));
    final firstLoad = orchards.isEmpty && !(ref.watch(initialSyncDoneProvider).value ?? true);
    final offline = ref.watch(offlineProvider);

    return RefreshIndicator(
      onRefresh: () async {
        await syncNow(ref, context);
        ref.invalidate(dashboardDataProvider((orchardId: scope, chart: _chart)));
        ref.invalidate(weatherOverviewProvider);
        if (scope != null) ref.invalidate(orchardWeatherProvider(scope));
      },
      child: ListView(
        padding: pagePadding(context, top: 8, bottom: 96),
        children: [
          _Greeting(
            name: ref.watch(authControllerProvider).value is SignedIn
                ? (ref.watch(authControllerProvider).value as SignedIn).fullName
                : '',
            scopeLabel: selected?.name ?? '${farm.name} · Tất cả vườn',
            onScope: () => _pickScope(orchards),
          ),
          const SizedBox(height: 12),
          if (withMoney && months6.isNotEmpty)
            _MonthCostCard(points: months6, onTap: () => context.push('/reports'))
          else
            _AreaHeroCard(
              title: selected?.name ?? farm.name,
              subtitle: firstLoad
                  ? 'Đang tải dữ liệu…'
                  : selected == null ? 'Tất cả vườn · ${orchards.length} vườn' : selected.displayStatus.label,
              area: area,
              trees: trees,
              onTap: () => _pickScope(orchards),
            ),
          if (!firstLoad) ...[
            const SizedBox(height: 12),
            _SeasonStats(summary: summaryJson, area: area, trees: trees, harvestKg: harvestKg, withMoney: withMoney),
          ],
          // Lần đầu đăng nhập trên máy này: dữ liệu chưa tải về, đừng hiện "0 vườn", "Chưa có việc".
          if (firstLoad)
            _FirstLoadCard(offline: offline)
          else ...[
          // Trang trại mới: các bước nên làm đầu tiên (tự ẩn khi xong).
          if (orchards.isNotEmpty && canConfirm(farm.role) && !simple) const GettingStartedCard(),
          // Thứ tự: việc hôm nay/quá hạn trước (việc cần làm ngay), rồi lối tắt, thời tiết, cảm biến, tiền.
          UpcomingTasksCard(orchardId: scope),
          const SizedBox(height: 8),
          if (!simple) _Shortcuts(scope: scope, withMoney: withMoney),
          const SizedBox(height: 4),
          if (scope == null)
            const FarmWeatherCard()
          else
            OrchardWeatherCard(orchardId: scope, hasLocation: selected?.hasLocation ?? false),
          if (scope == null) const FarmMoistureCard() else OrchardIotCard(orchardId: scope),
          // Tổng thu, lợi nhuận đã ở lưới số liệu phía trên; chi tiết thu chi ở tab Thu chi.
          if (drafts.count > 0)
            AppTile(
              leading: const Icon(Icons.edit_note, color: AppColors.warning),
              title: Text('${drafts.count} bản nháp chưa xác nhận'),
              subtitle: Text(drafts.summary),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(scope == null ? '/drafts' : '/drafts?orchard=$scope'),
            ),
          if (withMoney && data == null && !dash.isLoading)
            LoadError(
              what: 'số liệu thu chi',
              error: dash.error,
              onRetry: () => ref.refresh(dashboardDataProvider((orchardId: scope, chart: _chart)).future),
              compact: true,
            ),
          const SectionHeader('Giai đoạn hiện tại'),
          _StageRows(orchards: inScope, cycles: cycles),
          if (orchards.isEmpty && canConfirm(farm.role))
            AppTile(
              leading: const Icon(Icons.add_circle_outline, color: AppColors.primary),
              title: const Text('Thêm vườn đầu tiên'),
              onTap: () => context.push('/orchards/new'),
            ),
          if (withMoney && months.isNotEmpty)
            _QuickChart(months: months, chart: _chart, onChanged: (v) => setState(() => _chart = v)),
          SectionHeader(
            'Hoạt động gần đây',
            action: 'Xem tất cả',
            onAction: () => context.push(scope == null ? '/activities' : '/orchards/$scope/activities'),
          ),
          if (recent.isNotEmpty)
            for (final r in recent) _RecentTile(item: r)
          else ...[
            ...localRecent.take(5).map((e) => ActivityTile(entry: e)),
            if (localRecent.isEmpty)
              const Text(
                'Chưa có hoạt động. Bấm "+ Ghi nhận" để bắt đầu.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
          ],
          ],
        ],
      ),
    );
  }
}

/// Bốn ô số liệu vụ này. Không xem được tiền thì thay thu và lợi nhuận bằng số cây.
class _SeasonStats extends StatelessWidget {
  const _SeasonStats({
    required this.summary,
    required this.area,
    required this.trees,
    required this.harvestKg,
    required this.withMoney,
  });
  final Map<String, dynamic>? summary;
  final double area;
  final int trees;
  final double? harvestKg;
  final bool withMoney;

  /// Sản lượng: dưới 1 tấn ghi kg, từ 1 tấn ghi tấn (2,8 tấn).
  static String _tons(double kg) => kg < 1000 ? '${formatNumber(kg.round())} kg' : '${formatNumber((kg / 100).round() / 10)} tấn';

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final kg = harvestKg;
    return StatGrid(children: [
      if (withMoney) ...[
        StatTile(
          icon: Icons.eco,
          label: 'Tổng thu vụ này',
          value: s == null ? '—' : formatVnd(money(s['revenue_vnd'])),
          onTap: () => context.push('/reports'),
        ),
        StatTile(
          icon: Icons.bar_chart,
          label: 'Lợi nhuận vụ này',
          value: s == null ? '—' : formatVnd(money(s['profit_vnd'])),
          valueColor: s != null && money(s['profit_vnd']) < 0 ? AppColors.error : AppColors.textPrimary,
          onTap: () => context.push('/reports'),
        ),
      ],
      StatTile(
        icon: Icons.park,
        label: 'Diện tích',
        value: area == 0 ? '—' : '${formatNumber(area)} ha',
        onTap: () => context.go('/orchards'),
      ),
      if (!withMoney)
        StatTile(
          icon: Icons.forest_outlined,
          label: 'Số cây',
          value: formatNumber(trees),
          onTap: () => context.go('/orchards'),
        ),
      StatTile(
        icon: Icons.inventory_2,
        label: 'Sản lượng vụ này',
        iconColor: AppColors.warning,
        iconBackground: AppColors.warningSoft,
        value: kg == null ? '—' : _tons(kg),
        onTap: () => context.push('/harvests'),
      ),
    ]);
  }
}

/// Lối tắt; khi đang chọn một vườn thì mở đúng phần của vườn đó.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.scope, required this.withMoney});
  final String? scope;
  final bool withMoney;

  @override
  Widget build(BuildContext context) => ChipScrollRow(
      children: [
        ActionChip(
          avatar: const Icon(Icons.event_note, size: 18),
          label: const Text('Nhật ký'),
          onPressed: () => context.push(scope == null ? '/activities' : '/orchards/$scope/activities'),
        ),
        ActionChip(
          avatar: const Icon(Icons.timeline, size: 18),
          label: const Text('Mùa vụ'),
          onPressed: () => scope == null ? context.go('/orchards') : context.push('/orchards/$scope'),
        ),
        if (withMoney)
          ActionChip(
            avatar: const Icon(Icons.account_balance_wallet_outlined, size: 18),
            label: const Text('Thu chi'),
            onPressed: () => context.go('/finance'),
          ),
        ActionChip(
          avatar: const Icon(Icons.inventory_2_outlined, size: 18),
          label: const Text('Kho'),
          onPressed: () => context.push('/stock'),
        ),
      ],
    );
}

/// Giai đoạn cây của từng vườn; vườn chưa ghi gom thành một dòng nhắc.
class _StageRows extends StatelessWidget {
  const _StageRows({required this.orchards, required this.cycles});
  final List<Orchard> orchards;
  final Map<String, CropCycleInfo> cycles;

  static String _stageLine(CropCycleInfo? c) {
    if (c == null) return 'Chuẩn bị vào vụ';
    final stage = c.currentStageName ?? 'Chưa ghi giai đoạn';
    final end = c.currentStageExpectedEnd;
    return end == null ? stage : '$stage · đến ${formatDate(end)}';
  }

  @override
  Widget build(BuildContext context) {
    bool hasStage(Orchard o) => cycles[o.id]?.currentStageName != null;
    final staged = orchards.where(hasStage).toList();
    final unstaged = orchards.where((o) => !hasStage(o)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Vườn chưa ghi giai đoạn gom thành một dòng nhắc: trước đây mỗi vườn một dòng
      // "Chưa ghi giai đoạn", chiếm nửa màn hình mà không có thông tin.
      CollapsibleRows(
        children: [
          for (final o in staged)
            AppTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.spa_outlined, color: AppColors.primary),
              title: Text(o.name),
              subtitle: Text(_stageLine(cycles[o.id])),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/orchards/${o.id}'),
            ),
        ],
      ),
      if (unstaged.length == 1)
        AppTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.spa_outlined, color: AppColors.textSecondary),
          title: Text(unstaged.first.name),
          subtitle: Text(_stageLine(cycles[unstaged.first.id])),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/orchards/${unstaged.first.id}'),
        )
      else if (unstaged.length > 1)
        AppTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.edit_calendar_outlined, color: AppColors.warning),
          title: Text(
            staged.isEmpty ? 'Chưa vườn nào ghi giai đoạn' : '${unstaged.length} vườn chưa ghi giai đoạn',
          ),
          subtitle: Text(
            unstaged.map((o) => o.name).join(', '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go('/orchards'),
        ),
      if (unstaged.length > 1)
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text(
            'Mở từng vườn, bấm "Chuyển giai đoạn" để ghi cây đang ở giai đoạn nào.',
            style: AppText.muted,
          ),
        ),
    ]);
  }
}

/// Biểu đồ thu chi 6 tháng hoặc theo vụ.
class _QuickChart extends StatelessWidget {
  const _QuickChart({required this.months, required this.chart, required this.onChanged});
  final List<MonthPoint> months;
  final String chart;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            'Thống kê nhanh',
            action: 'Xem chi tiết',
            onAction: () => context.push('/reports'),
          ),
          Row(
            children: [
              const Spacer(),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: '6m', label: OneLineLabel('6 tháng')),
                  ButtonSegment(value: 'season', label: OneLineLabel('Vụ')),
                ],
                selected: {chart},
                onSelectionChanged: (v) => onChanged(v.first),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SoftCard(child: MonthBars(points: months)),
        ],
      );
}

/// Dòng hoạt động gần đây từ server: hoạt động (chi phí đã ghi nhận), phiếu bán (+), khoản thu/chi.
class _RecentTile extends ConsumerWidget {
  const _RecentTile({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = item['type'] as String;
    final isIn = item['direction'] == 'IN';
    final amount = item['amount_vnd'] == null ? null : money(item['amount_vnd']);
    final icon = switch (type) {
      'activity' => activityIcon(item['code'] as String? ?? 'OTHER'),
      'sale' => Icons.storefront,
      _ => isIn ? Icons.south_west : Icons.north_east,
    };
    final amountText = amount == null
        ? null
        : Text(
            '${isIn ? '+' : '-'}${formatVnd(amount)}',
            style: TextStyle(fontWeight: FontWeight.w700, color: isIn ? revenueColor : AppColors.textPrimary),
          );
    // Chữ lớn: số tiền xuống dòng dưới, để bên phải thì tên việc chỉ còn "Phu…".
    final large = isLargeText(context);
    return AppTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: Text(item['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          // Ngày đứng trước để tên vườn dài bị cắt thì vẫn đọc được ngày.
          [formatListDate(item['date'] as String), if (item['orchards'] != null) item['orchards'] as String].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (large) ?amountText,
      ]),
      trailing: large ? null : amountText,
      onTap: () => _open(context, ref, type, item['id'] as String),
    );
  }

  /// Mở đúng bảng chi tiết như ở màn danh sách. Bản ghi do máy khác ghi và chưa kịp đồng bộ về thì
  /// mở danh sách chứa nó.
  Future<void> _open(BuildContext context, WidgetRef ref, String type, String id) async {
    if (type == 'sale') {
      context.push('/sales/$id');
      return;
    }
    if (type == 'activity') {
      final entry = await ref.read(activityRepositoryProvider).findById(id);
      if (!context.mounted) return;
      entry == null ? context.push('/activities') : showActivitySheet(context, ref, entry);
      return;
    }
    final record = await ref.read(financeRepositoryProvider).watchOne(id).first;
    if (!context.mounted) return;
    record == null ? context.go('/finance') : openLedgerRecord(context, ref, record);
  }
}

/// Lời chào đầu Tổng quan (mockup): "Xin chào, Tuấn!" và nút chọn phạm vi (cả trang trại hoặc một vườn).
class _Greeting extends StatelessWidget {
  const _Greeting({required this.name, required this.scopeLabel, required this.onScope});
  final String name;
  final String scopeLabel;
  final VoidCallback onScope;

  @override
  Widget build(BuildContext context) {
    // Tên tiếng Việt: tên gọi là chữ cuối ("Nguyễn Văn Tuấn" → "Tuấn").
    final given = name.trim().isEmpty ? '' : name.trim().split(RegExp(r'\s+')).last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          given.isEmpty ? 'Xin chào!' : 'Xin chào, $given!',
          style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        const Text('Chúc bạn một ngày làm việc hiệu quả!', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        // Chọn phạm vi xem: trước đây bấm vào thẻ xanh, nay là nút riêng vì thẻ xanh mở báo cáo.
        Material(
          color: AppColors.greenSoft,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onScope,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.place_outlined, size: 18, color: AppColors.primary),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    scopeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                  ),
                ),
                const Icon(Icons.expand_more, size: 20, color: AppColors.primary),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

/// Thẻ xanh "Tổng chi phí tháng này": số tiền, % so với tháng trước, đường chi phí 6 tháng.
class _MonthCostCard extends StatelessWidget {
  const _MonthCostCard({required this.points, required this.onTap});
  final List<MonthPoint> points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final key = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final i = points.indexWhere((p) => p.month == key);
    final cur = i < 0 ? 0.0 : points[i].expense;
    final prev = i > 0 ? points[i - 1].expense : null;
    final pct = prev == null || prev == 0 ? null : (cur - prev) / prev * 100;
    return HeroGradientCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
              child: Text('Tổng chi phí tháng này', style: TextStyle(color: Colors.white, fontSize: AppText.body)),
            ),
            if (pct != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(pct >= 0 ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: Colors.white),
                  const SizedBox(width: 2),
                  Text(
                    '${formatNumber(pct.abs().round())}%',
                    style: const TextStyle(color: Colors.white, fontSize: AppText.caption, fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
          ]),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatVnd(cur),
              style: const TextStyle(color: Colors.white, fontSize: AppText.display, fontWeight: FontWeight.w700),
            ),
          ),
          if (pct != null)
            Text(
              'So với tháng trước ${formatVnd(prev!)}',
              style: const TextStyle(color: Colors.white, fontSize: AppText.caption),
            ),
          const SizedBox(height: 8),
          Sparkline(
            values: [for (final p in points) p.expense],
            semanticsLabel: 'Chi phí theo tháng: '
                '${[for (final p in points) 'tháng ${int.parse(p.month.split('-').last)} ${formatVnd(p.expense)}'].join(', ')}',
          ),
        ],
      ),
    );
  }
}

/// Thẻ xanh khi không xem được tiền (công nhân, chế độ đơn giản): tên phạm vi, diện tích, số cây.
class _AreaHeroCard extends StatelessWidget {
  const _AreaHeroCard({
    required this.title,
    required this.subtitle,
    required this.area,
    required this.trees,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final double area;
  final int trees;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: AppText.caption)),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: AppText.headline, fontWeight: FontWeight.w700)),
      ]),
    );
    return HeroGradientCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(title, style: const TextStyle(color: Colors.white, fontSize: AppText.headline, fontWeight: FontWeight.w700)),
            ),
            const Icon(Icons.expand_more, color: Colors.white),
          ]),
          Text(subtitle, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 14),
          Row(children: [
            stat('Diện tích', area == 0 ? '—' : '${formatNumber(area)} ha'),
            stat('Số cây', formatNumber(trees)),
          ]),
        ],
      ),
    );
  }
}

/// Thẻ chờ khi máy chưa tải xong dữ liệu trang trại lần đầu (mạng ruộng có thể chậm vài phút).
class _FirstLoadCard extends StatelessWidget {
  const _FirstLoadCard({required this.offline});
  final bool offline;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          if (offline)
            const Icon(Icons.cloud_off, size: 40, color: AppColors.textSecondary)
          else
            const SizedBox.square(dimension: 36, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(height: 12),
          Text(
            offline ? 'Chưa tải được dữ liệu trang trại' : 'Đang tải dữ liệu trang trại',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            offline
                ? 'Máy đang không có mạng. Khi có mạng, kéo màn hình xuống để tải lại.'
                : 'Lần đầu đăng nhập trên máy này cần tải vườn, việc và nhật ký về máy. Mạng yếu có thể mất vài phút.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ]),
      ),
    );
  }
}
