import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../network/api_exception.dart';
import '../sync/sync_providers.dart';
import 'empty_state.dart';
import 'soft_widgets.dart';

/// Câu giải thích lỗi tải dữ liệu cho người dùng, không bao giờ hiện chữ kỹ thuật của exception.
/// [error] = null: chưa có bản lưu nào trên máy và đang không có mạng.
String loadErrorText(Object? error) => switch (error) {
  null || ApiException(isNetwork: true) => 'Kiểm tra mạng rồi thử lại. Dữ liệu đã ghi trên máy vẫn còn nguyên.',
  ApiException(statusCode: final s?) when s >= 500 => 'Máy chủ đang bận hoặc gặp lỗi. Hãy thử lại sau ít phút.',
  final ApiException e => e.message,
  _ => 'Đã có lỗi khi đọc dữ liệu. Hãy thử lại.',
};

/// Trạng thái "không tải được" dùng chung: nói rõ thiếu gì, có nút Thử lại, và tự tải lại khi có mạng.
class LoadError extends ConsumerStatefulWidget {
  const LoadError({super.key, required this.what, required this.error, required this.onRetry, this.compact = false});

  /// Tên dữ liệu, viết thường: "danh sách đơn hàng".
  final String what;
  final Object? error;

  /// Thường là `() => ref.refresh(provider.future)`; nút quay vòng cho tới khi xong.
  final Future<Object?> Function() onRetry;

  /// Nằm giữa các khối khác (một thẻ) thay vì chiếm cả màn.
  final bool compact;

  @override
  ConsumerState<LoadError> createState() => _LoadErrorState();
}

class _LoadErrorState extends ConsumerState<LoadError> {
  bool _busy = false;

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onRetry();
    } catch (_) {
      // Vẫn lỗi: provider dựng lại widget này với lỗi mới.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(offlineProvider, (before, now) {
      if (before == true && !now) _retry();
    });
    final title = 'Chưa tải được ${widget.what}';
    final text = loadErrorText(widget.error);
    final icon = switch (widget.error) {
      null || ApiException(isNetwork: true) => Icons.cloud_off_outlined,
      _ => Icons.error_outline,
    };
    final button = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size(140, 48)),
      onPressed: _busy ? null : _retry,
      icon: _busy
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.refresh),
      label: Text(_busy ? 'Đang tải…' : 'Thử lại'),
    );
    if (!widget.compact) {
      return Center(
        child: SingleChildScrollView(child: EmptyState(icon: icon, title: title, message: text, action: button)),
      );
    }
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 4),
        Text(text, style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 10),
        button,
      ]),
    );
  }
}
