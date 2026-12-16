import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sync/sync_actions.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../iot/presentation/orchard_iot.dart';
import '../../task/presentation/task_widgets.dart';
import 'orchard_card.dart';
import 'orchard_providers.dart';

/// WF-03 Danh sách vườn.
class OrchardListScreen extends ConsumerWidget {
  const OrchardListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orchards = ref.watch(orchardsProvider);
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    return RefreshIndicator(
      onRefresh: () => syncNow(ref, context),
      child: orchards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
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
            ]);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Row(children: [
                Text('Vườn của tôi',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                if (manage)
                TextButton.icon(
                  onPressed: () => context.push('/orchards/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm vườn'),
                ),
              ]),
              const SizedBox(height: 8),
              for (final o in items) ...[
                OrchardCard(
                  orchard: o,
                  onTap: () => context.push('/orchards/${o.id}'),
                  footer: OrchardMoistureLine(orchardId: o.id),
                ),
                const SizedBox(height: 12),
              ],
              const TodayRemindersCard(),
            ],
          );
        },
      ),
    );
  }
}
