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
import '../../guest/presentation/account_required.dart';
import '../../members/presentation/invitations_card.dart';
import '../data/simple_mode.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../../core/widgets/page_width.dart';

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

  /// Thoát chế độ không đăng nhập: dữ liệu không có ở đâu khác nên hỏi rõ trước khi xóa.
  Future<void> _deleteGuestData(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa hết dữ liệu trên máy?'),
        content: const Text(
          'Vườn, nhật ký, thu chi, kho đã ghi chỉ có trên máy này. Xóa rồi không lấy lại được.\n\n'
          'Muốn giữ dữ liệu, hãy đăng ký hoặc đăng nhập để chuyển vào tài khoản.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Giữ lại')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa hết', style: TextStyle(color: AppColors.error)),
          ),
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
    final guest = user?.isGuest ?? false;
    final farm = ref.watch(currentFarmProvider);
    final manage = canConfirm(farm.role);
    final simple = ref.watch(simpleModeProvider).value ?? false;
    return ListView(
      // Từng khối đã tự chừa 16 hai bên.
      padding: pagePadding(context, top: 8, bottom: 8) - const EdgeInsets.symmetric(horizontal: 16),
      children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: InvitationsCard()),
        if (guest)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SoftCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IconBadge(Icons.phone_android),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Đang dùng không đăng nhập', style: TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
                      SizedBox(height: 2),
                      Text(
                        'Dữ liệu chỉ lưu trên máy này. Đăng ký để không mất khi đổi máy; mọi thứ đã ghi được giữ nguyên.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ]),
                  ),
                ]),
                SizedBox(height: 14),
                AccountButtons(),
              ]),
            ),
          )
        else
        // Thẻ hồ sơ đầu màn (mockup): ảnh đại diện chữ cái đầu, họ tên, số điện thoại.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SoftCard(
            child: Row(children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.greenSoft,
                child: Text(
                  nameInitial(user?.fullName),
                  style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user?.fullName ?? '', style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
                  Row(children: [
                    const Icon(Icons.phone_outlined, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(formatPhone(user?.phone), style: const TextStyle(color: AppColors.textSecondary)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        // Đặt đầu màn để người nhà dễ tìm khi cài app cho người lớn tuổi.
        const _Header('Hiển thị'),
        _Group(children: [
          SwitchListTile(
              secondary: const Icon(Icons.accessibility_new),
              title: const Text('Chế độ đơn giản'),
              value: simple,
              onChanged: (v) => setSimpleMode(ref, v),
            ),
        ]),
        const _Header('Quản lý trang trại'),
        _Group(children: [
        _Row(
          leading: const Icon(Icons.home_work_outlined),
          title: Text(farm.name),
          subtitle: guest ? null : Text('Vai trò của bạn: ${roleLabels[farm.role] ?? farm.role}'),
          trailing: guest ? null : const Icon(Icons.swap_horiz),
          onTap: guest ? null : () => _switchFarm(context, ref, farm),
        ),
        // Các mục dưới đây cần tài khoản: ẩn khi không đăng nhập để không dẫn người dùng vào ngõ cụt.
        if (!guest)
        _Row(
          leading: const Icon(Icons.group_outlined),
          title: const Text('Thành viên và phân quyền'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/members'),
        ),
        if (!simple && !guest)
        _Row(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Xuất nhật ký canh tác'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/diary-export'),
        ),
        if (canSeeMoney(farm.role) && !simple && !guest)
          _Row(
            leading: const Icon(Icons.pie_chart_outline),
            title: const Text('Cách phân bổ chi phí chung'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/allocation'),
          ),
        if (canManageFarm(farm.role) && !simple && !guest)
          _Row(
            leading: const Icon(Icons.merge_type),
            title: const Text('Gộp sản phẩm trùng'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/duplicates'),
          ),
        ]),
        if (!simple) ...[
        const _Header('Kho và danh mục'),
        _Group(children: [
        _Row(
          leading: const Icon(Icons.inventory_2_outlined),
          title: const Text('Kho vật tư'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/stock'),
        ),
        if (!guest)
        _Row(
          leading: const Icon(Icons.warehouse_outlined),
          title: const Text('Danh sách kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/warehouses'),
        ),
        if (!guest)
        _Row(
          leading: const Icon(Icons.event_busy_outlined),
          title: const Text('Lô và hạn dùng'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/stock/lots'),
        ),
        if (manage)
        _Row(
          leading: const Icon(Icons.inventory_outlined),
          title: const Text('Phiếu nhập kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases'),
        ),
        if (manage && !guest)
        _Row(
          leading: const Icon(Icons.receipt_long_outlined),
          title: const Text('Đơn đặt hàng'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchase-orders'),
        ),
        if (manage)
        _Row(
          leading: const Icon(Icons.add_shopping_cart),
          title: const Text('Nhập kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases/new'),
        ),
        if (manage)
        _Row(
          leading: const Icon(Icons.playlist_add),
          title: const Text('Thuốc, phân đang có sẵn'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases/new?opening=1'),
        ),
        ]),
        ],
        const _Header('Ứng dụng'),
        _Group(children: [
        if (guest)
          _Row(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Xóa dữ liệu trên máy và thoát'),
            onTap: () => _deleteGuestData(context, ref),
          )
        else ...[
        _Row(
          leading: const Icon(Icons.sync),
          title: const Text('Trạng thái đồng bộ'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/sync'),
        ),
        ],
        _Row(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Chính sách quyền riêng tư'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/privacy'),
        ),
        ]),
        if (!guest) ...[
        const _Header('Tài khoản'),
        _Group(children: [
        _Row(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Đổi mật khẩu'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/password'),
        ),
        _Row(leading: const Icon(Icons.logout), title: const Text('Đăng xuất'), onTap: () => _logout(context, ref)),
        _Row(
          leading: const Icon(Icons.person_remove_outlined),
          title: const Text('Xóa tài khoản'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/delete-account'),
        ),
        ]),
        ],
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
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
    child: Text(text, style: const TextStyle(fontSize: AppText.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
  );
}

/// Nhóm dòng cài đặt trong một thẻ trắng, có đường kẻ mảnh giữa các dòng (mockup Cài đặt).
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SoftCard(
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 56),
            children[i],
          ],
        ]),
      ),
    );
  }
}

/// Một dòng cài đặt: biểu tượng xanh, tên, mũi tên.
class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, this.subtitle, this.trailing, this.onTap});
  final Icon leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(leading.icon, color: AppColors.primary),
    title: title,
    subtitle: subtitle,
    trailing: trailing == null ? null : IconTheme.merge(data: const IconThemeData(color: AppColors.textTertiary), child: trailing!),
    onTap: onTap,
  );
}
