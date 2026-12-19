import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';

import '../../../core/config/env.dart';
import '../../../core/sync/sync_providers.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../farm/domain/farm.dart';
import '../../finance/domain/finance.dart';
import '../../members/presentation/invitations_card.dart';
import '../data/simple_mode.dart';
import '../../../core/widgets/app_tile.dart';

/// WF-17 Cài đặt (tab 5). Nhóm "Kho và danh mục" thêm cùng module kho.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final s = ref.read(syncSummaryProvider).value ?? const SyncSummary();
    final unsynced = s.pending + s.failed + s.conflicts;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: Text(
          unsynced > 0
              ? 'Còn $unsynced bản ghi chưa đồng bộ. Nếu đăng xuất bây giờ, các bản ghi này sẽ bị mất.'
              : 'Dữ liệu trên máy sẽ được xóa. Dữ liệu đã đồng bộ vẫn còn trên máy chủ.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Đăng xuất')),
        ],
      ),
    );
    if (ok == true) await ref.read(authControllerProvider.notifier).logout();
  }

  Future<void> _switchFarm(BuildContext context, WidgetRef ref, Farm current) async {
    final farms = await ref.read(farmRepositoryProvider).localFarms();
    if (!context.mounted) return;
    if (farms.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn chỉ thuộc một trang trại. Lời mời mới sẽ hiện ở đầu màn Cài đặt.')),
      );
      return;
    }
    final picked = await showModalBottomSheet<Farm>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(title: Text('Chọn trang trại', style: TextStyle(fontWeight: FontWeight.w700))),
          for (final f in farms)
            AppTile(
              margin: AppTile.inset,
              leading: Icon(f.id == current.id ? Icons.radio_button_checked : Icons.radio_button_unchecked),
              title: Text(f.name),
              subtitle: Text(roleLabels[f.role] ?? f.role),
              onTap: () => Navigator.pop(ctx, f),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (picked != null && picked.id != current.id) {
      await ref.read(authControllerProvider.notifier).switchFarm(picked);
      if (context.mounted) context.go('/');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).value;
    final user = auth is SignedIn ? auth : null;
    final farm = ref.watch(currentFarmProvider);
    final manage = canConfirm(farm.role);
    final simple = ref.watch(simpleModeProvider).value ?? false;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: InvitationsCard()),
        // Đặt đầu màn để người nhà dễ tìm khi cài app cho người lớn tuổi.
        const _Header('Hiển thị'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.accessibility_new),
              title: const Text('Chế độ đơn giản'),
              subtitle: const Text('Chữ to hơn, chỉ giữ việc cần làm, nhật ký vườn, tưới và nút Ghi nhận. '
                  'Ẩn thu chi, báo cáo và kho. Chỉ áp dụng trên máy này.'),
              isThreeLine: true,
              value: simple,
              onChanged: (v) => setSimpleMode(ref, v),
            ),
          ),
        ),
        const _Header('Quản lý trang trại'),
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.home_work_outlined),
          title: Text(farm.name),
          subtitle: Text('Vai trò của bạn: ${roleLabels[farm.role] ?? farm.role}'),
          trailing: const Icon(Icons.swap_horiz),
          onTap: () => _switchFarm(context, ref, farm),
        ),
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.group_outlined),
          title: const Text('Thành viên và phân quyền'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/members'),
        ),
        if (!simple)
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.description_outlined),
          title: const Text('Xuất nhật ký canh tác'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/diary-export'),
        ),
        if (canSeeMoney(farm.role) && !simple)
          AppTile(
            margin: AppTile.inset,
            leading: const Icon(Icons.pie_chart_outline),
            title: const Text('Cách phân bổ chi phí chung'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/allocation'),
          ),
        if (canManageFarm(farm.role) && !simple)
          AppTile(
            margin: AppTile.inset,
            leading: const Icon(Icons.merge_type),
            title: const Text('Gộp sản phẩm trùng'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/duplicates'),
          ),
        if (!simple) ...[
        const _Header('Kho và danh mục'),
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.inventory_2_outlined),
          title: const Text('Kho vật tư'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/stock'),
        ),
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.warehouse_outlined),
          title: const Text('Danh sách kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/warehouses'),
        ),
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.event_busy_outlined),
          title: const Text('Lô và hạn dùng'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/stock/lots'),
        ),
        if (manage)
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.inventory_outlined),
          title: const Text('Phiếu nhập kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases'),
        ),
        if (manage)
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.receipt_long_outlined),
          title: const Text('Đơn đặt hàng'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchase-orders'),
        ),
        if (manage)
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.add_shopping_cart),
          title: const Text('Nhập kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases/new'),
        ),
        if (manage)
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.playlist_add),
          title: const Text('Thuốc, phân đang có sẵn'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases/new?opening=1'),
        ),
        ],
        const _Header('Ứng dụng'),
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(user?.fullName ?? ''),
          subtitle: Text(formatPhone(user?.phone)),
        ),
        AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.sync),
          title: const Text('Trạng thái đồng bộ'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/sync'),
        ),
        AppTile(margin: AppTile.inset, leading: const Icon(Icons.logout), title: const Text('Đăng xuất'), onTap: () => _logout(context, ref)),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('AgriFarm ${Env.appVersion}', textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
  );
}
