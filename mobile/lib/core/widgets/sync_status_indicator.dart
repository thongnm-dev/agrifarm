import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../features/guest/presentation/guest_providers.dart';
import '../sync/sync_providers.dart';

/// Chỉ báo đồng bộ bắt buộc trên thanh trên cùng (WF mục 2). Chạm để mở WF-18.
/// Không chỉ dựa vào màu: luôn có biểu tượng và chữ.
class SyncStatusIndicator extends ConsumerWidget {
  const SyncStatusIndicator({super.key, this.compact = false, this.compactWhenBusy = false});

  /// Chỉ giữ biểu tượng và con số (máy hẹp hoặc chữ hệ thống phóng to). Bên trong AppBar
  /// cỡ chữ đã bị giới hạn nên nơi gọi tự tính, xem [AppTopBar].
  final bool compact;

  /// Máy hơi hẹp: nhãn dài ("2 chờ đồng bộ", "Đang tải dữ liệu") chỉ còn biểu tượng và con số
  /// để không cắt chữ "AgriFarm"; "Đã đồng bộ" vẫn hiện đủ chữ.
  final bool compactWhenBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guest = ref.watch(isGuestProvider);
    final summary = guest ? const SyncSummary() : ref.watch(syncSummaryProvider).value ?? const SyncSummary();
    final offline = ref.watch(offlineProvider);
    final loaded = ref.watch(initialSyncDoneProvider).value ?? true;

    final count = summary.conflicts > 0
        ? summary.conflicts
        : summary.failed > 0
            ? summary.failed
            : (!offline && summary.pending > 0 ? summary.pending : 0);

    final (IconData icon, String label, Color color) = switch (summary) {
      SyncSummary(conflicts: > 0) => (
          Icons.error_outline,
          '${summary.conflicts} xung đột',
          AppColors.error
        ),
      SyncSummary(failed: > 0) => (
          Icons.sync_problem,
          '${summary.failed} lỗi đồng bộ',
          AppColors.error
        ),
      _ when guest => (Icons.phone_android, 'Chưa đăng nhập', AppColors.textSecondary),
      _ when offline => (Icons.cloud_off, 'Ngoại tuyến', AppColors.textSecondary),
      _ when !loaded => (Icons.cloud_download_outlined, 'Đang tải dữ liệu', AppColors.warningText),
      SyncSummary(pending: > 0) => (
          Icons.cloud_upload_outlined,
          '${summary.pending} chờ đồng bộ',
          AppColors.warningText
        ),
      _ => (Icons.cloud_done_outlined, 'Đã đồng bộ', AppColors.successText),
    };

    final done = icon == Icons.cloud_done_outlined;
    final compact = this.compact || (compactWhenBusy && !done);
    return Semantics(
      button: true,
      label: guest ? 'Chưa đăng nhập, dữ liệu chỉ lưu trên máy này' : 'Trạng thái đồng bộ: $label',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/sync'),
        // Viên nhìn thấy cao 36, vùng chạm đủ 48.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: compact ? 20 : 16, color: color),
            if (!compact || count > 0) ...[
              const SizedBox(width: 4),
              Text(compact ? '$count' : label,
                  style: TextStyle(
                      fontSize: AppText.chart, fontWeight: FontWeight.w600, color: color)),
            ],
          ]),
        ),
        ),
        ),
      ),
    );
  }
}
