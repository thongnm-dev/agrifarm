import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/page_width.dart';
import 'auth_controller.dart';
import 'password_field.dart';

/// Đổi mật khẩu khi đang đăng nhập.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).changePassword(current: _current.text, newPassword: _next.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đổi mật khẩu. Các máy khác cần đăng nhập lại.')),
      );
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = accountError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Đổi mật khẩu')),
    body: Form(
      key: _form,
      child: ListView(
        padding: pagePadding(context),
        children: [
          PasswordField(controller: _current, label: 'Mật khẩu hiện tại'),
          const SizedBox(height: 16),
          PasswordField(
            controller: _next,
            label: 'Mật khẩu mới',
            isNew: true,
            validator: (v) => v == _current.text ? 'Mật khẩu mới phải khác mật khẩu hiện tại' : null,
            onSubmitted: _submit,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 16),
          const Text(
            'Đổi xong, các máy khác đang dùng tài khoản này phải đăng nhập lại bằng mật khẩu mới.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    ),
    bottomNavigationBar: FormActionBar(
      children: [FilledButton(onPressed: _busy ? null : _submit, child: const Text('Lưu'))],
    ),
  );
}
