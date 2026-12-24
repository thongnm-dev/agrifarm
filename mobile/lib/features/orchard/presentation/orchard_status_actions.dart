import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/data/dashboard_scope.dart';
import '../../finance/domain/finance.dart';
import '../../iot/data/irrigation_repository.dart';
import '../../shared_providers.dart';
import '../domain/orchard.dart';
import 'orchard_card.dart';
import 'orchard_providers.dart';

/// Mở lại vườn đang tạm ngưng hoặc đã lưu trữ. Không hỏi lại vì làm ngược được ngay.
Future<void> reopenOrchard(BuildContext context, WidgetRef ref, Orchard o) async {
  await ref.read(orchardRepositoryProvider).setStatus(o, 'ACTIVE');
  if (context.mounted) showSnack(context, 'Đã mở lại ${o.name}', success: true);
}

Future<void> pauseOrchard(BuildContext context, WidgetRef ref, Orchard o) async {
  final warnings = await _warnings(ref, o);
  if (!context.mounted) return;
  final ok = await _confirm(
    context,
    title: 'Tạm ngưng ${o.name}?',
    lines: [
      ...warnings,
      const Text('Vườn vẫn nằm trong danh sách với nhãn "Tạm ngưng" và vẫn ghi nhật ký được. Mở lại bất cứ lúc nào.'),
    ],
    action: 'Tạm ngưng',
  );
  if (!ok) return;
  await ref.read(orchardRepositoryProvider).setStatus(o, 'PAUSED');
  if (context.mounted) showSnack(context, 'Đã tạm ngưng ${o.name}', success: true);
}

Future<void> archiveOrchard(BuildContext context, WidgetRef ref, Orchard o) async {
  final withMoney = canSeeMoney(ref.read(currentFarmProvider).role);
  final warnings = await _warnings(ref, o);
  if (!context.mounted) return;
  final ok = await _confirm(
    context,
    title: 'Lưu trữ ${o.name}?',
    lines: [
      ...warnings,
      const Text('Dùng khi vườn đã bán hoặc trả đất. Vườn không còn trong danh sách và khi ghi nhật ký.'),
      const Text('Nhật ký, thu chi cũ vẫn giữ nguyên. Xem lại hoặc mở lại ở cuối danh sách vườn.'),
      if (withMoney) const Text('Chi phí chung sẽ chỉ chia cho các vườn còn lại, kể cả trong báo cáo các tháng trước.'),
    ],
    action: 'Lưu trữ',
  );
  if (!ok) return;
  await ref.read(orchardRepositoryProvider).setStatus(o, 'ARCHIVED');
  if (ref.read(dashboardScopeProvider) == o.id) ref.read(dashboardScopeProvider.notifier).set(null);
  if (context.mounted) showSnack(context, 'Đã lưu trữ ${o.name}', success: true);
}

/// Việc đang chạy của vườn mà tạm ngưng hay lưu trữ không tự dừng.
Future<List<Widget>> _warnings(WidgetRef ref, Orchard o) async {
  final cycle = (await _peek(ref, openCyclesProvider, openCyclesProvider.future))?[o.id];
  final zones = (await _peek(ref, zonesProvider, zonesProvider.future))?.value.zones ?? const [];
  final auto = zones.any((z) => z.orchardId == o.id && z.rule?.enabled == true);
  Widget note(String text) => SoftCard(
        color: AppColors.warningSoft,
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(12),
        child: Text(text, style: const TextStyle(color: AppColors.warningText)),
      );
  return [
    if (cycle != null) note('${cycle.name} đang mở. Nên chốt mùa vụ trước để số liệu của vụ được khóa.'),
    if (auto) note('Tưới tự động của vườn này vẫn chạy. Hãy tắt trong tab Tưới nếu không muốn tưới nữa.'),
  ];
}

/// Đọc một lần dữ liệu mà màn này không theo dõi. Mạng chậm hoặc lỗi thì bỏ qua, không giữ người dùng chờ.
Future<T?> _peek<T>(WidgetRef ref, ProviderListenable<AsyncValue<T>> provider, ProviderListenable<Future<T>> future) async {
  final sub = ref.listenManual(provider, (_, _) {});
  try {
    return await ref.read(future).timeout(const Duration(seconds: 2));
  } catch (_) {
    return null;
  } finally {
    sub.close();
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required List<Widget> lines,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          for (final (i, l) in lines.indexed) ...[if (i > 0) const SizedBox(height: 10), l],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(style: AppButtons.filled, onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    ) ==
    true;

/// Dải nhắc trên chi tiết vườn đang tạm ngưng hoặc đã lưu trữ, kèm nút mở lại.
class OrchardStatusBanner extends ConsumerWidget {
  const OrchardStatusBanner({super.key, required this.orchard});
  final Orchard orchard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = orchard;
    if (!o.archived && !o.paused) return const SizedBox.shrink();
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    return SoftCard(
      color: AppColors.warningSoft,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          o.archived ? 'Vườn đã lưu trữ. Mở lại vườn nếu muốn ghi tiếp.' : 'Vườn đang tạm ngưng.',
          style: const TextStyle(color: AppColors.warningText, fontWeight: FontWeight.w600),
        ),
        if (manage) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: AppButtons.outlined,
            onPressed: () => reopenOrchard(context, ref, o),
            icon: const Icon(Icons.restart_alt, size: 20),
            label: const Text('Mở lại vườn'),
          ),
        ],
      ]),
    );
  }
}

/// Các vườn đã lưu trữ (WF-03, dòng cuối danh sách vườn).
class ArchivedOrchardsScreen extends ConsumerWidget {
  const ArchivedOrchardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Vườn đã lưu trữ')),
        body: ref.watch(archivedOrchardsProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => LoadError(
                what: 'vườn đã lưu trữ',
                error: e,
                onRetry: () => ref.refresh(archivedOrchardsProvider.future),
              ),
              data: (items) => items.isEmpty
                  ? const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'Không có vườn đã lưu trữ',
                      message: 'Mở một vườn, bấm nút ba chấm rồi chọn "Lưu trữ vườn" khi vườn đã bán hoặc trả đất.',
                    )
                  : ListView(padding: pagePadding(context, top: 12, bottom: 32), children: [
                      for (final (i, o) in items.indexed) ...[
                        OrchardCard(orchard: o, seed: i, onTap: () => context.push('/orchards/${o.id}')),
                        const SizedBox(height: 12),
                      ],
                    ]),
            ),
      );
}

/// Dòng "Vườn đã lưu trữ (n)" cuối danh sách; không có vườn nào thì ẩn.
class ArchivedOrchardsLink extends ConsumerWidget {
  const ArchivedOrchardsLink({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(archivedOrchardsProvider).value?.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    return TextButton.icon(
      style: TextButton.styleFrom(minimumSize: AppButtons.inline),
      onPressed: () => context.push('/orchards/archived'),
      icon: const Icon(Icons.inventory_2_outlined, size: 20),
      label: Text('Vườn đã lưu trữ ($n)'),
    );
  }
}
