import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'page_width.dart';

/// Thanh nút lưu cố định ở đáy form (đặt vào `Scaffold.bottomNavigationBar`):
/// người dùng không phải cuộn hết form mới thấy nút Lưu. Bàn phím mở thì thanh đi lên theo.
class FormActionBar extends StatelessWidget {
  const FormActionBar({super.key, required this.children, this.footer});

  /// Các nút, xếp ngang và chia đều chiều rộng.
  final List<Widget> children;

  /// Dòng phụ dưới hàng nút (ví dụ "Xác nhận và tạo phiếu bán").
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: pagePadding(context, top: 10, bottom: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: children[i]),
                    ],
                  ],
                ),
                ?footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nội dung cuộn với thanh nút lưu ghim ở đáy, cho màn mà nút chỉ có sau khi tải xong dữ liệu
/// (khi đó không đặt được [FormActionBar] vào `bottomNavigationBar`). [action] = null: không có quyền sửa.
class ScrollWithActionBar extends StatelessWidget {
  const ScrollWithActionBar({super.key, required this.child, required this.action});
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(children: [
    Expanded(child: child),
    if (action != null) FormActionBar(children: [action!]),
  ]);
}

/// Hỏi trước khi rời form đang nhập dở (nút Quay lại, vuốt ngược của hệ thống).
/// Lưu xong gọi `context.pop()` trực tiếp nên không bị hỏi.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDiscard(context);
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: child,
    );
  }
}

Future<bool> confirmDiscard(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Bỏ thông tin đang nhập?'),
      content: const Text('Những gì bạn vừa nhập trên màn này sẽ không được lưu.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nhập tiếp')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Bỏ', style: TextStyle(color: AppColors.error)),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Thông báo ngắn ở đáy màn hình. Ẩn thông báo đang hiện trước khi hiện cái mới: thông báo
/// "Đã lưu" của màn trước không được che mất lỗi người dùng vừa gặp (các SnackBar xếp hàng).
/// [success]: báo đã lưu xong, nền xanh có dấu tích và hiện lâu hơn để người ít dùng điện thoại
/// kịp thấy là việc đã được ghi lại.
void showSnack(BuildContext context, String message, {bool success = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      success
          ? SnackBar(
              backgroundColor: AppColors.primary,
              duration: const Duration(seconds: 5),
              content: Row(children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(child: Text(message, style: const TextStyle(fontSize: AppText.titleSmall, color: Colors.white))),
              ]),
            )
          : SnackBar(content: Text(message)),
    );
}

/// Nút chính trong AlertDialog. Theme cho FilledButton cao 52 và rộng hết dòng (hợp với form),
/// nhưng trong hộp thoại thì nút rộng hết dòng đẩy "Hủy" lên một dòng riêng, trông lệch.
final dialogButtonStyle = FilledButton.styleFrom(minimumSize: const Size(96, 44));

/// Kiểm tra form; có ô sai thì cuộn tới ô sai đầu tiên, vì nút Lưu cố định nên ô đó có thể đang khuất.
bool validateAndReveal(GlobalKey<FormState> form) {
  final invalid = form.currentState!.validateGranularly();
  if (invalid.isEmpty) return true;
  Scrollable.ensureVisible(invalid.first.context, alignment: 0.2, duration: const Duration(milliseconds: 250));
  return false;
}
