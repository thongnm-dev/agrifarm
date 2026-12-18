import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/app_top_bar.dart';
import '../features/activity/presentation/activity_list.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/finance/domain/finance.dart';
import '../core/widgets/app_tile.dart';

/// Khung các màn chính: thanh trên cùng và thanh điều hướng 5 mục (đã chốt 2026-12-14):
/// Tổng quan / Vườn / Thu chi / IoT / Cài đặt.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const destinations = [
    NavigationDestination(
      icon: Icon(Icons.dashboard_outlined),
      selectedIcon: Icon(Icons.dashboard),
      label: 'Tổng quan',
    ),
    NavigationDestination(icon: Icon(Icons.park_outlined), selectedIcon: Icon(Icons.park), label: 'Vườn'),
    NavigationDestination(
      icon: Icon(Icons.account_balance_wallet_outlined),
      selectedIcon: Icon(Icons.account_balance_wallet),
      label: 'Thu chi',
    ),
    NavigationDestination(icon: Icon(Icons.sensors_outlined), selectedIcon: Icon(Icons.sensors), label: 'IoT'),
    NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Cài đặt'),
  ];

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// Nút "+ Ghi nhận" thu về chỉ còn dấu "+" khi cuộn xuống để không che số liệu, mở lại khi cuộn lên.
  bool _fabExtended = true;

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final extended = switch (n.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _fabExtended,
    };
    if (extended != _fabExtended) setState(() => _fabExtended = extended);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final role = ref.watch(currentFarmProvider).role;
    // "+ Ghi nhận" ở Tổng quan, Vườn, Thu chi; ẩn ở IoT và Cài đặt (WF mục 2).
    final showFab = shell.currentIndex <= 2 && canWrite(role);
    return Scaffold(
      appBar: const AppTopBar(),
      body: NotificationListener<UserScrollNotification>(onNotification: _onScroll, child: shell),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              isExtended: _fabExtended,
              tooltip: 'Ghi nhận',
              onPressed: () => showQuickActions(context, role: role),
              icon: const Icon(Icons.add),
              label: const Text('Ghi nhận'),
            )
          : null,
      // Nhãn thanh điều hướng chỉ phóng to tối đa 1,1 lần để "Tổng quan" không xuống dòng
      // khi người dùng bật chữ lớn; biểu tượng vẫn giữ nguyên kích thước.
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          destinations: AppShell.destinations,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        ),
      ),
    );
  }
}

/// Lối tắt của nút "+ Ghi nhận".
/// Công nhân chỉ thấy các mục ghi nháp được (hoạt động, thu hoạch).
Future<void> showQuickActions(BuildContext context, {String? orchardId, required String role}) {
  final manage = canConfirm(role);
  final suffix = orchardId == null ? '' : '&orchard=$orchardId';
  final query = orchardId == null ? '' : '?orchard=$orchardId';
  Widget item(BuildContext ctx, IconData icon, String label, String route) => AppTile(
    margin: AppTile.inset,
    leading: Icon(icon),
    title: Text(label),
    onTap: () {
      Navigator.pop(ctx);
      context.push(route);
    },
  );
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        item(ctx, activityIcon('SPRAY'), 'Phun thuốc', '/activities/new?type=SPRAY$suffix'),
        item(ctx, activityIcon('FERTILIZE'), 'Bón phân', '/activities/new?type=FERTILIZE$suffix'),
        item(ctx, activityIcon('ROOT_TREATMENT'), 'Xử lý gốc', '/activities/new?type=ROOT_TREATMENT$suffix'),
        item(ctx, activityIcon('OTHER'), 'Công việc khác', '/activities/new?type=OTHER$suffix'),
        item(ctx, Icons.agriculture, 'Ghi thu hoạch', '/harvests/new$query'),
        if (manage) ...[
          item(ctx, Icons.storefront, 'Phiếu bán', '/sales/new$query'),
          item(ctx, Icons.receipt_long, 'Khoản thu/chi khác', '/finance/new$query'),
          item(ctx, Icons.inventory_2_outlined, 'Nhập kho', '/purchases/new'),
        ],
        const SizedBox(height: 8),
      ],
    ),
  );
}
