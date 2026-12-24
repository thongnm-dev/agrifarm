import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../domain/member.dart';
import '../../../core/widgets/form_widgets.dart';

/// Lời mời đang chờ gửi tới số điện thoại của người dùng.
final myInvitationsProvider = FutureProvider.autoDispose<List<Invitation>>(
  (ref) => ref.watch(membersRepositoryProvider).myInvitations(),
);

/// Thẻ lời mời ở onboarding và Cài đặt: chấp nhận thì chuyển sang trang trại đó.
class InvitationsCard extends ConsumerStatefulWidget {
  const InvitationsCard({super.key, this.onJoined});

  final VoidCallback? onJoined;

  @override
  ConsumerState<InvitationsCard> createState() => _InvitationsCardState();
}

class _InvitationsCardState extends ConsumerState<InvitationsCard> {
  String? _busy;

  Future<void> _respond(Invitation i, bool accept) async {
    setState(() => _busy = i.id);
    try {
      if (accept) {
        await ref.read(authControllerProvider.notifier).joinFarm(i.id);
        widget.onJoined?.call();
      } else {
        await ref.read(membersRepositoryProvider).decline(i.id);
      }
      ref.invalidate(myInvitationsProvider);
    } catch (e) {
      if (mounted) {
        showSnack(context, e is ApiException ? e.message : '$e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(myInvitationsProvider).value ?? const <Invitation>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Card(
      color: AppColors.primary.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text('Lời mời tham gia trang trại', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final i in items)
              ListTile(
                leading: const Icon(Icons.mail_outline, color: AppColors.primary),
                title: Text(i.farmName),
                subtitle: Text('${i.invitedBy} mời bạn làm ${roleLabels[i.role] ?? i.role}'),
                trailing: _busy == i.id
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(onPressed: () => _respond(i, false), child: const Text('Từ chối')),
                          FilledButton(onPressed: () => _respond(i, true), child: const Text('Tham gia')),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
