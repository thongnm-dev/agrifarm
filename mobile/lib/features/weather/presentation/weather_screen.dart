import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/soft_widgets.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show canConfirm;
import '../../iot/domain/iot.dart' show formatSensorNumber, timeAgo;
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../data/weather_repository.dart';
import '../domain/weather.dart';
import 'weather_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/load_error.dart';

const _muted = TextStyle(fontSize: 12, color: AppColors.textSecondary);

/// WF-15 Dự báo thời tiết theo vườn: hiện tại, Hôm nay / 7 ngày / Theo giờ, gợi ý dời lịch phun.
class WeatherScreen extends ConsumerStatefulWidget {
  const WeatherScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends ConsumerState<WeatherScreen> {
  String? _orchardId;
  String _tab = 'today';

  @override
  void initState() {
    super.initState();
    _orchardId = widget.orchardId;
  }

  Future<void> _pickOrchard(List<Orchard> located) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => ListView(shrinkWrap: true, children: [
        for (final o in located)
          AppTile(
            margin: AppTile.inset,
            leading: const Icon(Icons.place_outlined),
            title: Text(o.name),
            subtitle: o.address == null ? null : Text(o.address!),
            onTap: () => Navigator.pop(ctx, o.id),
          ),
      ]),
    );
    if (v != null) setState(() => _orchardId = v);
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final located = orchards.where((o) => o.hasLocation).toList();
    final id = _orchardId ?? located.firstOrNull?.id;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dự báo thời tiết'),
        actions: [
          if (canConfirm(farm.role))
            IconButton(
              tooltip: 'Ngưỡng gợi ý phun thuốc',
              icon: const Icon(Icons.tune),
              onPressed: () => context.push('/weather/advisory-rule'),
            ),
        ],
      ),
      body: id == null
          ? _NoLocation(canEdit: canConfirm(farm.role))
          : RefreshIndicator(
              onRefresh: () => ref.refresh(orchardWeatherProvider(id).future),
              child: _body(id, located),
            ),
    );
  }

  Widget _body(String id, List<Orchard> located) {
    final async = ref.watch(orchardWeatherProvider(id));
    final orchard = located.where((o) => o.id == id).firstOrNull;
    final header = AppTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.place, color: AppColors.primary),
      title: Text(orchard?.name ?? async.value?.value.orchardName ?? 'Vườn',
          style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: orchard?.address == null ? null : Text(orchard!.address!),
      trailing: located.length > 1 ? const Icon(Icons.expand_more) : null,
      onTap: located.length > 1 ? () => _pickOrchard(located) : null,
    );
    final data = async.value;
    if (data == null) {
      final err = async.error;
      final msg = switch (err) {
        ApiException(code: 'ORCHARD_NO_LOCATION') => 'Vườn chưa có tọa độ GPS.',
        _ => null,
      };
      return ListView(padding: pagePadding(context), children: [
        header,
        const SizedBox(height: 24),
        if (async.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (err is ApiException && err.code == 'ORCHARD_NO_LOCATION')
          Text(msg!)
        else
          LoadError(
            what: 'dự báo thời tiết',
            error: err,
            onRetry: () => ref.refresh(orchardWeatherProvider(id).future),
            compact: true,
          ),
      ]);
    }
    final w = data.value;
    final now = w.current;
    return ListView(padding: pagePadding(context, top: 8, bottom: 32), children: [
      header,
      if (now != null) _NowCard(now: now, today: w.daily.firstOrNull, hours: w.hourly, place: orchard?.address ?? orchard?.name),
      for (final a in w.advisories) ...[const SizedBox(height: 8), AdvisoryBanner(advisory: a)],
      if (!w.rule.enabled)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Gợi ý dời lịch phun đang tắt.', style: _muted)),
      if (_tab == 'hourly') ...[
        SectionHeader('Theo giờ', action: 'Dự báo 7 ngày', onAction: () => setState(() => _tab = 'today')),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(children: [for (final h in w.hourly) _HourTile(hour: h)]),
        ),
      ] else ...[
        SectionHeader('Dự báo 7 ngày', action: 'Xem theo giờ', onAction: () => setState(() => _tab = 'hourly')),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(children: [
            for (final (i, d) in w.daily.indexed) ...[
              if (i > 0) const Divider(),
              _DayTile(day: d),
            ],
          ]),
        ),
      ],
      const SizedBox(height: 16),
      Text(
        [
          'Nguồn: ${w.provider == 'open-meteo' ? 'Open-Meteo' : w.provider}',
          'cập nhật ${timeAgo(w.fetchedAt)}',
          if (w.stale || data.stale) 'bản dự báo cũ',
        ].join(' · '),
        style: _muted,
      ),
      const Text(
        'Gợi ý chỉ dựa trên dự báo thời tiết, không phải khuyến cáo kỹ thuật.',
        style: _muted,
      ),
    ]);
  }
}

class _NoLocation extends StatelessWidget {
  const _NoLocation({required this.canEdit});
  final bool canEdit;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.location_off_outlined, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            const Text('Chưa có vườn nào có vị trí GPS', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              canEdit
                  ? 'Mở một vườn, chọn Sửa và thêm vị trí để xem dự báo đúng nơi vườn.'
                  : 'Nhờ chủ vườn thêm vị trí GPS cho vườn.',
              textAlign: TextAlign.center,
            ),
            if (canEdit) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(80, 40)),
                onPressed: () => context.go('/orchards'),
                child: const Text('Đến danh sách vườn'),
              ),
            ],
          ]),
        ),
      );
}

/// Thẻ thời tiết hiện tại theo mockup: nền trời xanh nhạt, biểu tượng màu, nhiệt độ lớn ở giữa,
/// dải 3 giờ một mốc ở dưới.
class _NowCard extends StatelessWidget {
  const _NowCard({required this.now, required this.today, required this.hours, this.place});
  final WeatherNow now;
  final WeatherDay? today;
  final List<WeatherHour> hours;
  final String? place;

  @override
  Widget build(BuildContext context) {
    final info = weatherCodeInfo(now.code);
    final rain = hours.take(6).map((h) => h.precipProbPct ?? 0).fold<double>(0, (a, b) => a > b ? a : b);
    final picks = [for (var i = 0; i < hours.length && i < 24; i += 3) hours[i]];
    Widget fact(IconData icon, String text) => Row(children: [
      Icon(icon, size: 18, color: AppColors.info),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
    ]);
    final facts = [
      if (now.humidityPct != null) fact(Icons.water_drop_outlined, 'Độ ẩm ${now.humidityPct!.round()}%'),
      fact(Icons.umbrella_outlined, 'Mưa ${rain.round()}%'),
      if (now.windKmh != null) fact(Icons.air, 'Gió ${now.windKmh!.round()} km/h'),
      if (now.uvIndex != null) fact(Icons.wb_sunny_outlined, 'UV ${now.uvIndex!.round()}'),
    ];
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFCFE8FA), Color(0xFFF2F8FD)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(info.icon, color: weatherIconColor(now.code), size: 64),
          const SizedBox(width: 14),
          Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${now.tempC.round()}°C', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.1)),
            Text(info.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ])),
        ]),
        if (today != null) ...[
          const SizedBox(height: 4),
          Text('Cao ${formatTemp(today!.maxC)} · Thấp ${formatTemp(today!.minC)}', style: const TextStyle(color: AppColors.textSecondary)),
        ],
        const SizedBox(height: 10),
        // Lưới 2×2 thẳng cột; trước đây bốn chỉ số xuống dòng lệch nhau tùy bề ngang máy.
        for (var i = 0; i < facts.length; i += 2)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: facts[i]),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < facts.length ? facts[i + 1] : const SizedBox.shrink()),
            ]),
          ),
        const SizedBox(height: 12),
        const Divider(color: Color(0x22000000)),
        const SizedBox(height: 8),
        // Cao theo nội dung nên chữ phóng to không bị cắt.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, h) in picks.indexed)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                child: SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(58),
                  child: Column(children: [
                    Text('${h.time.hour.toString().padLeft(2, '0')}h', style: _muted),
                    const SizedBox(height: 4),
                    Icon(weatherCodeInfo(h.code).icon, color: weatherIconColor(h.code), size: 26),
                    const SizedBox(height: 4),
                    Text(formatTemp(h.tempC), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '${(h.precipProbPct ?? 0).round()}%',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.info),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Text(
          now.observed
              ? 'Quan trắc lúc ${DateFormat('HH:mm').format(now.time)}'
              : 'Ước tính lúc ${DateFormat('HH:mm').format(now.time)} cho đúng vị trí vườn (không phải trạm đo)',
          textAlign: TextAlign.center,
          style: _muted,
        ),
      ]),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.day});
  final WeatherDay day;

  @override
  Widget build(BuildContext context) {
    final info = weatherCodeInfo(day.code);
    final large = isLargeText(context);
    final temps = Text(
      '${formatTemp(day.maxC)} / ${formatTemp(day.minC)}',
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(48),
          child: Column(children: [
            Text(weekdayShort(day.date), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(DateFormat('dd/MM').format(day.date), style: _muted),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(info.icon, color: weatherIconColor(day.code), size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text(info.label)),
            ]),
            // Wrap từng chỉ số: để chung một chuỗi thì xuống dòng giữa "km/" và "h".
            Wrap(spacing: 10, children: [
              for (final part in [
                if (day.precipProbPct != null) 'Mưa ${day.precipProbPct!.round()}%',
                if (day.precipMm != null && day.precipMm! > 0) '${formatSensorNumber(day.precipMm!)} mm',
                if (day.windMaxKmh != null) 'Gió ${day.windMaxKmh!.round()} km/h',
              ])
                Text(part, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            ]),
            if (large) temps,
          ]),
        ),
        if (!large) ...[const SizedBox(width: 8), temps],
      ]),
    );
  }
}

class _HourTile extends StatelessWidget {
  const _HourTile({required this.hour});
  final WeatherHour hour;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: Text(DateFormat('HH:mm\ndd/MM').format(hour.time), style: _muted),
        title: Row(children: [
          Icon(weatherCodeInfo(hour.code).icon, color: weatherIconColor(hour.code), size: 20),
          const SizedBox(width: 8),
          Text(formatTemp(hour.tempC), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        subtitle: Text([
          'Mưa ${(hour.precipProbPct ?? 0).round()}%',
          if (hour.windKmh != null) 'Gió ${hour.windKmh!.round()} km/h',
        ].join(' · ')),
      );
}

/// Ngưỡng gợi ý "cân nhắc dời lịch phun" của trang trại (quản lý trở lên).
class AdvisoryRuleScreen extends ConsumerStatefulWidget {
  const AdvisoryRuleScreen({super.key});

  @override
  ConsumerState<AdvisoryRuleScreen> createState() => _AdvisoryRuleScreenState();
}

class _AdvisoryRuleScreenState extends ConsumerState<AdvisoryRuleScreen> {
  AdvisoryRule? _rule;
  bool _saving = false;

  Future<void> _save() async {
    final farm = ref.read(currentFarmProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(weatherRepositoryProvider).saveRule(farm.id, _rule!);
      ref.invalidate(advisoryRuleProvider);
      ref.invalidate(orchardWeatherProvider);
      ref.invalidate(weatherOverviewProvider);
      if (mounted) context.pop();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.isNetwork ? 'Cần kết nối mạng để lưu' : e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(advisoryRuleProvider);
    _rule ??= async.value;
    final r = _rule;
    return Scaffold(
      appBar: AppBar(title: const Text('Gợi ý dời lịch phun')),
      body: r == null
          ? Center(
              child: async.hasError
                  ? LoadError(
                      what: 'cài đặt gợi ý',
                      error: async.error,
                      onRetry: () => ref.refresh(advisoryRuleProvider.future),
                    )
                  : const CircularProgressIndicator(),
            )
          : ScrollWithActionBar(
              action: FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu')),
              child: ListView(padding: pagePadding(context), children: [
              const Text(
                'App gợi ý "Cân nhắc dời lịch phun thuốc" khi dự báo cho thấy mưa hoặc gió vượt ngưỡng dưới đây. '
                'Đây chỉ là gợi ý theo thời tiết, không phải khuyến cáo kỹ thuật.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bật gợi ý'),
                value: r.enabled,
                onChanged: (v) => setState(() => _rule = _copy(r, enabled: v)),
              ),
              _SliderRow(
                label: 'Khả năng mưa từ',
                value: r.rainProbPct.toDouble(),
                min: 10,
                max: 100,
                divisions: 18,
                display: '${r.rainProbPct}%',
                onChanged: (v) => setState(() => _rule = _copy(r, rain: v.round())),
              ),
              _SliderRow(
                label: 'Trong khoảng',
                value: r.horizonHours.toDouble(),
                min: 1,
                max: 24,
                divisions: 23,
                display: '${r.horizonHours} giờ tới',
                onChanged: (v) => setState(() => _rule = _copy(r, horizon: v.round())),
              ),
              _SliderRow(
                label: 'Gió từ',
                value: r.windKmh,
                min: 5,
                max: 80,
                divisions: 75,
                display: '${r.windKmh.round()} km/h',
                onChanged: (v) => setState(() => _rule = _copy(r, wind: v.roundToDouble())),
              ),
              if (r.isDefault)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Đang dùng ngưỡng mặc định.', style: _muted),
                ),
            ])),
    );
  }

  static AdvisoryRule _copy(AdvisoryRule r, {bool? enabled, int? rain, int? horizon, double? wind}) => AdvisoryRule(
        enabled: enabled ?? r.enabled,
        rainProbPct: rain ?? r.rainProbPct,
        horizonHours: horizon ?? r.horizonHours,
        windKmh: wind ?? r.windKmh,
      );
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(label)),
          Text(display, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
      ]);
}
