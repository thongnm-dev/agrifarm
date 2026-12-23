import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/finance_widgets.dart';
import '../../finance/presentation/ledger_sheet.dart';
import '../../shared_providers.dart';

/// Khối Thu hoạch của chi tiết vườn (WF-05): sản lượng mùa vụ, các lần thu hoạch và phiếu bán.
class HarvestSection extends ConsumerWidget {
  const HarvestSection({super.key, required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(currentFarmProvider);
    final withMoney = canSeeMoney(farm.role);
    final cycle = ref.watch(openCyclesProvider).value?[orchardId];
    final yieldData = cycle == null ? null : ref.watch(cycleYieldProvider(cycle.id)).value;
    final harvests = ref.watch(ledgerProvider((kind: LedgerKind.harvest, orchardId: orchardId))).value ?? const [];
    final sales = withMoney
        ? ref.watch(ledgerProvider((kind: LedgerKind.sale, orchardId: orchardId))).value ?? const []
        : const [];
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final y = yieldData?.value;
    final totalKg = money(y?['total_kg']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Thu hoạch', style: title)),
            TextButton(onPressed: () => context.push('/harvests/new?orchard=$orchardId'), child: const Text('Ghi thu hoạch')),
          ],
        ),
        if (y != null && totalKg > 0)
          Row(
            children: [
              _YieldTile('Năng suất TB', y['kg_per_tree'] == null ? '—' : '${formatQty(money(y['kg_per_tree']))} kg/cây'),
              const SizedBox(width: 8),
              _YieldTile('Tổng sản lượng', '${formatQty(totalKg)} kg'),
              const SizedBox(width: 8),
              _YieldTile('Số lần thu', '${y['harvest_count'] ?? 0}'),
            ],
          )
        else if (cycle != null)
          const Text('Mùa vụ chưa có lần thu hoạch đã xác nhận.', style: TextStyle(color: AppColors.textSecondary)),
        if (y != null && totalKg > 0 && y['kg_per_tree'] == null)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Ghi số cây đang cho trái ở màn Sửa vườn để tính năng suất kg/cây.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        const SizedBox(height: 8),
        // Danh sách là các lần gần nhất, có thể thuộc vụ trước: ghi rõ để không mâu thuẫn với dòng "chưa có" ở trên.
        if (harvests.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('Các lần thu hoạch gần đây', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        for (final h in harvests.take(3)) LedgerTile(record: h, showMoney: false, showOrchard: false, onTap: () => openLedgerRecord(context, ref, h)),
        if (harvests.length > 3)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push('/harvests?orchard=$orchardId'),
              child: Text(_moreLabel(harvests.length, harvests.where((h) => h.status == 'DRAFT').length)),
            ),
          ),
        if (withMoney) ...[
          if (sales.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 6),
              child: Text('Phiếu bán gần đây', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          for (final s in sales.take(3)) LedgerTile(record: s, showOrchard: false, onTap: () => context.push('/sales/${s.id}')),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/sales/new?orchard=$orchardId'),
              icon: const Icon(Icons.storefront),
              label: const Text('Tạo phiếu bán'),
            ),
          ),
        ],
      ],
    );
  }
}

String _moreLabel(int total, int drafts) =>
    'Xem tất cả $total lần thu hoạch${drafts > 0 ? ' ($drafts bản nháp)' : ''}';

class _YieldTile extends StatelessWidget {
  const _YieldTile(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            FittedBox(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          ],
        ),
      ),
    ),
  );
}
