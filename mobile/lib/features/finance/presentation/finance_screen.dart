import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';
import 'ledger_sheet.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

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
    final guest = ref.watch(isGuestProvider);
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
      // Phần đầu dựng sẵn; danh sách khoản thu chi (tới vài trăm dòng) dựng dần khi cuộn.
      // Nút ghi thu/chi, nhập kho, tạo phiếu bán đặt trên danh sách để không bị đẩy xuống cuối.
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: pagePadding(context, top: 8, bottom: 0),
            sliver: SliverList.list(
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
                  error: (e, _) => LoadError(what: 'số liệu thu chi', error: e, onRetry: () => ref.refresh(financeSummaryProvider(key).future), compact: true),
                  data: (c) => c == null
                      ? LoadError(
                          what: 'số liệu thu chi',
                          error: null,
                          onRetry: () => ref.refresh(financeSummaryProvider(key).future),
                          compact: true,
                        )
                      : SummaryCard(
                          data: c,
                          onStock: () => context.push('/stock'),
                          onDrafts: () => context.push('/activities'),
                        ),
                ),
                const SizedBox(height: 12),
                // Lối vào báo cáo, công nợ và trợ lý tách riêng khỏi bộ lọc Thu/Chi của danh sách bên dưới.
                AppTile(
                  leading: const Icon(Icons.bar_chart),
                  title: const Text('Báo cáo'),
                  subtitle: Text(guest ? 'Chi phí, doanh thu, lợi nhuận' : 'Tổng hợp, chi tiết, so sánh mùa vụ, xu hướng'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Uri(path: '/reports', queryParameters: {'orchard': ?_orchardId}).toString()),
                ),
                if (!guest)
                AppTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Công nợ'),
                  subtitle: const Text('Người mua còn nợ, nợ nhà cung cấp'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/ledgers'),
                ),
                if (!guest)
                AppTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Trợ lý rà soát dữ liệu'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/assistant'),
                ),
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
                const SizedBox(height: 16),
                Text(
                  'Khoản thu chi và phiếu bán',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ChipScrollRow(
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
              ],
            ),
          ),
          SliverPadding(
            padding: pagePadding(context, top: 0, bottom: 120),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final r = rows[i];
                return LedgerTile(record: r, onTap: () => openLedgerRecord(context, ref, r));
              },
            ),
          ),
        ],
      ),
    );
  }
}
