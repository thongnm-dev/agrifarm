import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../domain/orchard.dart';

/// Card vườn trên WF-03. Chỉ hiện số liệu Phase 1a đã có nguồn (ADR-018).
class OrchardCard extends StatelessWidget {
  const OrchardCard({super.key, required this.orchard, this.onTap, this.footer});

  final Orchard orchard;
  final VoidCallback? onTap;

  /// Dòng bổ sung dưới cùng, ví dụ độ ẩm đất từ cảm biến (Phase 1c).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final o = orchard;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.park, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.name,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  if (o.code != null || o.plantingAreaCode != null)
                    Text(
                      [o.code, o.plantingAreaCode].whereType<String>().join(' · '),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                ]),
              ),
              StatusChip(status: o.displayStatus),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 4, children: [
              _Meta(Icons.straighten, formatHectare(o.areaHa)),
              _Meta(Icons.forest, '${formatNumber(o.treeCount)} cây'),
              _Meta(Icons.grid_view, '${o.blockCount} khu vực'),
            ]),
            ?footer,
            if (o.syncState != SyncState.synced) ...[
              const SizedBox(height: 8),
              PendingSyncLabel(state: o.syncState),
            ],
          ]),
        ),
      ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status.label,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class PendingSyncLabel extends StatelessWidget {
  const PendingSyncLabel({super.key, required this.state});
  final SyncState state;

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = switch (state) {
      SyncState.conflict => (Icons.error_outline, 'Xung đột đồng bộ', AppColors.error),
      SyncState.failed => (Icons.sync_problem, 'Đồng bộ lỗi', AppColors.error),
      _ => (Icons.cloud_upload_outlined, 'Chờ đồng bộ', AppColors.warning),
    };
    return Row(children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Text(text, style: TextStyle(fontSize: 12, color: color)),
    ]);
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(text),
      ]);
}
