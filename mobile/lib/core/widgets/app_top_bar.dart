import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import 'sync_status_indicator.dart';
import '../../features/notifications/notifications_screen.dart';

/// Thanh trên cùng của các màn chính: logo, chỉ báo đồng bộ, thông báo, ảnh đại diện.
class AppTopBar extends ConsumerWidget implements PreferredSizeWidget {
  const AppTopBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).value;
    final name = auth is SignedIn ? auth.fullName : '';
    final notifications = auth is SignedIn && auth.farm != null ? ref.watch(notificationCountProvider) : 0;
    return AppBar(
      toolbarHeight: 60,
      titleSpacing: 16,
      title: const Row(children: [
        Icon(Icons.eco, color: AppColors.primary),
        SizedBox(width: 6),
        Text('AgriFarm',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: AppColors.primary)),
      ]),
      actions: [
        const SyncStatusIndicator(),
        IconButton(
          tooltip: 'Thông báo',
          onPressed: () => context.push('/notifications'),
          icon: Badge(
            isLabelVisible: notifications > 0,
            label: Text('$notifications'),
            child: const Icon(Icons.notifications_none),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.go('/settings'),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary,
              child: Text(
                name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
