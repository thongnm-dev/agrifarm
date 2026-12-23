import 'package:flutter/foundation.dart' show mergeSort;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../guest/presentation/guest_providers.dart';
import '../../../app/theme.dart';
import '../../../core/database/app_database.dart' show LedgerRecord;
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/record_sheet.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/ledger_sheet.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../domain/activity.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

IconData activityIcon(String code) => switch (code) {
  'SPRAY' => Icons.water_drop_outlined,
  'FERTILIZE' => Icons.grass,
  'ROOT_TREATMENT' => Icons.healing_outlined,
  'PRUNE' => Icons.content_cut,
  'IRRIGATE' => Icons.shower_outlined,
  'WEED' => Icons.yard_outlined,
  'FLOWERING_PREPARATION' || 'FLOWER_INDUCTION' => Icons.local_florist_outlined,
  _ => Icons.event_note_outlined,
};

/// Màu biểu tượng theo loại hoạt động (mockup Nhật ký chăm sóc).
Color activityColor(String code) => switch (code) {
  'SPRAY' => const Color(0xFF2E9E5B),
  'FERTILIZE' => const Color(0xFF6A9E1F),
  'ROOT_TREATMENT' => const Color(0xFF8D6E63),
  'PRUNE' => const Color(0xFF1E7A2E),
  'IRRIGATE' => const Color(0xFF3D8BD9),
  'FLOWERING_PREPARATION' || 'FLOWER_INDUCTION' => const Color(0xFFD9728A),
  _ => AppColors.primary,
};

/// Một dòng nhật ký dạng dòng thời gian (mockup M1-4): biểu tượng màu trên đường dọc bên trái,
/// tên việc, ngày · vườn, vật tư đã dùng, số tiền canh phải. Chạm để xem / xác nhận / hủy.
class ActivityTimelineRow extends ConsumerWidget {
  const ActivityTimelineRow({super.key, required this.entry, this.showOrchard = true, this.first = false, this.last = false});
  final ActivityEntry entry;
  final bool showOrchard;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final cost = e.totalCost ?? e.provisionalCost;
    return _TimelineRow(
      icon: activityIcon(e.typeCode),
      color: activityColor(e.typeCode),
      title: e.typeName,
      place: [formatListDate(e.performedOn), if (showOrchard) e.orchardNames].join(' · '),
      summary: e.summary,
      amount: cost != null && cost > 0 ? '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}' : null,
      isDraft: e.isDraft,
      syncState: e.syncState,
      first: first,
      last: last,
      onTap: () => showActivitySheet(context, ref, e),
    );
  }
}

/// Một lần thu hoạch trên cùng dòng thời gian với hoạt động chăm sóc.
class HarvestTimelineRow extends ConsumerWidget {
  const HarvestTimelineRow({super.key, required this.record, this.showOrchard = true, this.first = false, this.last = false});
  final LedgerRecord record;
  final bool showOrchard;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = record;
    return _TimelineRow(
      icon: Icons.agriculture,
      color: AppColors.warningText,
      title: 'Thu hoạch',
      place: [formatListDate(r.occurredOn), if (showOrchard && r.subtitle.isNotEmpty) r.subtitle].join(' · '),
      amount: r.quantity == null ? null : '${formatQty(money(r.quantity))} kg',
      isDraft: r.status == 'DRAFT',
      syncState: SyncState.fromCode(r.syncState),
      first: first,
      last: last,
      onTap: () => openLedgerRecord(context, ref, r),
    );
  }
}

class _TimelineRow extends ConsumerWidget {
  const _TimelineRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.place,
    required this.isDraft,
    required this.syncState,
    required this.first,
    required this.last,
    required this.onTap,
    this.summary = '',
    this.amount,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String place;
  final String summary;
  final String? amount;
  final bool isDraft;
  final SyncState syncState;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const line = Color(0xFFDCE8D9);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 40,
            child: Column(children: [
              Container(width: 2, height: 12, color: first ? Colors.transparent : line),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 20),
              ),
              Expanded(child: Container(width: 2, color: last ? Colors.transparent : line)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(title, style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700))),
                  if (isDraft) const _Badge('Nháp', AppColors.warningText),
                  if (syncState != SyncState.synced && !ref.watch(isGuestProvider))
                    _Badge(
                      syncState == SyncState.pending ? 'Chờ đồng bộ' : 'Lỗi đồng bộ',
                      syncState == SyncState.pending ? AppColors.textSecondary : AppColors.error,
                    ),
                ]),
                const SizedBox(height: 2),
                Text(
                  place,
                  style: AppText.muted,
                ),
                if (summary.isNotEmpty)
                  Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppText.body)),
                if (amount != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      amount!,
                      style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Một dòng nhật ký (WF-25). Chạm để xem, xác nhận bản nháp hoặc hủy bản ghi sai.
/// [showOrchard] = false khi đã ở trong một vườn (tên vườn lặp lại trên mọi dòng là thừa).
class ActivityTile extends ConsumerWidget {
  const ActivityTile({super.key, required this.entry, this.showOrchard = true});
  final ActivityEntry entry;
  final bool showOrchard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final cost = e.totalCost ?? e.provisionalCost;
    return AppTile(
      margin: const EdgeInsets.only(bottom: 8),
      onTap: () => showActivitySheet(context, ref, e),
      minVerticalPadding: 12,
      leading: CircleAvatar(
        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
        child: Icon(activityIcon(e.typeCode), color: AppColors.primary),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(e.typeName, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          if (e.isDraft) const _Badge('Nháp', AppColors.warningText),
          if (e.syncState != SyncState.synced && !ref.watch(isGuestProvider))
            _Badge(
              e.syncState == SyncState.pending ? 'Chờ đồng bộ' : 'Lỗi đồng bộ',
              e.syncState == SyncState.pending ? AppColors.textSecondary : AppColors.error,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text([formatListDate(e.performedOn), if (showOrchard) e.orchardNames].join(' · ')),
          if (e.summary.isNotEmpty) Text(e.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
          if (cost != null && cost > 0)
            Text(
              '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
        ],
      ),
    );
  }
}

/// Chi tiết một hoạt động với thao tác xác nhận / hủy (chỉ chủ vườn và quản lý).
Future<void> showActivitySheet(BuildContext context, WidgetRef ref, ActivityEntry e) {
  final farm = ref.read(currentFarmProvider);
  final cost = e.totalCost ?? e.provisionalCost;
  final repo = ref.read(activityRepositoryProvider);
  return showRecordSheet(
    context,
    title: e.typeName,
    status: e.status,
    lines: [
      ('Ngày làm', formatDate(e.performedOn)),
      ('Vườn', e.orchardNames),
      if (e.summary.isNotEmpty) ('Đã dùng', e.summary.replaceAll(' · ', '\n')),
      if (canSeeMoney(farm.role) && cost != null && cost > 0)
        ('Chi phí', '${formatVnd(cost)}${e.totalCost == null ? ' (tạm tính)' : ''}'),
    ],
    canManage: canConfirm(farm.role),
    draftNote: 'Bản nháp chưa trừ kho và chưa tính vào chi phí. Kiểm tra lại rồi bấm Xác nhận.',
    onConfirm: () async {
      await ensureSeasonOpen(ref, e.orchardIds, e.performedOn);
      await repo.confirm(farm.id, e.id);
    },
    onCancel: (reason) async {
      if (e.status == 'CONFIRMED') await ensureSeasonOpen(ref, e.orchardIds, e.performedOn);
      await repo.cancel(farm.id, e.id, reason: reason);
    },
    onEdit: canWrite(farm.role) ? () => context.push('/activities/${e.id}/edit') : null,
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
    child: Text(
      text,
      style: TextStyle(fontSize: AppText.caption, color: color, fontWeight: FontWeight.w700),
    ),
  );
}

/// Khoảng ngày của bộ lọc nhật ký.
typedef _DateRange = ({String label, DateTime from, DateTime to});

/// Mã loại riêng cho thu hoạch: không phải loại hoạt động nhưng nằm chung dòng thời gian.
const _harvestType = '_HARVEST';

/// WF-25 Nhật ký chăm sóc và thu hoạch, lọc theo loại việc, vườn và khoảng ngày.
class ActivityLogScreen extends ConsumerStatefulWidget {
  const ActivityLogScreen({super.key, this.orchardId, this.title = 'Nhật ký chăm sóc'});
  final String? orchardId;
  final String title;

  @override
  ConsumerState<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends ConsumerState<ActivityLogScreen> {
  static const _page = 100;
  String? _type;
  int _limit = _page;
  late String? _orchardId = widget.orchardId;
  _DateRange? _range;

  /// Danh sách đang hiển thị (ActivityEntry hoặc LedgerRecord), giữ lại khi đổi bộ lọc để màn hình không chớp vòng xoay.
  List<Object>? _shown;

  void _setType(String? t) => setState(() {
    _type = t;
    _limit = _page;
  });

  static String _dateOf(Object row) => row is ActivityEntry ? row.performedOn : (row as LedgerRecord).occurredOn;

  Future<void> _pickRange(String choice) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _DateRange? r;
    switch (choice) {
      case '30':
        r = (label: '30 ngày qua', from: today.subtract(const Duration(days: 29)), to: today);
      case 'month':
        r = (label: 'Tháng này', from: DateTime(now.year, now.month), to: DateTime(now.year, now.month + 1, 0));
      case 'last':
        r = (label: 'Tháng trước', from: DateTime(now.year, now.month - 1), to: DateTime(now.year, now.month, 0));
      case 'custom':
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2015),
          lastDate: today,
          initialDateRange: _range == null
              ? null
              : DateTimeRange(start: _range!.from, end: _range!.to.isAfter(today) ? today : _range!.to),
          locale: const Locale('vi'),
        );
        if (picked == null || !mounted) return;
        r = (
          label: '${DateFormat('dd/MM/yy').format(picked.start)} - ${DateFormat('dd/MM/yy').format(picked.end)}',
          from: picked.start,
          to: picked.end,
        );
    }
    setState(() {
      _range = r;
      _limit = _page;
    });
  }

  void _clearFilters() => setState(() {
    _type = null;
    _range = null;
    _orchardId = widget.orchardId;
    _limit = _page;
  });

  @override
  Widget build(BuildContext context) {
    final query = (
      orchardId: _orchardId,
      typeCode: _type,
      from: _range == null ? null : isoDate(_range!.from),
      to: _range == null ? null : isoDate(_range!.to),
      limit: _limit,
    );
    // Hai nguồn cùng đọc _limit dòng mới nhất rồi trộn: _limit dòng đầu của danh sách trộn luôn đủ.
    final items = _type == _harvestType
        ? const AsyncData(<ActivityEntry>[])
        : ref.watch(diaryActivitiesProvider(query));
    final harvests = _type == null || _type == _harvestType
        ? ref.watch(diaryHarvestsProvider(query))
        : const AsyncData(<LedgerRecord>[]);
    final types = ref.watch(catalogKindProvider('activity_type')).value ?? const [];
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    if (items.hasValue && harvests.hasValue) {
      final merged = <Object>[...items.value!, ...harvests.value!];
      mergeSort(merged, compare: (a, b) => _dateOf(b).compareTo(_dateOf(a)));
      _shown = merged.take(_limit).toList();
    }
    final list = _shown;
    final filtered = _range != null || _orchardId != widget.orchardId || _type != null;
    return Scaffold(
      // Nhật ký của một vườn: ghi tên vườn lên tiêu đề vì các dòng không lặp lại tên vườn nữa.
      appBar: AppBar(
        title: Text(
          widget.orchardId == null
              ? widget.title
              : 'Nhật ký · ${ref.watch(orchardProvider(widget.orchardId!)).value?.name ?? ''}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ChipScrollRow(
              padding: pagePadding(context, top: 0, bottom: 0),
              children: [
                ChoiceChip(label: const Text('Tất cả'), selected: _type == null, onSelected: (_) => _setType(null)),
                for (final t in types)
                  ChoiceChip(label: Text(t.name), selected: _type == t.code, onSelected: (_) => _setType(t.code)),
                ChoiceChip(
                  label: const Text('Thu hoạch'),
                  selected: _type == _harvestType,
                  onSelected: (_) => _setType(_harvestType),
                ),
              ],
            ),
          ),
          Padding(
            padding: pagePadding(context, top: 0, bottom: 6),
            child: Row(children: [
              if (widget.orchardId == null && orchards.length > 1) ...[
                Expanded(
                  child: _FilterMenu(
                    icon: Icons.park_outlined,
                    label: orchards.where((o) => o.id == _orchardId).firstOrNull?.name ?? 'Tất cả vườn',
                    active: _orchardId != null,
                    options: [('', 'Tất cả vườn'), for (final o in orchards) (o.id, o.name)],
                    onSelected: (v) => setState(() {
                      _orchardId = v.isEmpty ? null : v;
                      _limit = _page;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: _FilterMenu(
                  icon: Icons.calendar_today_outlined,
                  label: _range?.label ?? 'Mọi ngày',
                  active: _range != null,
                  options: const [
                    ('', 'Mọi ngày'),
                    ('30', '30 ngày qua'),
                    ('month', 'Tháng này'),
                    ('last', 'Tháng trước'),
                    ('custom', 'Chọn khoảng ngày'),
                  ],
                  onSelected: _pickRange,
                ),
              ),
            ]),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (list == null) {
                  final error = items.error ?? harvests.error;
                  return error != null
                      ? LoadError(
                          what: 'nhật ký',
                          error: error,
                          onRetry: () {
                            ref.invalidate(diaryHarvestsProvider(query));
                            return ref.refresh(diaryActivitiesProvider(query).future);
                          },
                        )
                      : const Center(child: CircularProgressIndicator());
                }
                if (list.isEmpty) {
                  // Lọc theo vườn, ngày hoặc thu hoạch mà trống: chỉ cách bỏ lọc, không nói là chưa từng ghi.
                  if (filtered && (_range != null || _orchardId != widget.orchardId || _type == _harvestType)) {
                    return SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.filter_alt_off_outlined,
                        title: 'Không có bản ghi nào',
                        message: 'Không có việc nào khớp với bộ lọc đang chọn.',
                        action: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(140, 48)),
                          onPressed: _clearFilters,
                          child: const Text('Bỏ lọc'),
                        ),
                      ),
                    );
                  }
                  final typeName = types.where((t) => t.code == _type).firstOrNull?.name;
                  final query = {'type': ?_type, 'orchard': ?widget.orchardId};
                  return SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.event_note_outlined,
                      title: typeName == null ? 'Chưa có hoạt động' : 'Chưa ghi lần ${typeName.toLowerCase()} nào',
                      message: 'Ghi lại mỗi lần phun thuốc, bón phân để tính chi phí và thời gian cách ly.',
                      action: canWrite(ref.watch(currentFarmProvider).role)
                          ? FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                              onPressed: () => context.push(
                                Uri(path: '/activities/new', queryParameters: query.isEmpty ? null : query).toString(),
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text('Ghi hoạt động'),
                            )
                          : null,
                    ),
                  );
                }
                // Đủ một trang thì có thể còn bản cũ hơn: thêm nút tải tiếp ở cuối.
                final hasMore = list.length >= _limit;
                // Dựng dần khi cuộn (builder) thay vì dựng sẵn cả trăm thẻ.
                return ListView.builder(
                  padding: pagePadding(context, top: 8, bottom: 96),
                  itemCount: list.length + (hasMore ? 1 : 0),
                  itemBuilder: (context, i) => i < list.length
                      ? switch (list[i]) {
                          final LedgerRecord r => HarvestTimelineRow(
                            record: r,
                            showOrchard: widget.orchardId == null,
                            first: i == 0,
                            last: i == list.length - 1 && !hasMore,
                          ),
                          final e => ActivityTimelineRow(
                            entry: e as ActivityEntry,
                            showOrchard: widget.orchardId == null,
                            first: i == 0,
                            last: i == list.length - 1 && !hasMore,
                          ),
                        }
                      : Center(
                          child: TextButton.icon(
                            onPressed: () => setState(() => _limit += _page),
                            icon: const Icon(Icons.expand_more),
                            label: const Text('Xem bản cũ hơn'),
                          ),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Nút lọc mở danh sách chọn, dùng trên hàng bộ lọc của nhật ký.
class _FilterMenu extends StatelessWidget {
  const _FilterMenu({required this.icon, required this.label, required this.active, required this.options, required this.onSelected});
  final IconData icon;
  final String label;
  final bool active;
  final List<(String, String)> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: label,
    position: PopupMenuPosition.under,
    onSelected: onSelected,
    itemBuilder: (_) => [for (final (value, text) in options) PopupMenuItem(value: value, child: Text(text))],
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: active ? AppColors.greenSoft : null,
        border: Border.all(color: active ? AppColors.primary : AppColors.inputOutline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        // Chữ hệ thống lớn: bỏ biểu tượng và cho xuống dòng để tên vườn, khoảng ngày không bị cắt.
        if (!isLargeText(context)) ...[
          Icon(icon, size: 18, color: active ? AppColors.primary : AppColors.textSecondary),
          const SizedBox(width: 8),
        ],
        Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
        const Icon(Icons.arrow_drop_down),
      ]),
    ),
  );
}
