import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../domain/member.dart';
import '../../../core/widgets/app_tile.dart';

final membersProvider = FutureProvider.autoDispose<MemberList>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(membersRepositoryProvider).list(farm.id);
});

String _err(Object e) => e is ApiException ? e.message : '$e';

/// Thành viên và phân quyền (Cài đặt, Phase 1b). Cần mạng.
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(currentFarmProvider);
    final manage = canManageFarm(farm.role);
    final list = ref.watch(membersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Thành viên và phân quyền')),
      floatingActionButton: manage
          ? FloatingActionButton.extended(
              onPressed: () => _invite(context, ref),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Mời thành viên'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(membersProvider.future),
        child: list.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              const SizedBox(height: 80),
              EmptyState(
                icon: Icons.cloud_off,
                title: 'Chưa tải được danh sách',
                message: '${_err(e)}\nKéo xuống để thử lại.',
              ),
            ],
          ),
          data: (l) => ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              const _Header('Thành viên'),
              for (final m in l.members)
                ListTile(
                  leading: CircleAvatar(child: Text(m.fullName.isEmpty ? '?' : m.fullName.characters.first)),
                  title: Text(m.isMe ? '${m.fullName} (bạn)' : m.fullName),
                  subtitle: Text([
                    roleLabels[m.role] ?? m.role,
                    if (m.canControlIrrigation && m.role != 'OWNER') 'Được điều khiển tưới',
                    if (m.phone.isNotEmpty) formatPhone(m.phone),
                  ].join(' · ')),
                  trailing: manage && !m.isMe && m.role != 'OWNER'
                      ? PopupMenuButton<String>(
                          tooltip: 'Đổi vai trò hoặc gỡ',
                          onSelected: (v) => switch (v) {
                            'remove' => _remove(context, ref, m),
                            'irrigation' => _toggleIrrigation(context, ref, m),
                            _ => _changeRole(context, ref, m, v),
                          },
                          itemBuilder: (_) => [
                            for (final r in assignableRoles.keys)
                              if (r != m.role) PopupMenuItem(value: r, child: Text('Chuyển thành ${roleLabels[r]}')),
                            if (m.role != 'VIEWER')
                              PopupMenuItem(
                                value: 'irrigation',
                                child: Text(m.canControlIrrigation ? 'Thu quyền điều khiển tưới' : 'Cho phép điều khiển tưới'),
                              ),
                            const PopupMenuItem(
                              value: 'remove',
                              child: Text('Gỡ khỏi trang trại', style: TextStyle(color: AppColors.error)),
                            ),
                          ],
                        )
                      : null,
                ),
              if (l.invitations.isNotEmpty) ...[
                const _Header('Lời mời đang chờ'),
                for (final i in l.invitations)
                  ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.schedule)),
                    title: Text(i.fullName ?? formatPhone(i.phone)),
                    subtitle: Text(
                      '${roleLabels[i.role] ?? i.role} · ${i.fullName == null ? 'chờ đăng nhập' : formatPhone(i.phone)}',
                    ),
                    trailing: manage
                        ? TextButton(onPressed: () => _revoke(context, ref, i), child: const Text('Thu hồi'))
                        : null,
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text(
                    'Người được mời tải app, đăng nhập hoặc đăng ký bằng đúng số điện thoại này rồi chấp nhận lời mời.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ],
              const _Header('Quyền theo vai trò'),
              for (final e in {'OWNER': 'Toàn quyền, mời thành viên, gộp danh mục', ...assignableRoles}.entries)
                ListTile(dense: true, title: Text(roleLabels[e.key]!), subtitle: Text(e.value)),
              const ListTile(
                dense: true,
                title: Text('Điều khiển tưới'),
                subtitle: Text('Cấp riêng cho từng người, kể cả quản lý. Người chỉ xem không được cấp.'),
              ),
              if (farm.role != 'OWNER') ...[
                const Divider(),
                AppTile(
                  margin: AppTile.inset,
                  leading: const Icon(Icons.logout, color: AppColors.error),
                  title: const Text('Rời trang trại', style: TextStyle(color: AppColors.error)),
                  onTap: () => _leave(context, ref),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action, String done) async {
    try {
      await action();
      ref.invalidate(membersProvider);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }

  Future<bool> _confirm(BuildContext context, String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(style: dialogButtonStyle, onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ==
      true;

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<_InviteResult>(context: context, builder: (_) => const _InviteDialog());
    if (result == null || !context.mounted) return;
    final farm = ref.read(currentFarmProvider);
    await _run(
      context,
      ref,
      () => ref
          .read(membersRepositoryProvider)
          .invite(farm.id, phone: result.phone, role: result.role, fullName: result.name),
      'Đã gửi lời mời tới ${formatPhone(result.phone)}',
    );
  }

  Future<void> _changeRole(BuildContext context, WidgetRef ref, Member m, String role) async {
    final farm = ref.read(currentFarmProvider);
    await _run(
      context,
      ref,
      () => ref.read(membersRepositoryProvider).changeRole(farm.id, m, role),
      'Đã chuyển ${m.fullName} thành ${roleLabels[role]}',
    );
  }

  /// Quyền bật/tắt bơm tách khỏi vai trò (ADR-009): chủ trang trại cấp riêng cho từng người.
  Future<void> _toggleIrrigation(BuildContext context, WidgetRef ref, Member m) async {
    final allow = !m.canControlIrrigation;
    if (allow) {
      final ok = await _confirm(
        context,
        'Cho ${m.fullName} điều khiển tưới?',
        'Người này bật/tắt được máy bơm, van và sửa cấu hình vùng tưới từ điện thoại.',
        'Cho phép',
      );
      if (!ok || !context.mounted) return;
    }
    final farm = ref.read(currentFarmProvider);
    await _run(
      context,
      ref,
      () => ref.read(membersRepositoryProvider).setIrrigation(farm.id, m.id, allow),
      allow ? 'Đã cho ${m.fullName} điều khiển tưới' : 'Đã thu quyền điều khiển tưới của ${m.fullName}',
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, Member m) async {
    final ok = await _confirm(
      context,
      'Gỡ ${m.fullName}?',
      'Người này mất quyền vào trang trại ngay. Các bản ghi họ đã nhập vẫn được giữ.',
      'Gỡ',
    );
    if (!ok || !context.mounted) return;
    final farm = ref.read(currentFarmProvider);
    await _run(context, ref, () => ref.read(membersRepositoryProvider).remove(farm.id, m.id), 'Đã gỡ ${m.fullName}');
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref, Invitation i) async {
    final farm = ref.read(currentFarmProvider);
    await _run(context, ref, () => ref.read(membersRepositoryProvider).revoke(farm.id, i.id), 'Đã thu hồi lời mời');
  }

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final farm = ref.read(currentFarmProvider);
    final ok = await _confirm(
      context,
      'Rời ${farm.name}?',
      'Bạn sẽ không xem hay ghi được dữ liệu của trang trại này nữa, trừ khi được mời lại.',
      'Rời',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(membersRepositoryProvider).leave(farm.id);
      await ref.read(authControllerProvider.notifier).refreshFarm();
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
    }
  }
}

class _InviteResult {
  const _InviteResult(this.phone, this.name, this.role);
  final String phone;
  final String name;
  final String role;
}

class _InviteDialog extends StatefulWidget {
  const _InviteDialog();

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _name = TextEditingController();
  String _role = 'WORKER';

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Mời thành viên'),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Số điện thoại *'),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                return digits.length < 9 ? 'Nhập số điện thoại hợp lệ' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Tên gợi nhớ'),
            ),
            const SizedBox(height: 12),
            RadioGroup<String>(
              groupValue: _role,
              onChanged: (v) => setState(() => _role = v ?? _role),
              child: Column(
                children: [
                  for (final e in assignableRoles.entries)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: e.key,
                      title: Text(roleLabels[e.key]!),
                      subtitle: Text(e.value),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
      FilledButton(
        style: dialogButtonStyle,
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, _InviteResult(_phone.text.trim(), _name.text.trim(), _role));
        },
        child: const Text('Gửi lời mời'),
      ),
    ],
  );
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
