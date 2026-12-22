import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/chip_scroll_row.dart';

import '../../../core/export/file_export.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../guest/presentation/account_required.dart';
import '../../guest/presentation/guest_providers.dart';
import '../domain/finance.dart';
import 'extended_report_screen.dart';
import 'report_screen.dart';
import 'season_analytics_screen.dart';
import 'trends_screen.dart';
import '../../../core/widgets/page_width.dart';

/// Các tab của màn Báo cáo, theo thứ tự hiển thị. Dùng trong đường dẫn `/reports?tab=...`.
enum ReportTab {
  summary('Tổng hợp'),
  detail('Chi tiết'),
  seasons('Mùa vụ'),
  trends('Xu hướng');

  const ReportTab(this.label);
  final String label;

  /// Hai tab đầu xem theo kỳ (mùa vụ, tháng, quý, năm); hai tab sau tự lấy nhiều mùa vụ / 12 tháng.
  bool get usesPeriod => this == summary || this == detail;

  static ReportTab parse(String? name) => values.where((t) => t.name == name).firstOrNull ?? summary;
}

/// Một màn Báo cáo duy nhất (gom Báo cáo tài chính, Báo cáo mở rộng, So sánh mùa vụ, Xu hướng):
/// một bộ lọc vườn và kỳ dùng chung cho các tab, nút xuất file theo tab đang xem.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, this.initialTab = ReportTab.summary, this.orchardId});
  final ReportTab initialTab;
  final String? orchardId;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: ReportTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(() => setState(() {}));
  late String? _orchardId = widget.orchardId;
  FinancePeriod _period = FinancePeriod.season;

  // Mở lại /reports?tab=... khi màn đang mở (ví dụ từ thông báo xu hướng) dùng lại State cũ:
  // chuyển tab và vườn theo đường dẫn mới.
  @override
  void didUpdateWidget(ReportsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tabs.index = widget.initialTab.index;
    if (old.orchardId != widget.orchardId) _orchardId = widget.orchardId;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  ReportTab get _tab => ReportTab.values[_tabs.index];

  Future<void> _export() async {
    final f = await pickExportFormat(context);
    if (f == null || !mounted) return;
    final farm = ref.read(currentFarmProvider);
    final summary = _tab == ReportTab.summary;
    await downloadAndShare(
      context,
      ref,
      path: '/farms/${farm.id}/exports/${summary ? 'finance-report' : 'extended-report'}',
      query: {'period': _period.code, 'orchard_id': ?_orchardId},
      format: f,
      fallbackName: summary ? 'bao-cao-tai-chinh' : (_orchardId == null ? 'bao-cao-chi-tiet' : 'bao-cao-chi-tiet-vuon'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guest = ref.watch(isGuestProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Báo cáo'),
        actions: [
          if (_tab.usesPeriod && !guest) IconButton(tooltip: 'Xuất Excel/PDF', icon: const Icon(Icons.ios_share), onPressed: _export),
          if (_tab == ReportTab.seasons && !guest)
            TextButton(
              onPressed: () => context.push(_orchardId == null ? '/seasons' : '/seasons?orchard=$_orchardId'),
              child: const Text('Từng vụ'),
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          // Cuộn ngang thay vì chia đều: ở máy 360dp chia đều làm cắt chữ "Tổng hợp", "Xu hướng".
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final t in ReportTab.values) Tab(text: t.label)],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: pagePadding(context, top: 12, bottom: 0),
            // Vườn và kỳ trên cùng một hàng để phần báo cáo còn nhiều chỗ trên màn nhỏ;
            // chữ hệ thống lớn thì xếp dọc để "Mùa vụ" không bị cắt còn "Mùa".
            child: Builder(builder: (context) {
              final orchardField = DropdownButtonFormField<String?>(
                key: ValueKey('report-orchard-$_orchardId'),
                isExpanded: true,
                initialValue: _orchardId,
                decoration: const InputDecoration(isDense: true, labelText: 'Vườn'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Tất cả vườn')),
                  for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
                ],
                onChanged: (v) => setState(() => _orchardId = v),
              );
              // Kỳ báo cáo là hàng nút viên như mockup (Tháng này / Quý này / Năm nay), bấm một lần là đổi.
              final periodRow = ChipScrollRow(children: [
                for (final p in FinancePeriod.values)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: p == _period,
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: p == _period ? Colors.white : AppColors.textPrimary,
                      fontWeight: p == _period ? FontWeight.w700 : FontWeight.w500,
                    ),
                    onSelected: (_) => setState(() => _period = p),
                  ),
              ]);
              return Column(children: [
                orchardField,
                if (_tab.usesPeriod) ...[const SizedBox(height: 4), periodRow],
              ]);
            }),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                FinanceReportBody(
                  orchardId: _orchardId,
                  period: _period,
                  onOrchardSelected: (id) => setState(() => _orchardId = id),
                ),
                if (guest)
                  for (final t in ReportTab.values.skip(1)) AccountRequiredView(feature: 'Báo cáo ${t.label.toLowerCase()}')
                else ...[
                  ExtendedReportBody(orchardId: _orchardId, period: _period),
                  SeasonAnalyticsBody(orchardId: _orchardId),
                  TrendsBody(orchardId: _orchardId),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
