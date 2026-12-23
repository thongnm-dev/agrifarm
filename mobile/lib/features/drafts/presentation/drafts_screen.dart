import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/page_width.dart';
import '../../activity/presentation/activity_list.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_widgets.dart';
import '../../finance/presentation/ledger_sheet.dart';
import '../../inventory/presentation/purchases_screen.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_filter_field.dart';
import '../../orchard/presentation/orchard_providers.dart';
import 'drafts_providers.dart';

/// Mọi bản nháp chưa xác nhận, gom theo loại; chạm để sửa, xác nhận hoặc xóa.
class DraftsScreen extends ConsumerStatefulWidget {
  const DraftsScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends ConsumerState<DraftsScreen> {
  late String? _orchardId = widget.orchardId;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(draftsProvider(_orchardId));
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final role = ref.watch(currentFarmProvider).role;
    final header = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    List<Widget> group(String title, List<Widget> rows) => rows.isEmpty
        ? const []
        : [Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: Text(title, style: header)), ...rows];
    return Scaffold(
      appBar: AppBar(title: Text(d.count > 0 ? 'Bản nháp (${d.count})' : 'Bản nháp')),
      body: RefreshIndicator(
        onRefresh: () => syncNow(ref, context),
        child: ListView(
          padding: pagePadding(context, top: 12, bottom: 32),
          children: [
            if (orchards.length > 1)
              OrchardFilterField(orchards: orchards, value: _orchardId, onChanged: (v) => setState(() => _orchardId = v)),
            if (d.count == 0)
              const EmptyState(
                icon: Icons.task_alt,
                title: 'Không còn bản nháp',
                message: 'Các bản ghi đều đã xác nhận và được tính vào kho, thu chi.',
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  canConfirm(role)
                      ? 'Chưa tính vào kho và thu chi. Chạm để sửa hoặc xác nhận.'
                      : 'Đang chờ chủ vườn hoặc quản lý xác nhận.',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ...group('Nhật ký', [for (final a in d.activities) ActivityTile(entry: a)]),
            for (final (title, rows) in [('Thu hoạch', d.harvests), ('Thu chi', d.transactions), ('Phiếu bán', d.sales)])
              ...group(title, [for (final r in rows) LedgerTile(record: r, onTap: () => openLedgerRecord(context, ref, r))]),
            ...group('Nhập kho', [for (final p in d.purchases) PurchaseTile(purchase: p)]),
            if (_orchardId != null && canSeeMoney(role))
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Phiếu nhập kho không gắn vườn, chọn "Tất cả vườn" để xem.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
