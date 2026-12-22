import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/providers.dart';
import '../../guest/data/local_farm.dart';
import '../../guest/presentation/account_required.dart';
import '../domain/auth_state.dart';
import 'auth_controller.dart';

/// WF-01 Đăng nhập: số điện thoại + mật khẩu.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider).value;
    final wasGuest = auth is SignedIn && auth.isGuest;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(_phone.text, _password.text);
      // Đăng nhập khi đang dùng không tài khoản: màn này được mở chồng lên app nên tự quay về Tổng quan.
      if (mounted && wasGuest) context.go('/');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continueAsGuest() async {
    // Phiên hết hạn: trên máy còn dữ liệu của tài khoản trước, có thể có bản chưa đồng bộ.
    final leftover = await ref.read(databaseProvider).hasAccountData();
    if (!mounted) return;
    if (leftover) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xóa dữ liệu của tài khoản trước?'),
          content: const Text(
            'Trên máy còn dữ liệu của tài khoản đã đăng nhập trước đây, có thể có bản ghi chưa đồng bộ. '
            'Đăng nhập lại tài khoản đó để giữ dữ liệu. Nếu dùng không đăng nhập, dữ liệu này sẽ bị xóa khỏi máy.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Quay lại')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xóa và tiếp tục', style: TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await ref.read(authControllerProvider.notifier).continueAsGuest(discardAccountData: leftover);
    // Router cho khách ở lại màn đăng nhập (để chuyển dữ liệu lên tài khoản) nên phải tự rời đi.
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider).value;
    final reason = auth is SignedOut ? auth.reason : null;
    final guest = auth is SignedIn && auth.isGuest;
    return Scaffold(
      appBar: guest ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.eco, size: 64, color: AppColors.primary),
                  const SizedBox(height: 8),
                  Text('AgriFarm',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary)),
                  const Text('Quản lý vườn sầu riêng',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 32),
                  if (reason != null) _Banner(reason),
                  if (guest && auth.farm != null) KeepLocalDataNote(farmName: auth.farm!.name),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    decoration: const InputDecoration(labelText: 'Số điện thoại'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Vui lòng nhập số điện thoại'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                        icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Vui lòng nhập mật khẩu'
                        : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: AppColors.error)),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Đăng nhập'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Đặt lại mật khẩu qua OTP sẽ có trong bản cập nhật tới. '
                              'Vui lòng liên hệ hỗ trợ.')),
                    ),
                    child: const Text('Quên mật khẩu?'),
                  ),
                  TextButton(
                    onPressed: () => context.push('/register'),
                    child: const Text('Chưa có tài khoản? Đăng ký'),
                  ),
                  if (!guest) ...[
                    const Divider(height: 32),
                    OutlinedButton(
                      onPressed: _busy ? null : _continueAsGuest,
                      child: const Text('Dùng không cần đăng nhập'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Không cần mạng. Dữ liệu chỉ lưu trên máy này, sau này đăng ký vẫn giữ được.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ]),
      );
}
