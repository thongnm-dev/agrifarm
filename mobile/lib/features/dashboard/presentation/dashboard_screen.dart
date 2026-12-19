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

/// Phạm vi đang xem trên Tổng quan: null = Tất cả vườn. Nhớ trong phiên làm việc.
final dashboardScopeProvider = NotifierProvider<_Scope, String?>(_Scope.new);

class _Scope extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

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
    final scope = ref.watch(dashboardScopeProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final selected = orchards.where((o) => o.id == scope).firstOrNull;
    final inScope = selected == null ? orchards : [selected];
    final area = inScope.fold<double>(0, (sum, o) => sum + (double.tryParse(o.areaHa ?? '') ?? 0));
    final trees = inScope.fold<int>(0, (sum, o) => sum + o.treeCount);
    final cycles = ref.watch(openCyclesProvider).value ?? const <String, CropCycleInfo>{};
    bool hasStage(Orchard o) => cycles[o.id]?.currentStageName != null;
    final staged = inScope.where(hasStage).toList();
    final unstaged = inScope.where((o) => !hasStage(o)).toList();
    final localRecent = ref.watch(activitiesProvider((orchardId: scope, typeCode: null, limit: 5))).value ?? const [];
    final dash = ref.watch(dashboardDataProvider((orchardId: scope, chart: _chart)));
    final data = dash.value;
    final summaryJson = data?.value['summary'] as Map<String, dynamic>?;
    final months = ((data?.value['monthly'] as List?) ?? const []).cast<Map<String, dynamic>>().map(MonthPoint.fromJson).toList();
    final recent = ((data?.value['recent'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final drafts = (data?.value['draft_count'] as num?)?.toInt() ?? localRecent.where((e) => e.isDraft).length;
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => _pickScope(orchards),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          selected?.name ?? farm.name,
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const Icon(Icons.expand_more, color: Colors.white),
                    ],
                  ),
                  Text(
                    firstLoad
                        ? 'Đang tải dữ liệu…'
                        : selected == null ? 'Tất cả vườn · ${orchards.length} vườn' : selected.displayStatus.label,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _Stat(label: 'Diện tích', value: area == 0 ? '—' : '${formatNumber(area)} ha'),
                      _Stat(label: 'Số cây', value: formatNumber(trees)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Lần đầu đăng nhập trên máy này: dữ liệu chưa tải về, đừng hiện "0 vườn", "Chưa có việc".
          if (firstLoad)
            _FirstLoadCard(offline: offline)
          else ...[
          // Trang trại mới: các bước nên làm đầu tiên (tự ẩn khi xong).
          if (orchards.isNotEmpty && canConfirm(farm.role) && !simple) const GettingStartedCard(),
          // Thứ tự: việc hôm nay/quá hạn trước (việc cần làm ngay), rồi lối tắt, thời tiết, cảm biến, tiền.
          UpcomingTasksCard(orchardId: scope),
          const SizedBox(height: 8),
          // Lối tắt; khi đang chọn một vườn thì mở đúng phần của vườn đó.
          if (!simple)
          ChipScrollRow(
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
          ),
          const SizedBox(height: 4),
          if (scope == null)
            const FarmWeatherCard()
          else
            OrchardWeatherCard(orchardId: scope, hasLocation: selected?.hasLocation ?? false),
          if (scope == null) const FarmMoistureCard() else OrchardIotCard(orchardId: scope),
          if (withMoney && summaryJson != null)
            SummaryCard(
              data: Cached(FinanceSummary.fromJson(summaryJson), data!.fetchedAt, stale: data.stale),
              detailed: false,
              onStock: () => context.push('/stock'),
              onDrafts: () => context.push('/activities'),
            )
          else if (drafts > 0)
            AppTile(
              leading: const Icon(Icons.edit_note, color: AppColors.warning),
              title: Text('$drafts bản nháp chưa xác nhận'),
              subtitle: const Text('Bản nháp không được tính vào chi phí và tồn kho'),
              onTap: () => context.push('/activities'),
            ),
          if (withMoney && data == null && !dash.isLoading)
            const Card(
              child: ListTile(
                leading: Icon(Icons.cloud_off),
                title: Text('Chưa có số liệu thu chi'),
                subtitle: Text('Kết nối mạng để tải tổng thu chi mùa vụ.'),
              ),
            ),
          const SizedBox(height: 12),
          Text('Giai đoạn hiện tại', style: title),
          const SizedBox(height: 4),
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
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          if (orchards.isEmpty && canConfirm(farm.role))
            AppTile(
              leading: const Icon(Icons.add_circle_outline, color: AppColors.primary),
              title: const Text('Thêm vườn đầu tiên'),
              onTap: () => context.push('/orchards/new'),
            ),
          if (withMoney && months.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text('Chi phí & doanh thu', style: title)),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: const [
                    ButtonSegment(value: '6m', label: OneLineLabel('6 tháng')),
                    ButtonSegment(value: 'season', label: OneLineLabel('Vụ')),
                  ],
                  selected: {_chart},
                  onSelectionChanged: (v) => setState(() => _chart = v.first),
                ),
              ],
            ),
            const SizedBox(height: 8),
            MonthBars(points: months),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Text('Hoạt động gần đây', style: title)),
              TextButton(
                onPressed: () => context.push(scope == null ? '/activities' : '/orchards/$scope/activities'),
                child: const Text('Xem tất cả'),
              ),
            ],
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

  static String _stageLine(CropCycleInfo? c) {
    if (c == null) return 'Chuẩn bị vào vụ';
    final stage = c.currentStageName ?? 'Chưa ghi giai đoạn';
    final end = c.currentStageExpectedEnd;
    return end == null ? stage : '$stage · đến ${formatDate(end)}';
  }
}

/// Dòng hoạt động gần đây từ server: hoạt động (chi phí đã ghi nhận), phiếu bán (+), khoản thu/chi.
class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final type = item['type'] as String;
    final isIn = item['direction'] == 'IN';
    final amount = item['amount_vnd'] == null ? null : money(item['amount_vnd']);
    final icon = switch (type) {
      'activity' => activityIcon(item['code'] as String? ?? 'OTHER'),
      'sale' => Icons.storefront,
      _ => isIn ? Icons.south_west : Icons.north_east,
    };
    return AppTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: Text(item['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [if (item['orchards'] != null) item['orchards'] as String, formatDate(item['date'] as String)].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: amount == null
          ? null
          : Text(
              '${isIn ? '+' : '-'}${formatVnd(amount)}',
              style: TextStyle(fontWeight: FontWeight.w700, color: isIn ? revenueColor : AppColors.textPrimary),
            ),
      onTap: type == 'sale' ? () => context.push('/sales/${item['id']}') : null,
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
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
