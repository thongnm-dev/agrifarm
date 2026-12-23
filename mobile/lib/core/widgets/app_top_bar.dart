import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../util/formatters.dart';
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
    // Máy hẹp hoặc chữ hệ thống phóng to: chip đồng bộ chỉ còn biểu tượng để logo không bị đè.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final width = MediaQuery.sizeOf(context).width / scale;
    final compactSync = width < 380;
    return AppBar(
      toolbarHeight: 60,
      titleSpacing: 16,
      title: const Row(children: [
        Icon(Icons.eco, color: AppColors.primary),
        SizedBox(width: 6),
        Flexible(
          child: Text('AgriFarm',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.primary)),
        ),
      ]),
      actions: [
        SyncStatusIndicator(compact: compactSync, compactWhenBusy: width < 400),
        IconButton(
          tooltip: 'Thông báo',
          onPressed: () => context.push('/notifications'),
          icon: Badge(
            isLabelVisible: notifications > 0,
            textStyle: const TextStyle(fontFamily: appFontFamily, fontSize: AppText.chart, fontWeight: FontWeight.w700),
            label: Text(notifications > 99 ? '99+' : '$notifications'),
            child: const Icon(Icons.notifications_none),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton(
            tooltip: 'Cài đặt và tài khoản',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => context.go('/settings'),
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary,
              child: auth is SignedIn && auth.isGuest
                  ? const Icon(Icons.person_outline, color: Colors.white, size: 22)
                  : Text(
                      nameInitial(name),
                      style: const TextStyle(color: Colors.white),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
