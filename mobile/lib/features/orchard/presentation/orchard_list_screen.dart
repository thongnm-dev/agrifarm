import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sync/sync_actions.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../iot/presentation/orchard_iot.dart';
import '../../task/presentation/task_widgets.dart';
import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../dashboard/data/dashboard_scope.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../settings/data/simple_mode.dart';
import 'orchard_card.dart';
import 'orchard_providers.dart';
import 'orchard_status_actions.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

/// WF-03 Danh sách vườn (bố cục theo mockup: ô tìm kiếm + nút Thêm, thẻ có ảnh, thẻ tổng quan).
class OrchardListScreen extends ConsumerStatefulWidget {
  const OrchardListScreen({super.key});

  @override
  ConsumerState<OrchardListScreen> createState() => _OrchardListScreenState();
}

class _OrchardListScreenState extends ConsumerState<OrchardListScreen> {
  String _query = '';

  /// So khớp không dấu: gõ "vuon a" vẫn ra "Vườn A".
  static String _fold(String s) => removeDiacritics(s.toLowerCase());

  @override
  Widget build(BuildContext context) {
    final orchards = ref.watch(orchardsProvider);
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    return RefreshIndicator(
      onRefresh: () => syncNow(ref, context),
      child: orchards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'danh sách vườn', error: e, onRetry: () => ref.refresh(orchardsProvider.future)),
        data: (items) {
          if (items.isEmpty) {
            return ListView(children: [
              const SizedBox(height: 80),
              EmptyState(
                icon: Icons.park_outlined,
                title: 'Chưa có vườn nào',
                message: manage
                    ? 'Thêm vườn đầu tiên để bắt đầu ghi nhật ký chăm sóc.'
                    : 'Chủ trang trại chưa thêm vườn nào.',
                action: manage
                    ? FilledButton.icon(
                        onPressed: () => context.push('/orchards/new'),
                        icon: const Icon(Icons.add),
                        label: const Text('Thêm vườn'),
                      )
                    : null,
              ),
              const Center(child: ArchivedOrchardsLink()),
            ]);
          }
          final q = _fold(_query.trim());
          final shown = q.isEmpty ? items : items.where((o) => _fold(o.name).contains(q)).toList();
          final money = canSeeMoney(ref.watch(currentFarmProvider).role) && !(ref.watch(simpleModeProvider).value ?? false);
          final profits = money ? ref.watch(orchardProfitsProvider).value : null;
          final area = items.fold<double>(0, (sum, o) => sum + (double.tryParse(o.areaHa ?? '') ?? 0));
          return ListView(
            padding: pagePadding(context, top: 8, bottom: 96, maxWidth: 1000),
            children: [
              const Text('Quản lý vườn', style: TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Tìm vườn…',
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                      fillColor: AppColors.surfaceMuted,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                if (manage) ...[
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: AppButtons.inline,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    onPressed: () => context.push('/orchards/new'),
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('Thêm vườn'),
                  ),
                ],
              ]),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text('Không có vườn nào tên "$_query".', textAlign: TextAlign.center),
                ),
              // Máy tính bảng: hai cột, thẻ một cột kéo ảnh quá rộng.
              for (final row in _rows(shown, isWidePage(context) ? 2 : 1)) ...[
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (i, o) in row.indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                      child: OrchardCard(
                        orchard: o,
                        seed: items.indexOf(o),
                        profit: profits?[o.id],
                        onTap: () => context.push('/orchards/${o.id}'),
                        footer: OrchardMoistureLine(orchardId: o.id),
                      ),
                    ),
                  ],
                  if (isWidePage(context) && row.length == 1) ...const [SizedBox(width: 12), Expanded(child: SizedBox.shrink())],
                ]),
                const SizedBox(height: 12),
              ],
              // Thẻ tổng quan cuối danh sách (mockup): số vườn, tổng diện tích; bấm mở Tổng quan cả trang trại.
              SoftCard(
                margin: EdgeInsets.zero,
                color: AppColors.greenSoft,
                onTap: () {
                  ref.read(dashboardScopeProvider.notifier).set(null);
                  context.go('/');
                },
                child: Row(children: [
                  const IconBadge(Icons.park, background: Colors.white, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Tổng quan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppText.titleSmall)),
                      Text(
                        '${items.length} vườn${area > 0 ? ' · ${formatNumber(area)} ha' : ''}',
                        style: const TextStyle(color: AppColors.primaryDark),
                      ),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.primary),
                ]),
              ),
              const Center(child: ArchivedOrchardsLink()),
              const SizedBox(height: 12),
              const TodayRemindersCard(),
            ],
          );
        },
      ),
    );
  }
}

/// Chia danh sách thành từng hàng [perRow] phần tử.
List<List<T>> _rows<T>(List<T> items, int perRow) => [
  for (var i = 0; i < items.length; i += perRow) items.skip(i).take(perRow).toList(),
];
