import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../data/iot_repository.dart';
import '../domain/iot.dart';
import 'iot_widgets.dart';
import '../../../core/widgets/app_tile.dart';

/// Số đo IoT của vườn trên Tổng quan, card vườn và chi tiết vườn (Phase 1c).
/// Vườn không có cảm biến thì không hiện gì (ADR-018: không hiển thị số liệu chưa có nguồn).
OrchardIot? _summary(WidgetRef ref, String orchardId) =>
    ref.watch(iotOverviewProvider).value?.value.orchard(orchardId);

String _moistureText(OrchardIot s) {
  if (s.soilMoisture == null) return s.stale ? 'Mất số đo cảm biến' : 'Độ ẩm đất: chưa hiệu chuẩn';
  final v = 'Độ ẩm đất ${formatSensorNumber(s.soilMoisture!)}%';
  if (s.stale) return '$v · số đo cũ';
  return s.level == SensorLevel.unknown ? v : '$v · ${s.levelLabel}';
}

/// Dòng nhỏ trên card vườn (WF-03).
class OrchardMoistureLine extends ConsumerWidget {
  const OrchardMoistureLine({super.key, required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = _summary(ref, orchardId);
    if (s == null) return const SizedBox.shrink();
    final color = s.stale || s.soilMoisture == null ? AppColors.textSecondary : AppColors.readable(levelColor(s.level));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Icon(s.stale ? Icons.history : Icons.water_drop_outlined, size: 16, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(_moistureText(s), style: TextStyle(color: color, fontWeight: FontWeight.w600))),
        if (s.openAlerts > 0) ...[
          const SizedBox(width: 8),
          const Icon(Icons.warning_amber, size: 16, color: AppColors.warning),
          Text(' ${s.openAlerts} cảnh báo', style: const TextStyle(color: AppColors.warningText, fontSize: 12)),
        ],
      ]),
    );
  }
}

/// Thẻ cảm biến trong chi tiết vườn (WF-05) và Tổng quan khi chọn một vườn (WF-02).
class OrchardIotCard extends ConsumerWidget {
  const OrchardIotCard({super.key, required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = _summary(ref, orchardId);
    if (s == null) return const SizedBox.shrink();
    String fmt(double? v, String unit) => v == null ? '—' : '${formatSensorNumber(v)}$unit';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          onTap: () => context.go('/iot?orchard=$orchardId'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              MoistureRing(value: s.soilMoisture, level: s.level, stale: s.stale, size: 88),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Wrap: chữ lớn thì nhãn mức xuống dòng riêng thay vì bị ép dọc từng chữ.
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    const Text('Độ ẩm đất', style: TextStyle(fontWeight: FontWeight.w700)),
                    if (s.soilMoisture != null) LevelBadge(level: s.level, stale: s.stale, label: s.levelLabel),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    'Nhiệt độ ${fmt(s.airTemp, '°C')} · Ẩm KK ${fmt(s.airHumidity, '%')} · Mưa ${fmt(s.rainToday, '\u00A0mm')}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  Text(
                    s.moistureAt == null ? 'Chưa có số đo mới' : 'Cập nhật ${timeAgo(s.moistureAt)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  if (s.openAlerts > 0)
                    Text('${s.openAlerts} cảnh báo đang mở',
                        style: const TextStyle(fontSize: 12, color: AppColors.warningText, fontWeight: FontWeight.w600)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Tổng quan khi xem tất cả vườn: một dòng độ ẩm cho mỗi vườn có cảm biến.
class FarmMoistureCard extends ConsumerWidget {
  const FarmMoistureCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orchards = ref.watch(iotOverviewProvider).value?.value.orchards ?? const <OrchardIot>[];
    if (orchards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Column(children: [
          for (final s in orchards)
            AppTile(
              margin: AppTile.inset,
              dense: true,
              leading: Icon(Icons.water_drop_outlined,
                  color: s.stale || s.soilMoisture == null ? AppColors.textSecondary : levelColor(s.level)),
              title: Text(s.orchardName),
              subtitle: Text(_moistureText(s)),
              trailing: s.openAlerts > 0 ? const Icon(Icons.warning_amber, color: AppColors.warning) : null,
              onTap: () => context.go('/iot?orchard=${s.orchardId}'),
            ),
        ]),
      ),
    );
  }
}
