import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../network/api_exception.dart';
import 'form_widgets.dart';
import 'controller_scope.dart';

/// Bảng chi tiết một bản ghi đã lưu (hoạt động, thu hoạch, khoản thu/chi) với hai thao tác
/// người quản lý cần: xác nhận bản nháp và hủy bản ghi ghi sai.
///
/// Trước đây chạm vào các dòng này không làm gì: bản nháp công nhân ghi không có chỗ để xác nhận,
/// và bản ghi sai không có cách hủy trên app.
Future<void> showRecordSheet(
  BuildContext context, {
  required String title,
  required String status,
  required List<(String, String)> lines,
  required bool canManage,
  required Future<void> Function() onConfirm,
  required Future<void> Function(String? reason) onCancel,
  VoidCallback? onEdit,
  String draftNote = 'Bản nháp chưa được tính vào chi phí, tồn kho và báo cáo.',
}) {
  final isDraft = status == 'DRAFT';
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Trên các tab chính, nút "+" của khung app nằm đè lên bảng nếu mở bằng navigator của tab.
    useRootNavigator: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
                ),
                StatusBadge(status: status),
              ],
            ),
            const SizedBox(height: 12),
            for (final (label, value) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(label, style: const TextStyle(color: AppColors.textSecondary)),
                    ),
                    Expanded(
                      child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            if (isDraft) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.warningSoft, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  canManage ? draftNote : 'Bản nháp đang chờ chủ vườn hoặc quản lý xác nhận.',
                  style: const TextStyle(color: AppColors.warningText),
                ),
              ),
            ],
            if (isDraft && onEdit != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () {
                  Navigator.pop(ctx);
                  onEdit();
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Sửa'),
              ),
            ],
            if (canManage) ...[
              SizedBox(height: isDraft && onEdit != null ? 8 : 16),
              if (isDraft)
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      await onConfirm();
                      if (context.mounted) showSnack(context, 'Đã xác nhận', success: true);
                    } catch (e) {
                      if (context.mounted) showSnack(context, _errorText(e));
                    }
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Xác nhận'),
                ),
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size.fromHeight(48)),
                onPressed: () async {
                  final reason = await askCancelReason(ctx, needReason: !isDraft);
                  if (reason == null) return;
                  if (ctx.mounted) Navigator.pop(ctx);
                  try {
                    await onCancel(reason.isEmpty ? null : reason);
                    if (context.mounted) showSnack(context, 'Đã hủy bản ghi');
                  } catch (e) {
                    if (context.mounted) showSnack(context, _errorText(e));
                  }
                },
                icon: const Icon(Icons.delete_outline),
                label: Text(isDraft ? 'Xóa bản nháp' : 'Hủy bản ghi này'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Thao tác cần mạng (phiếu nhập kho) có thể lỗi: báo lại thay vì báo thành công.
String _errorText(Object e) => e is ApiException
    ? (e.isNetwork ? 'Không có mạng. Hãy thử lại khi có mạng.' : e.message)
    : 'Chưa lưu được, hãy thử lại.';

/// Hỏi lại trước khi hủy. Bản đã xác nhận bắt buộc ghi lý do (server lưu vào nhật ký sửa đổi).
/// Trả về null nếu người dùng bỏ qua, chuỗi rỗng nếu không cần lý do.
Future<String?> askCancelReason(BuildContext context, {required bool needReason}) {
  final reason = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => ControllerScope(controllers: [reason], child: StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        scrollable: true,
        title: Text(needReason ? 'Hủy bản ghi đã xác nhận?' : 'Xóa bản nháp?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!needReason) const Text('Bản nháp sẽ bị bỏ, không ảnh hưởng số liệu.'),
            // Ô lý do đứng trước lời giải thích để không bị bàn phím che trên máy nhỏ.
            if (needReason) ...[
              const SizedBox(height: 8),
              TextField(
                controller: reason,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Lý do hủy *', hintText: 'Ví dụ: ghi nhầm vườn'),
                onChanged: (_) => setLocal(() {}),
              ),
              const SizedBox(height: 12),
              const Text('Số liệu chi phí, tồn kho và báo cáo sẽ được tính lại như chưa ghi bản này.'),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Không')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(96, 44)),
            onPressed: needReason && reason.text.trim().isEmpty ? null : () => Navigator.pop(ctx, reason.text.trim()),
            child: Text(needReason ? 'Hủy bản ghi' : 'Xóa'),
          ),
        ],
      ),
    )),
  );
}

/// Nhãn trạng thái nhỏ: Nháp (vàng), Đã xác nhận (xanh), Đã hủy (xám). Không trông giống nút bấm.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'DRAFT' => ('Nháp', AppColors.warningText),
      'CONFIRMED' => ('Đã xác nhận', AppColors.successText),
      'CANCELLED' => ('Đã hủy', AppColors.textSecondary),
      _ => (status, AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: AppText.caption),
      ),
    );
  }
}
