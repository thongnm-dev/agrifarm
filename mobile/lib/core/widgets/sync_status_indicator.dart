import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../sync/sync_providers.dart';

/// Chỉ báo đồng bộ bắt buộc trên thanh trên cùng (WF mục 2). Chạm để mở WF-18.
/// Không chỉ dựa vào màu: luôn có biểu tượng và chữ.
class SyncStatusIndicator extends ConsumerWidget {
  const SyncStatusIndicator({super.key, this.compact = false});

  /// Chỉ giữ biểu tượng và con số (máy hẹp hoặc chữ hệ thống phóng to). Bên trong AppBar
  /// cỡ chữ đã bị giới hạn nên nơi gọi tự tính, xem [AppTopBar].
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(syncSummaryProvider).value ?? const SyncSummary();
    final offline = ref.watch(offlineProvider);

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
      _ when offline => (Icons.cloud_off, 'Ngoại tuyến', AppColors.textSecondary),
      SyncSummary(pending: > 0) => (
          Icons.cloud_upload_outlined,
          '${summary.pending} chờ đồng bộ',
          AppColors.warning
        ),
      _ => (Icons.cloud_done_outlined, 'Đã đồng bộ', AppColors.secondary),
    };

    return Semantics(
      button: true,
      label: 'Trạng thái đồng bộ: $label',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/sync'),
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
                      fontSize: 12, fontWeight: FontWeight.w600, color: color)),
            ],
          ]),
        ),
      ),
    );
  }
}
