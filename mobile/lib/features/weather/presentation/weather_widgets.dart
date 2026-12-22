import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../guest/presentation/guest_providers.dart';
import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show canConfirm;
import '../../iot/domain/iot.dart' show timeAgo;
import '../data/weather_repository.dart';
import '../domain/weather.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/collapsible_rows.dart';

const _muted = TextStyle(fontSize: 12, color: AppColors.textSecondary);

/// Khối thời tiết trên Tổng quan khi xem tất cả vườn: một dòng cho mỗi vườn có tọa độ.
/// Ẩn khi backend chưa nối nhà cung cấp thời tiết, hoặc khi mất mạng mà chưa từng tải.
class FarmWeatherCard extends ConsumerWidget {
  const FarmWeatherCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(weatherOverviewProvider).value;
    if (data == null || !data.value.enabled || data.value.items.isEmpty) return const SizedBox.shrink();
    final ov = data.value;
    // Vườn có cảnh báo phun thuốc lên đầu để không bị ẩn sau nút "Xem thêm".
    final located = [
      ...ov.items.where((i) => i.hasLocation && i.advisories.isNotEmpty),
      ...ov.items.where((i) => i.hasLocation && i.advisories.isEmpty),
    ];
    final missing = ov.items.length - located.length;
    final farm = ref.watch(currentFarmProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(children: [
                const Icon(Icons.wb_cloudy_outlined, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(child: Text('Thời tiết', style: TextStyle(fontWeight: FontWeight.w700))),
                if (data.stale || located.any((i) => i.stale)) const Text('Bản cũ', style: _muted),
              ]),
            ),
            // Gọn mỗi vườn một dòng (chạm để xem chi tiết); cảnh báo phun thuốc vẫn hiện thành dòng phụ.
            CollapsibleRows(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [for (final i in located) _CompactWeatherRow(item: i)],
            ),
            if (missing > 0)
              InkWell(
                onTap: canConfirm(farm.role) ? () => context.go('/orchards') : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      const Icon(Icons.location_off_outlined, size: 20, color: AppColors.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          located.isEmpty
                              ? 'Thêm vị trí GPS cho vườn để xem dự báo thời tiết'
                              : '$missing vườn chưa có vị trí GPS',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                      if (canConfirm(farm.role)) const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Khối thời tiết của một vườn (Tổng quan khi chọn vườn, chi tiết vườn).
class OrchardWeatherCard extends ConsumerWidget {
  const OrchardWeatherCard({super.key, required this.orchardId, this.hasLocation = true});
  final String orchardId;
  final bool hasLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Dự báo lấy qua máy chủ: không đăng nhập thì ẩn cả lời nhắc thêm GPS.
    if (ref.watch(isGuestProvider)) return const SizedBox.shrink();
    final farm = ref.watch(currentFarmProvider);
    if (!hasLocation) {
      if (!canConfirm(farm.role)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppTile(
          margin: AppTile.inset,
          leading: const Icon(Icons.add_location_alt_outlined, color: AppColors.primary),
          title: const Text('Thêm vị trí GPS của vườn'),
          subtitle: const Text('Để xem dự báo thời tiết đúng nơi vườn'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/orchards/$orchardId/edit'),
        ),
      );
    }
    final async = ref.watch(orchardWeatherProvider(orchardId));
    final data = async.value;
    if (data == null) {
      // Lỗi nhà cung cấp hoặc mất mạng chưa có bản lưu: không chiếm chỗ trên màn hình.
      if (async.hasError && async.error is ApiException && (async.error as ApiException).code == 'WEATHER_UNAVAILABLE') {
        return const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Card(child: ListTile(leading: Icon(Icons.cloud_off), title: Text('Chưa lấy được dự báo thời tiết'))),
        );
      }
      return const SizedBox.shrink();
    }
    final w = data.value;
    final now = w.current;
    final rain = w.hourly.take(w.rule.horizonHours).map((h) => h.precipProbPct ?? 0).fold<double>(0, (a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          onTap: () => context.push('/weather?orchard=$orchardId'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(now == null ? Icons.cloud_outlined : weatherCodeInfo(now.code).icon, size: 40, color: now == null ? AppColors.primary : weatherIconColor(now.code)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      now == null ? 'Thời tiết' : '${formatTemp(now.tempC)}C · ${weatherCodeInfo(now.code).label}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      [
                        if (now?.humidityPct != null) 'Độ ẩm ${now!.humidityPct!.round()}%',
                        'Mưa ${rain.round()}% trong ${w.rule.horizonHours} giờ tới',
                      ].join(' · '),
                      style: _muted,
                    ),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textSecondary),
              ]),
              for (final a in w.advisories) ...[
                const SizedBox(height: 8),
                AdvisoryBanner(advisory: a),
              ],
              const SizedBox(height: 4),
              Text(
                (w.stale || data.stale) ? 'Bản dự báo cũ · cập nhật ${timeAgo(w.fetchedAt)}' : 'Cập nhật ${timeAgo(w.fetchedAt)}',
                style: _muted,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class AdvisoryBanner extends StatelessWidget {
  const AdvisoryBanner({super.key, required this.advisory});
  final WeatherAdvisory advisory;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(advisory.icon, color: AppColors.warning, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(advisory.message)),
        ]),
      );
}

/// Một dòng thời tiết của vườn trên Tổng quan: biểu tượng, tên vườn, khả năng mưa, nhiệt độ.
class _CompactWeatherRow extends StatelessWidget {
  const _CompactWeatherRow({required this.item});
  final WeatherSummary item;

  @override
  Widget build(BuildContext context) {
    final i = item;
    final cur = i.current;
    final advisory = i.advisories.firstOrNull?.message;
    return InkWell(
      onTap: () => context.push('/weather?orchard=${i.orchardId}'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Icon(cur == null ? Icons.cloud_off : weatherCodeInfo(cur.code).icon, size: 22, color: cur == null ? AppColors.textSecondary : weatherIconColor(cur.code)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(i.orchardName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (advisory != null)
                  Text(advisory, style: const TextStyle(color: AppColors.warningText, fontWeight: FontWeight.w600, fontSize: 13))
                else if (i.unavailable || cur == null)
                  const Text('Chưa lấy được dự báo', style: _muted),
              ]),
            ),
            if (advisory != null) const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
            if (advisory == null && i.rainProbMaxPct != null) ...[
              const Icon(Icons.water_drop_outlined, size: 16, color: AppColors.textSecondary),
              Text(' ${i.rainProbMaxPct!.round()}%', style: const TextStyle(color: AppColors.textSecondary)),
            ],
            if (cur != null) ...[
              const SizedBox(width: 12),
              Text(formatTemp(cur.tempC), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ],
          ]),
        ),
      ),
    );
  }
}
