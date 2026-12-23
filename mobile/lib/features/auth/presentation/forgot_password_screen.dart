import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/page_width.dart';
import 'auth_controller.dart';
import 'password_field.dart';

/// Quên mật khẩu: nhận mã OTP qua số điện thoại, đặt mật khẩu mới và vào app luôn.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.phone = ''});

  /// Số đã nhập ở màn đăng nhập.
  final String phone;

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.phone);
  final _code = TextEditingController();
  final _password = TextEditingController();
  Timer? _timer;
  int _wait = 0;
  bool _sent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = accountError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
    final wait = await ref.read(authRepositoryProvider).requestReset(_phone.text);
    if (!mounted) return;
    setState(() {
      _sent = true;
      _wait = wait;
      _code.clear();
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  });

  Future<void> _reset() => _run(() async {
    await ref
        .read(authControllerProvider.notifier)
        .resetPassword(phone: _phone.text, code: _code.text, newPassword: _password.text);
    if (mounted) context.go('/');
  });

  void _submit() {
    if (!_form.currentState!.validate()) return;
    _sent ? _reset() : _send();
  }

  void _changePhone() {
    _timer?.cancel();
    setState(() {
      _sent = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Quên mật khẩu')),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: pagePadding(context, top: 8),
          children: [
            if (!_sent) ...[
              const Text('Nhập số điện thoại đã đăng ký. AgriFarm gửi mã 6 số tới số này để bạn đặt mật khẩu mới.'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(labelText: 'Số điện thoại'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Vui lòng nhập số điện thoại' : null,
                onFieldSubmitted: (_) => _submit(),
              ),
            ] else ...[
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Đã gửi mã tới '),
                  TextSpan(text: formatPhone(_phone.text), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const TextSpan(text: ' nếu số này có tài khoản. Mã dùng được trong 5 phút.'),
                ]),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                style: const TextStyle(fontSize: AppText.headline, letterSpacing: 6, fontWeight: FontWeight.w600),
                decoration: const InputDecoration(labelText: 'Mã 6 số'),
                validator: (v) => (v ?? '').length != 6 ? 'Vui lòng nhập đủ 6 số' : null,
              ),
              const SizedBox(height: 16),
              PasswordField(controller: _password, label: 'Mật khẩu mới', isNew: true, onSubmitted: _submit),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_sent ? 'Đổi mật khẩu và đăng nhập' : 'Gửi mã'),
            ),
            if (_sent) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy || _wait > 0 ? null : _send,
                child: Text(_wait > 0 ? 'Gửi lại mã sau $_wait giây' : 'Gửi lại mã'),
              ),
              TextButton(onPressed: _busy ? null : _changePhone, child: const Text('Dùng số điện thoại khác')),
            ],
          ],
        ),
      ),
    ),
  );
}
