import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/sync/sync_providers.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).value;
    final user = auth is SignedIn ? auth : null;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        const _Header('Kho và danh mục'),
        ListTile(
          leading: const Icon(Icons.inventory_2_outlined),
          title: const Text('Kho vật tư'),
          subtitle: const Text('Tồn kho, giá bình quân, sản phẩm'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/stock'),
        ),
        ListTile(
          leading: const Icon(Icons.add_shopping_cart),
          title: const Text('Nhập kho'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases/new'),
        ),
        ListTile(
          leading: const Icon(Icons.playlist_add),
          title: const Text('Vật tư đang có (tồn đầu kỳ)'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/purchases/new?opening=1'),
        ),
        const _Header('Ứng dụng'),
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(user?.fullName ?? ''),
          subtitle: Text(user?.phone ?? ''),
        ),
        ListTile(
          leading: const Icon(Icons.sync),
          title: const Text('Trạng thái đồng bộ'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/sync'),
        ),
        ListTile(leading: const Icon(Icons.logout), title: const Text('Đăng xuất'), onTap: () => _logout(context, ref)),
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
