import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/transaction_form_screen.dart' show parseVndInput;
import '../../shared_providers.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

/// Hai phía của sổ công nợ, trùng tên đường dẫn API.
abstract final class LedgerSide {
  static const receivables = 'receivables';
  static const payables = 'payables';
}

bool _isReceivable(String side) => side == LedgerSide.receivables;

final ledgerSummaryProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, side) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(financeRepositoryProvider).ledgerSummary(farm.id, side);
});

final ledgerDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, ({String side, String partyId})>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(financeRepositoryProvider).ledgerDetail(farm.id, k.side, k.partyId);
});

/// Sổ công nợ: phải thu từ người mua, phải trả nhà cung cấp.
class LedgerScreen extends StatelessWidget {
  const LedgerScreen({super.key, this.initialSide = LedgerSide.receivables});
  final String initialSide;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialSide == LedgerSide.payables ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Công nợ'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Phải thu'),
              Tab(text: 'Phải trả'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _SummaryTab(side: LedgerSide.receivables),
            _SummaryTab(side: LedgerSide.payables),
          ],
        ),
      ),
    );
  }
}

class _SummaryTab extends ConsumerWidget {
  const _SummaryTab({required this.side});
  final String side;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ledgerSummaryProvider(side));
    final receivable = _isReceivable(side);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => LoadError(what: 'sổ công nợ', error: e, onRetry: () => ref.refresh(ledgerSummaryProvider(side).future)),
      data: (s) {
        final items = (s['items'] as List? ?? const []).cast<Map<String, dynamic>>();
        final overdue = money(s['overdue_vnd']);
        return RefreshIndicator(
          onRefresh: () => ref.refresh(ledgerSummaryProvider(side).future),
          child: ListView(
            padding: pagePadding(context),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(receivable ? 'Tổng còn phải thu' : 'Tổng còn phải trả'),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatVnd(money(s['outstanding_vnd'])),
                          style: const TextStyle(fontSize: AppText.display, fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (overdue > 0)
                        Text(
                          'Quá hạn: ${formatVnd(overdue)}',
                          style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    receivable
                        ? 'Không còn khoản phải thu. Phiếu bán đã xác nhận chưa thu đủ tiền sẽ hiện ở đây.'
                        : 'Không còn khoản phải trả. Phiếu nhập kho chọn "Mua chịu" sẽ hiện ở đây.',
                    style: const TextStyle(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final p in items) PartyBalanceTile(side: side, party: p),
            ],
          ),
        );
      },
    );
  }
}

String partySubtitle(Map<String, dynamic> p) {
  final open = (p['open_count'] as num?)?.toInt() ?? 0;
  return [
    '$open phiếu còn nợ',
    if (p['next_due_on'] != null) 'hạn gần nhất ${formatDate(p['next_due_on'] as String)}',
    if (p['next_due_on'] == null && p['oldest_open_on'] != null) 'từ ${formatDate(p['oldest_open_on'] as String)}',
  ].join(' · ');
}

class PartyBalanceTile extends StatelessWidget {
  const PartyBalanceTile({super.key, required this.side, required this.party});
  final String side;
  final Map<String, dynamic> party;

  @override
  Widget build(BuildContext context) {
    final overdue = money(party['overdue_vnd']) > 0;
    final id = party['party_id'] as String? ?? 'none';
    return AppTile(
      margin: const EdgeInsets.only(bottom: 8),
      leading: Icon(_isReceivable(side) ? Icons.person_outline : Icons.store_outlined),
      title: Text(party['party_name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
      // Số tiền ở hàng riêng để tên người mua/nhà cung cấp không bị ép xuống dòng.
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(partySubtitle(party)),
        const SizedBox(height: 2),
        Row(children: [
          Text(
            formatVnd(money(party['outstanding_vnd'])),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.body, color: overdue ? AppColors.error : AppColors.textPrimary),
          ),
          if (overdue) const Text('  · Quá hạn', style: TextStyle(color: AppColors.error, fontSize: AppText.caption)),
        ]),
      ]),
      onTap: () => context.push('/ledgers/$side/$id'),
    );
  }
}

/// Sổ chi tiết một người mua / nhà cung cấp: các phiếu và lịch sử thu/trả.
class PartyLedgerScreen extends ConsumerWidget {
  const PartyLedgerScreen({super.key, required this.side, required this.partyId});
  final String side;
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (side: side, partyId: partyId);
    final async = ref.watch(ledgerDetailProvider(key));
    final receivable = _isReceivable(side);
    final role = ref.watch(currentFarmProvider).role;
    return Scaffold(
      appBar: AppBar(title: Text(receivable ? 'Phải thu' : 'Phải trả')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'sổ công nợ', error: e, onRetry: () => ref.refresh(ledgerDetailProvider(key).future)),
        data: (d) {
          final party = (d['party'] as Map).cast<String, dynamic>();
          final docs = (d['documents'] as List? ?? const []).cast<Map<String, dynamic>>();
          final pays = (d['payments'] as List? ?? const []).cast<Map<String, dynamic>>();
          final outstanding = money(party['outstanding_vnd']);
          final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
          return ListView(
            padding: pagePadding(context, top: 8, bottom: 32),
            children: [
              Text(party['party_name'] as String? ?? '', style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w800)),
              if (party['phone'] != null) Text(party['phone'] as String),
              const SizedBox(height: 12),
              // Wrap: chữ lớn thì số tiền xuống dòng dưới, không ép nhãn thành một cột chữ cái.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(receivable ? 'Còn phải thu' : 'Còn phải trả'),
                    Text(formatVnd(outstanding), style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              if (money(party['overdue_vnd']) > 0)
                Text(
                  'Quá hạn ${formatVnd(money(party['overdue_vnd']))}',
                  style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                ),
              const SizedBox(height: 12),
              if (outstanding > 0 && canConfirm(role))
                FilledButton.icon(
                  onPressed: () => recordPayment(context, ref, side: side, partyId: partyId, outstanding: outstanding),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(receivable ? 'Ghi nhận thu tiền' : 'Ghi nhận trả tiền'),
                ),
              const SizedBox(height: 16),
              Text('Chứng từ', style: title),
              for (final doc in docs) _DocumentTile(side: side, doc: doc),
              const SizedBox(height: 16),
              Text(receivable ? 'Lịch sử thu tiền' : 'Lịch sử trả tiền', style: title),
              if (pays.isEmpty) const Text('Chưa có', style: TextStyle(color: AppColors.textSecondary)),
              for (final p in pays)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(formatListDate(p['paid_on'] as String)),
                  subtitle: p['notes'] == null ? null : Text(p['notes'] as String),
                  trailing: Text(formatVnd(money(p['amount_vnd']))),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({required this.side, required this.doc});
  final String side;
  final Map<String, dynamic> doc;

  @override
  Widget build(BuildContext context) {
    final outstanding = money(doc['outstanding_vnd']);
    final overdue = doc['overdue'] == true;
    return AppTile(
      title: Text(doc['title'] as String? ?? ''),
      // Số còn nợ ở dòng riêng: đặt bên phải thì ép tên chứng từ xuống 3 dòng trên máy nhỏ.
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          [
            formatListDate(doc['date'] as String),
            'tổng\u00A0${formatVnd(money(doc['total_vnd']))}',
            if (doc['due_on'] != null) 'hạn\u00A0${formatListDate(doc['due_on'] as String)}',
          ].join(' · '),
        ),
        const SizedBox(height: 2),
        Text(
          outstanding > 0 ? 'Còn ${formatVnd(outstanding)}${overdue ? ' · Quá hạn' : ''}' : 'Đã đủ',
          style: TextStyle(
            fontSize: AppText.body,
            fontWeight: FontWeight.w700,
            color: overdue ? AppColors.error : (outstanding > 0 ? AppColors.textPrimary : AppColors.primary),
          ),
        ),
      ]),
      onTap: _isReceivable(side) ? () => context.push('/sales/${doc['id']}') : null,
    );
  }
}

/// Hộp thoại ghi một lần thu/trả. Số tiền mặc định là toàn bộ số còn nợ; server phân bổ vào phiếu cũ nhất trước.
Future<void> recordPayment(
  BuildContext context,
  WidgetRef ref, {
  required String side,
  required String partyId,
  required double outstanding,
}) async {
  final receivable = _isReceivable(side);
  final amount = TextEditingController(text: formatVndInput(outstanding));
  final notes = TextEditingController();
  var date = DateTime.now();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ControllerScope(controllers: [amount, notes], child: StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        scrollable: true,
        title: Text(receivable ? 'Ghi nhận thu tiền' : 'Ghi nhận trả tiền'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: const [VndInputFormatter()],
                decoration: InputDecoration(labelText: 'Số tiền', suffixText: 'đ', helperText: 'Còn nợ ${formatVnd(outstanding)}'),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () async {
                final d = await showDatePicker(
                  context: ctx,
                  initialDate: date,
                  firstDate: DateTime(2015),
                  lastDate: DateTime.now(),
                  locale: const Locale('vi'),
                );
                if (d != null) setLocal(() => date = d);
              },
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Ngày', suffixIcon: Icon(Icons.calendar_today)),
                child: Text(DateFormat('dd/MM/yyyy').format(date)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notes,
              decoration: const InputDecoration(labelText: 'Ghi chú'),
            ),
            const SizedBox(height: 8),
            Text(
              receivable ? 'Tiền thu được trừ vào phiếu bán cũ nhất trước.' : 'Tiền trả được trừ vào phiếu đến hạn sớm nhất trước.',
              style: AppText.muted,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    )),
  );
  final value = parseVndInput(amount.text);
  final note = notes.text.trim();
  if (ok != true || !context.mounted) return;
  if (value == null || value <= 0 || value > outstanding) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Số tiền phải lớn hơn 0 và không quá ${formatVnd(outstanding)}')));
    return;
  }
  final farm = ref.read(currentFarmProvider);
  try {
    await ref
        .read(financeRepositoryProvider)
        .recordLedgerPayment(farm.id, side, partyId, amount: value, paidOn: isoDate(date), notes: note.isEmpty ? null : note);
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.isNetwork ? 'Cần có mạng để ghi thu, trả công nợ.' : e.message)));
    }
    return;
  }
  ref.invalidate(ledgerDetailProvider((side: side, partyId: partyId)));
  ref.invalidate(ledgerSummaryProvider(side));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã ghi ${formatVnd(value)}')));
  // Phiếu bán trên máy cập nhật số đã thu sau khi đồng bộ.
  if (receivable) await syncNow(ref, context);
}
