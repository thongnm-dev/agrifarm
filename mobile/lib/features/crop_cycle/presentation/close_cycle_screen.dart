import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/quick_date_field.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../domain/crop_cycle.dart';

/// Chốt mùa vụ đang mở của một vườn. Mỗi vườn chỉ có một vụ mở, nên phải chốt vụ cũ mới tạo được vụ sau.
/// Cho xem lại số liệu và bản nháp còn sót trước khi khóa sổ, vì chốt rồi không mở lại được.
class CloseCycleScreen extends ConsumerStatefulWidget {
  const CloseCycleScreen({super.key, required this.orchardId});
  final String orchardId;

  @override
  ConsumerState<CloseCycleScreen> createState() => _CloseCycleScreenState();
}

class _CloseCycleScreenState extends ConsumerState<CloseCycleScreen> {
  DateTime _end = DateTime.now();
  bool _saving = false;

  Future<void> _close(CropCycleInfo cycle, String orchardName) async {
    final end = isoDate(_end);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text('Chốt ${cycle.name}?'),
        content: Text('Sổ của $orchardName đến hết ngày ${formatDate(end)} sẽ được khóa. Chốt rồi không mở lại được.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Chưa chốt')),
          FilledButton(style: dialogButtonStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('Chốt')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    await ref
        .read(cropCycleRepositoryProvider)
        .closeCycle(farmId: ref.read(currentFarmProvider).id, cycle: cycle, endDate: end);
    if (!mounted) return;
    showSnack(context, 'Đã chốt ${cycle.name}. Bấm "Tạo mùa vụ" khi vào vụ mới.', success: true);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cycles = ref.watch(cropCyclesProvider(widget.orchardId));
    final cycle = cycles.value?.where((c) => c.isOpen).firstOrNull;
    final orchard = ref.watch(orchardProvider(widget.orchardId)).value;
    if (cycle == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chốt mùa vụ')),
        body: Center(
          child: cycles.isLoading ? const CircularProgressIndicator() : const Text('Vườn không có mùa vụ đang mở'),
        ),
      );
    }
    final start = DateTime.parse(cycle.startDate);
    final today = DateTime.now();
    final validDate = isoDate(_end).compareTo(cycle.startDate) >= 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Chốt mùa vụ')),
      body: ListView(
        padding: pagePadding(context, top: 8),
        children: [
          Text(cycle.name, style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
          Text(
            [?orchard?.name, 'từ ${formatDate(cycle.startDate)}'].join(' · '),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          QuickDateField(
            label: 'Ngày kết thúc vụ',
            value: _end,
            firstDate: start.isAfter(today) ? today : start,
            onChanged: (d) => setState(() => _end = d),
          ),
          if (!validDate)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Ngày kết thúc phải từ ${formatDate(cycle.startDate)} trở đi',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          const SizedBox(height: 16),
          _SeasonFigures(orchardId: widget.orchardId),
          if (validDate) _DraftWarning(cycle: cycle, end: isoDate(_end)),
          const SizedBox(height: 8),
          SoftCard(
            color: AppColors.surfaceMuted,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Sau khi chốt', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              _Point(
                Icons.lock_outline,
                'Không ghi thêm hay sửa được các việc, thu hoạch, thu chi của vườn đến hết ngày ${formatDate(isoDate(_end))}.',
              ),
              const _Point(Icons.assessment_outlined, 'Số liệu của vụ vẫn xem được trong báo cáo.'),
              const _Point(Icons.event_available, 'Vườn chuyển sang "Chuẩn bị" và tạo được mùa vụ mới.'),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        children: [
          FilledButton(
            onPressed: _saving || !validDate ? null : () => _close(cycle, orchard?.name ?? 'vườn'),
            child: const Text('Chốt mùa vụ'),
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 20, color: AppColors.textSecondary),
      const SizedBox(width: 10),
      Expanded(child: Text(text)),
    ]),
  );
}

/// Sản lượng, doanh thu, chi phí, lợi nhuận của vụ đến nay (cùng số với Tổng quan của vườn).
class _SeasonFigures extends ConsumerWidget {
  const _SeasonFigures({required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardDataProvider((orchardId: orchardId, chart: 'season')));
    if (data.isLoading && !data.hasValue) {
      return const SoftCard(child: Center(child: CircularProgressIndicator()));
    }
    final d = data.value?.value;
    if (d == null) {
      return const SoftCard(
        child: Text(
          'Chưa tải được số liệu của vụ. Bạn vẫn chốt được, số liệu sẽ có trong báo cáo khi có mạng.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    final sum = FinanceSummary.fromJson((d['summary'] as Map).cast<String, dynamic>());
    final kg = money(d['harvest_kg']);
    final rows = [
      ('Sản lượng', kg > 0 ? '${formatNumber(kg)} kg' : 'Chưa ghi thu hoạch', AppColors.textPrimary),
      ('Doanh thu', formatVnd(sum.revenue), AppColors.textPrimary),
      ('Chi phí', formatVnd(sum.expense), AppColors.textPrimary),
      ('Lợi nhuận', formatVnd(sum.profit), sum.profit < 0 ? AppColors.error : AppColors.successText),
    ];
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Số liệu của vụ đến nay', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final (label, value, color) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
              Text(value, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppText.titleSmall, color: color)),
            ]),
          ),
      ]),
    );
  }
}

/// Bản nháp trong vụ chưa được xác nhận: chốt xong thì không xác nhận được nữa và không vào số liệu.
class _DraftWarning extends ConsumerStatefulWidget {
  const _DraftWarning({required this.cycle, required this.end});
  final CropCycleInfo cycle;
  final String end;

  @override
  ConsumerState<_DraftWarning> createState() => _DraftWarningState();
}

class _DraftWarningState extends ConsumerState<_DraftWarning> {
  int _drafts = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_DraftWarning old) {
    super.didUpdateWidget(old);
    if (old.end != widget.end) _load();
  }

  Future<void> _load() async {
    final c = widget.cycle;
    final end = widget.end;
    final n = await ref.read(cropCycleRepositoryProvider).draftsInSeason(c.orchardId, c.startDate, end);
    if (mounted && end == widget.end) setState(() => _drafts = n);
  }

  @override
  Widget build(BuildContext context) {
    if (_drafts == 0) return const SizedBox.shrink();
    return SoftCard(
      color: AppColors.warningSoft,
      onTap: () async {
        await context.push('/orchards/${widget.cycle.orchardId}/activities');
        await _load();
      },
      child: Row(children: [
        const Icon(Icons.warning_amber, color: AppColors.warningText),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Còn $_drafts bản nháp trong vụ chưa xác nhận. Hãy xác nhận trước khi chốt, nếu không sẽ không được tính vào vụ này.',
            style: const TextStyle(color: AppColors.warningText),
          ),
        ),
        const Icon(Icons.chevron_right, color: AppColors.warningText),
      ]),
    );
  }
}
