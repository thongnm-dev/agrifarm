import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';

enum _Tab { all, income, expense }

/// WF-10 Thu chi: tổng theo kỳ (chỉ bản đã xác nhận), tiền mua nhập kho tách riêng,
/// danh sách khoản thu/chi ghi tay và phiếu bán. Chi phí vật tư và nhân công xem ở báo cáo và nhật ký.
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  String? _orchardId;
  FinancePeriod _period = FinancePeriod.season;
  _Tab _tab = _Tab.all;

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    if (!canSeeMoney(farm.role)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'Không có quyền xem thu chi',
        message: 'Vai trò công nhân không xem được số tiền. Hãy liên hệ chủ vườn.',
      );
    }
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final key = (orchardId: _orchardId, period: _period.code);
    final summary = ref.watch(financeSummaryProvider(key));
    final txns = ref.watch(ledgerProvider((kind: LedgerKind.financeTxn, orchardId: _orchardId))).value ?? const [];
    final sales = ref.watch(ledgerProvider((kind: LedgerKind.sale, orchardId: _orchardId))).value ?? const [];
    final rows = [
      ...txns.where((r) => _tab == _Tab.all || (r.direction == 'IN') == (_tab == _Tab.income)),
      if (_tab != _Tab.expense) ...sales,
    ]..sort((a, b) => b.occurredOn.compareTo(a.occurredOn));

    return RefreshIndicator(
      onRefresh: () async {
        await syncNow(ref, context);
        ref.invalidate(financeSummaryProvider(key));
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _orchardId,
                  decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.park_outlined)),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Tất cả vườn')),
                    for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
                  ],
                  onChanged: (v) => setState(() => _orchardId = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          PeriodChips(value: _period, onChanged: (p) => setState(() => _period = p)),
          const SizedBox(height: 8),
          summary.when(
            loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Card(child: ListTile(leading: const Icon(Icons.error_outline), title: Text('$e'))),
            data: (c) => c == null
                ? const Card(
                    child: ListTile(
                      leading: Icon(Icons.cloud_off),
                      title: Text('Chưa có số liệu'),
                      subtitle: Text('Tổng thu chi do máy chủ tính. Hãy kết nối mạng để tải lần đầu.'),
                    ),
                  )
                : SummaryCard(
                    data: c,
                    onStock: () => context.push('/stock'),
                    onDrafts: () => context.push('/activities'),
                  ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final t in _Tab.values)
                ChoiceChip(
                  label: Text(switch (t) {
                    _Tab.all => 'Tất cả',
                    _Tab.income => 'Thu',
                    _Tab.expense => 'Chi',
                  }),
                  selected: _tab == t,
                  onSelected: (_) => setState(() => _tab = t),
                ),
              ActionChip(
                avatar: const Icon(Icons.bar_chart, size: 18),
                label: const Text('Báo cáo'),
                onPressed: () => context.push('/finance/report'),
              ),
              ActionChip(
                avatar: const Icon(Icons.analytics_outlined, size: 18),
                label: const Text('Báo cáo mở rộng'),
                onPressed: () => context.push('/finance/extended'),
              ),
              ActionChip(
                avatar: const Icon(Icons.insights_outlined, size: 18),
                label: const Text('So sánh mùa vụ'),
                onPressed: () => context.push('/analytics/seasons'),
              ),
              ActionChip(
                avatar: const Icon(Icons.show_chart, size: 18),
                label: const Text('Xu hướng'),
                onPressed: () => context.push('/analytics/trends'),
              ),
              ActionChip(
                avatar: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: const Text('Trợ lý AI'),
                onPressed: () => context.push('/assistant'),
              ),
              ActionChip(
                avatar: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                label: const Text('Công nợ'),
                onPressed: () => context.push('/ledgers'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Chưa có khoản thu/chi ghi tay hoặc phiếu bán. Chi phí vật tư và nhân công được ghi từ nhật ký chăm sóc.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          for (final r in rows)
            LedgerTile(record: r, onTap: r.kind == LedgerKind.sale ? () => context.push('/sales/${r.id}') : null),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/finance/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('Ghi thu/chi'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/purchases/new'),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Nhập kho'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/sales/new${_orchardId == null ? '' : '?orchard=$_orchardId'}'),
            icon: const Icon(Icons.storefront),
            label: const Text('Tạo phiếu bán'),
          ),
        ],
      ),
    );
  }
}
