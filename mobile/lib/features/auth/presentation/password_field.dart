import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';

const minPasswordLength = 8;

/// Ô mật khẩu có nút hiện/ẩn. [isNew]: mật khẩu đặt mới, kiểm tra độ dài.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Mật khẩu',
    this.isNew = false,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool isNew;

  /// Kiểm tra thêm sau phần bắt buộc và độ dài.
  final String? Function(String value)? validator;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _obscure,
    autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.isNew ? 'Ít nhất $minPasswordLength ký tự' : null,
      suffixIcon: IconButton(
        tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
        icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    ),
    validator: (v) {
      final value = v ?? '';
      if (widget.isNew && value.length < minPasswordLength) return 'Mật khẩu cần ít nhất $minPasswordLength ký tự';
      if (value.isEmpty) return 'Vui lòng nhập mật khẩu';
      return widget.validator?.call(value);
    },
    onFieldSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
  );
}

/// Lỗi của các thao tác tài khoản. Thông báo mất mạng chung nói "dữ liệu vẫn được lưu trên máy",
/// không đúng ở đây vì đổi mật khẩu hay xóa tài khoản cần máy chủ.
String accountError(Object e) =>
    e is ApiException && e.isNetwork ? 'Không kết nối được máy chủ. Hãy kiểm tra mạng rồi thử lại.' : e.toString();
