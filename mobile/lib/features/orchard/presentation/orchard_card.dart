import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../guest/presentation/guest_providers.dart';
import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../domain/orchard.dart';

/// Thẻ vườn trên WF-03 theo mockup: ảnh vườn bên trái, tên, diện tích · số cây, chip trạng thái.
/// Chỉ hiện số liệu đã có nguồn (ADR-018). Chưa có ảnh chụp thì vẽ ảnh minh họa.
class OrchardCard extends StatelessWidget {
  const OrchardCard({super.key, required this.orchard, this.onTap, this.footer, this.seed = 0, this.profit});

  final Orchard orchard;
  final VoidCallback? onTap;

  /// Dòng bổ sung dưới cùng, ví dụ độ ẩm đất từ cảm biến (Phase 1c).
  final Widget? footer;

  /// Lợi nhuận mùa vụ hiện tại; null = không hiện (công nhân, chế độ đơn giản, chưa tải được).
  final double? profit;

  /// Thứ tự trong danh sách, để ảnh minh họa của các vườn khác nhau một chút.
  final int seed;

  @override
  Widget build(BuildContext context) {
    final o = orchard;
    return SoftCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(
            width: 96,
            height: 80,
            child: OrchardCover(seed: seed, borderRadius: BorderRadius.circular(12)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                [
                  if (o.areaHa != null) formatHectare(o.areaHa),
                  '${formatNumber(o.treeCount)} cây',
                  if (o.blockCount > 1) '${o.blockCount} khu',
                ].join(' · '),
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              StatusChip(status: o.displayStatus),
              if (profit != null) ...[
                const SizedBox(height: 4),
                Text.rich(TextSpan(children: [
                  const TextSpan(text: 'Lợi nhuận vụ: ', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  TextSpan(
                    text: formatVnd(profit!),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: profit! < 0 ? AppColors.error : AppColors.textPrimary,
                    ),
                  ),
                ])),
              ],
            ]),
          ),
          if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.textTertiary),
        ]),
        if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: footer),
        if (o.syncState != SyncState.synced) ...[
          const SizedBox(height: 6),
          Padding(padding: const EdgeInsets.only(left: 4), child: PendingSyncLabel(state: o.syncState)),
        ],
      ]),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final OrchardDisplayStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      OrchardDisplayStatus.active => AppColors.secondary,
      OrchardDisplayStatus.preparing => AppColors.warning,
      _ => AppColors.textSecondary,
    };
    return StatusPill(status.label, color: color);
  }
}

/// Không đăng nhập thì không có đồng bộ, nhãn này ẩn.
class PendingSyncLabel extends ConsumerWidget {
  const PendingSyncLabel({super.key, required this.state});
  final SyncState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isGuestProvider)) return const SizedBox.shrink();
    final (icon, text, color) = switch (state) {
      SyncState.conflict => (Icons.error_outline, 'Xung đột đồng bộ', AppColors.error),
      SyncState.failed => (Icons.sync_problem, 'Đồng bộ lỗi', AppColors.error),
      _ => (Icons.cloud_upload_outlined, 'Chờ đồng bộ', AppColors.warningText),
    };
    return Row(children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Text(text, style: TextStyle(fontSize: 12, color: color)),
    ]);
  }
}
