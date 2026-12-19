import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show canConfirm;
import '../../iot/domain/iot.dart' show timeAgo;
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../data/weather_repository.dart';
import '../domain/weather.dart';
import 'weather_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';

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
        ApiException(code: 'WEATHER_UNAVAILABLE') => 'Chưa lấy được dự báo thời tiết, vui lòng thử lại sau.',
        ApiException(isNetwork: true) || null when !async.isLoading => 'Cần kết nối mạng để tải dự báo lần đầu.',
        _ => null,
      };
      return ListView(padding: const EdgeInsets.all(16), children: [
        header,
        const SizedBox(height: 24),
        if (async.isLoading) const Center(child: CircularProgressIndicator()) else Text(msg ?? 'Đã có lỗi xảy ra'),
      ]);
    }
    final w = data.value;
    final now = w.current;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      header,
      if (now != null) _NowCard(now: now, today: w.daily.firstOrNull, hours: w.hourly),
      for (final a in w.advisories) ...[const SizedBox(height: 8), AdvisoryBanner(advisory: a)],
      if (!w.rule.enabled)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Gợi ý dời lịch phun đang tắt.', style: _muted)),
      const SizedBox(height: 16),
      SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'today', label: OneLineLabel('Hôm nay')),
          ButtonSegment(value: 'week', label: OneLineLabel('7 ngày')),
          ButtonSegment(value: 'hourly', label: OneLineLabel('Theo giờ')),
        ],
        selected: {_tab},
        onSelectionChanged: (v) => setState(() => _tab = v.first),
      ),
      const SizedBox(height: 12),
      ...switch (_tab) {
        'week' => [for (final d in w.daily) _DayTile(day: d)],
        'hourly' => [for (final h in w.hourly) _HourTile(hour: h)],
        _ => [_TodayStrip(hours: w.hourly)],
      },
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

class _NowCard extends StatelessWidget {
  const _NowCard({required this.now, required this.today, required this.hours});
  final WeatherNow now;
  final WeatherDay? today;
  final List<WeatherHour> hours;

  @override
  Widget build(BuildContext context) {
    final info = weatherCodeInfo(now.code);
    final rain = hours.take(6).map((h) => h.precipProbPct ?? 0).fold<double>(0, (a, b) => a > b ? a : b);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(info.icon, color: Colors.white, size: 48),
            const SizedBox(width: 12),
            Text('${now.tempC.round()}°C', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(info.label, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                if (now.humidityPct != null) Text('Độ ẩm ${now.humidityPct!.round()}%'),
                Text('Khả năng mưa ${rain.round()}%'),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(
            [
              if (now.windKmh != null) 'Gió ${now.windKmh!.round()} km/h',
              if (now.uvIndex != null) 'UV ${now.uvIndex!.round()}',
              if (today?.precipMm != null) 'Mưa hôm nay ${today!.precipMm!.toStringAsFixed(1)} mm',
              if (today != null) 'Cao ${formatTemp(today!.maxC)} · Thấp ${formatTemp(today!.minC)}',
            ].join(' · '),
          ),
          const SizedBox(height: 4),
          Text(
            now.observed
                ? 'Quan trắc lúc ${DateFormat('HH:mm').format(now.time)}'
                : 'Ước tính lúc ${DateFormat('HH:mm').format(now.time)} cho đúng vị trí vườn (không phải trạm đo)',
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ]),
      ),
    );
  }
}

/// Dải 3 giờ một mốc trong 24 giờ tới.
class _TodayStrip extends StatelessWidget {
  const _TodayStrip({required this.hours});
  final List<WeatherHour> hours;

  @override
  Widget build(BuildContext context) {
    final picks = [for (var i = 0; i < hours.length && i < 24; i += 3) hours[i]];
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: picks.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final h = picks[i];
          return Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.outline),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Text('${h.time.hour}h', style: _muted),
              Icon(weatherCodeInfo(h.code).icon, color: AppColors.primary),
              Text(formatTemp(h.tempC), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${(h.precipProbPct ?? 0).round()}%', style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
            ]),
          );
        },
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.day});
  final WeatherDay day;

  @override
  Widget build(BuildContext context) {
    final info = weatherCodeInfo(day.code);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(
        width: 56,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(weekdayShort(day.date), style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(DateFormat('dd/MM').format(day.date), style: _muted),
        ]),
      ),
      title: Row(children: [
        Icon(info.icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(info.label)),
      ]),
      subtitle: Text([
        if (day.precipProbPct != null) 'Mưa ${day.precipProbPct!.round()}%',
        if (day.precipMm != null && day.precipMm! > 0) '${day.precipMm!.toStringAsFixed(1)} mm',
        if (day.windMaxKmh != null) 'Gió ${day.windMaxKmh!.round()} km/h',
      ].join(' · ')),
      trailing: Text('${formatTemp(day.maxC)} / ${formatTemp(day.minC)}', style: const TextStyle(fontWeight: FontWeight.w700)),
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
          Icon(weatherCodeInfo(hour.code).icon, color: AppColors.primary, size: 20),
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
                  ? const Text('Cần kết nối mạng để xem cài đặt')
                  : const CircularProgressIndicator(),
            )
          : ListView(padding: const EdgeInsets.all(16), children: [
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
              const SizedBox(height: 24),
              FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu')),
            ]),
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
