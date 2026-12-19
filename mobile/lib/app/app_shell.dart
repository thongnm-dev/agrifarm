import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/app_top_bar.dart';
import 'theme.dart';
import '../features/activity/presentation/activity_list.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/finance/domain/finance.dart';
import '../features/settings/data/simple_mode.dart';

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
    // "IoT" là từ kỹ thuật, nông dân không hiểu; tab này là cảm biến độ ẩm và máy bơm, nên gọi "Tưới".
    NavigationDestination(icon: Icon(Icons.shower_outlined), selectedIcon: Icon(Icons.shower), label: 'Tưới'),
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
    final simple = ref.watch(simpleModeProvider).value ?? false;
    // Chế độ đơn giản bỏ tab Thu chi (nhánh 2); các nhánh còn lại giữ nguyên số thứ tự.
    final branches = simple ? const [0, 1, 3, 4] : const [0, 1, 2, 3, 4];
    final selected = branches.indexOf(shell.currentIndex);
    // "+ Ghi nhận" ở Tổng quan, Vườn, Thu chi; ẩn ở IoT và Cài đặt (WF mục 2).
    final showFab = shell.currentIndex <= 2 && canWrite(role);
    return Scaffold(
      appBar: const AppTopBar(),
      body: NotificationListener<UserScrollNotification>(onNotification: _onScroll, child: shell),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              isExtended: _fabExtended,
              tooltip: 'Ghi nhận',
              onPressed: () => showQuickActions(context, role: role, simple: simple),
              icon: const Icon(Icons.add),
              label: const Text('Ghi nhận'),
            )
          : null,
      // Nhãn thanh điều hướng chỉ phóng to tối đa 1,1 lần để "Tổng quan" không xuống dòng
      // khi người dùng bật chữ lớn; biểu tượng vẫn giữ nguyên kích thước.
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: NavigationBar(
          selectedIndex: selected < 0 ? 0 : selected,
          destinations: [for (final b in branches) AppShell.destinations[b]],
          onDestinationSelected: (i) =>
              shell.goBranch(branches[i], initialLocation: branches[i] == shell.currentIndex),
        ),
      ),
    );
  }
}

/// Lối tắt của nút "+ Ghi nhận".
/// Công nhân chỉ thấy các mục ghi nháp được (hoạt động, thu hoạch).
/// Lưới 2 cột, chia 2 nhóm: đủ 8 mục trên màn 360×780 và cuộn được khi chữ hệ thống lớn
/// (danh sách 1 cột cũ bị tràn, 2 mục cuối không bấm được).
/// [simple]: chế độ đơn giản chỉ giữ nhóm "Nhật ký vườn".
Future<void> showQuickActions(BuildContext context, {String? orchardId, required String role, bool simple = false}) {
  final manage = canConfirm(role) && !simple;
  final suffix = orchardId == null ? '' : '&orchard=$orchardId';
  final query = orchardId == null ? '' : '?orchard=$orchardId';
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    // Nền trắng để các ô xanh nhạt nổi lên (nền mặc định của bảng cũng ánh xanh).
    backgroundColor: AppColors.background,
    builder: (ctx) {
      Widget item(IconData icon, String label, String route) => _QuickAction(
        icon: icon,
        label: label,
        onTap: () {
          Navigator.pop(ctx);
          context.push(route);
        },
      );
      Widget heading(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
      );
      Widget grid(List<Widget> items) => Column(children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: items[i]),
                const SizedBox(width: 8),
                Expanded(child: i + 1 < items.length ? items[i + 1] : const SizedBox.shrink()),
              ]),
            ),
          ),
      ]);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            heading('Nhật ký vườn'),
            grid([
              item(activityIcon('SPRAY'), 'Phun thuốc', '/activities/new?type=SPRAY$suffix'),
              item(activityIcon('FERTILIZE'), 'Bón phân', '/activities/new?type=FERTILIZE$suffix'),
              item(activityIcon('ROOT_TREATMENT'), 'Xử lý gốc', '/activities/new?type=ROOT_TREATMENT$suffix'),
              item(activityIcon('OTHER'), 'Công việc khác', '/activities/new?type=OTHER$suffix'),
              item(Icons.agriculture, 'Thu hoạch', '/harvests/new$query'),
            ]),
            if (manage) ...[
              const SizedBox(height: 4),
              heading('Tiền và kho'),
              grid([
                item(Icons.storefront, 'Phiếu bán', '/sales/new$query'),
                item(Icons.receipt_long, 'Thu/chi khác', '/finance/new$query'),
                item(Icons.inventory_2_outlined, 'Nhập kho', '/purchases/new'),
              ]),
            ],
          ],
        ),
      );
    },
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.tappableTile,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
      ),
    );
  }
}
