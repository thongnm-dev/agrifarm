import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/empty_state.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/finance_widgets.dart';
import '../../finance/presentation/ledger_sheet.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../../core/widgets/page_width.dart';

/// Tất cả các lần thu hoạch (chi tiết vườn chỉ hiện 3 lần gần nhất), để xem lại và xác nhận bản nháp cũ.
class HarvestListScreen extends ConsumerStatefulWidget {
  const HarvestListScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<HarvestListScreen> createState() => _HarvestListScreenState();
}

class _HarvestListScreenState extends ConsumerState<HarvestListScreen> {
  late String? _orchardId = widget.orchardId;
  bool _draftsOnly = false;

  @override
  Widget build(BuildContext context) {
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final all = ref.watch(ledgerProvider((kind: LedgerKind.harvest, orchardId: _orchardId))).value ?? const [];
    final drafts = all.where((h) => h.status == 'DRAFT').length;
    final rows = _draftsOnly ? all.where((h) => h.status == 'DRAFT').toList() : all;
    final confirmedKg = all.where((h) => h.status == 'CONFIRMED').fold<double>(0, (s, h) => s + money(h.quantity));

    return Scaffold(
      appBar: AppBar(title: const Text('Các lần thu hoạch')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(_orchardId == null ? '/harvests/new' : '/harvests/new?orchard=$_orchardId'),
        icon: const Icon(Icons.add),
        label: const Text('Ghi thu hoạch'),
      ),
      body: ListView(
        padding: pagePadding(context, top: 8, bottom: 96),
        children: [
          if (orchards.length > 1)
            ChipScrollRow(
              children: [
                ChoiceChip(
                  label: const Text('Tất cả vườn'),
                  selected: _orchardId == null,
                  onSelected: (_) => setState(() => _orchardId = null),
                ),
                for (final o in orchards)
                  ChoiceChip(
                    label: Text(o.name),
                    selected: _orchardId == o.id,
                    onSelected: (_) => setState(() => _orchardId = o.id),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          if (all.isNotEmpty)
            Text(
              '${all.length} lần · đã xác nhận ${formatQty(confirmedKg)} kg',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          if (drafts > 0) ...[
            const SizedBox(height: 8),
            Card(
              color: AppColors.warning.withValues(alpha: 0.1),
              margin: EdgeInsets.zero,
              child: SwitchListTile(
                value: _draftsOnly,
                onChanged: (v) => setState(() => _draftsOnly = v),
                title: Text('$drafts bản nháp chưa xác nhận'),
                subtitle: const Text('Chỉ hiện bản nháp'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (final h in rows) LedgerTile(record: h, showMoney: false, onTap: () => openLedgerRecord(context, ref, h)),
          if (all.isEmpty)
            const EmptyState(
              icon: Icons.agriculture,
              title: 'Chưa có lần thu hoạch nào',
              message: 'Bấm "Ghi thu hoạch" mỗi lần hái để theo dõi sản lượng từng vườn.',
            ),
        ],
      ),
    );
  }
}
