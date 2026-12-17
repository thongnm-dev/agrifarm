import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show canConfirm;
import '../../iot/domain/iot.dart' show timeAgo;
import '../data/weather_repository.dart';
import '../domain/weather.dart';
import '../../../core/widgets/app_tile.dart';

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
    final located = ov.items.where((i) => i.hasLocation).toList();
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
            for (final i in located)
              AppTile(
                margin: AppTile.inset,
                dense: true,
                leading: Icon(
                  i.current == null ? Icons.cloud_off : weatherCodeInfo(i.current!.code).icon,
                  color: AppColors.primary,
                ),
                title: Text(i.orchardName),
                subtitle: Text(_line(i, ov.horizonHours)),
                trailing: i.advisories.isEmpty
                    ? (i.current == null ? null : Text(formatTemp(i.current!.tempC),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)))
                    : const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                onTap: () => context.push('/weather?orchard=${i.orchardId}'),
              ),
            if (missing > 0)
              AppTile(
                margin: AppTile.inset,
                dense: true,
                leading: const Icon(Icons.location_off_outlined, color: AppColors.textSecondary),
                title: Text(located.isEmpty
                    ? 'Thêm vị trí GPS cho vườn để xem dự báo thời tiết'
                    : '$missing vườn chưa có vị trí GPS'),
                trailing: canConfirm(farm.role) ? const Icon(Icons.chevron_right) : null,
                onTap: canConfirm(farm.role) ? () => context.go('/orchards') : null,
              ),
          ]),
        ),
      ),
    );
  }

  static String _line(WeatherSummary i, int horizon) {
    if (i.unavailable || i.current == null) return 'Chưa lấy được dự báo';
    if (i.advisories.isNotEmpty) return i.advisories.first.message;
    return [
      weatherCodeInfo(i.current!.code).label,
      if (i.rainProbMaxPct != null) 'Mưa ${i.rainProbMaxPct!.round()}% trong $horizon giờ tới',
    ].join(' · ');
  }
}

/// Khối thời tiết của một vườn (Tổng quan khi chọn vườn, chi tiết vườn).
class OrchardWeatherCard extends ConsumerWidget {
  const OrchardWeatherCard({super.key, required this.orchardId, this.hasLocation = true});
  final String orchardId;
  final bool hasLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                Icon(now == null ? Icons.cloud_outlined : weatherCodeInfo(now.code).icon, size: 40, color: AppColors.primary),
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
