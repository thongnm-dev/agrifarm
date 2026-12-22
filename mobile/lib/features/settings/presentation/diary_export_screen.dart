import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/export/file_export.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../crop_cycle/domain/crop_cycle.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/page_width.dart';

/// Xuất nhật ký canh tác (Phase 1b) phục vụ truy xuất nguồn gốc, mã số vùng trồng.
class DiaryExportScreen extends ConsumerStatefulWidget {
  const DiaryExportScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<DiaryExportScreen> createState() => _DiaryExportScreenState();
}

class _DiaryExportScreenState extends ConsumerState<DiaryExportScreen> {
  late String? _orchardId = widget.orchardId;
  String? _cycleId; // null = theo khoảng ngày
  bool _byCycle = true;
  DateTimeRange _range = DateTimeRange(start: DateTime(DateTime.now().year), end: DateTime.now());

  String _d(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<void> _export(ExportFormat f) async {
    final farm = ref.read(currentFarmProvider);
    await downloadAndShare(
      context,
      ref,
      path: '/farms/${farm.id}/exports/diary',
      query: {
        'orchard_id': _orchardId,
        if (_byCycle) 'crop_cycle_id': _cycleId else ...{'from': _d(_range.start), 'to': _d(_range.end)},
      },
      format: f,
      fallbackName: 'nhat-ky-canh-tac',
    );
  }

  @override
  Widget build(BuildContext context) {
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    _orchardId ??= orchards.firstOrNull?.id;
    final cycles = _orchardId == null
        ? const <CropCycleInfo>[]
        : (ref.watch(cropCyclesProvider(_orchardId!)).value ?? const <CropCycleInfo>[]);
    if (_byCycle && (_cycleId == null || cycles.every((c) => c.id != _cycleId))) {
      _cycleId = cycles.firstOrNull?.id;
    }
    final ready = _orchardId != null && (!_byCycle || _cycleId != null);
    return Scaffold(
      appBar: AppBar(title: const Text('Xuất nhật ký canh tác')),
      body: ListView(
        padding: pagePadding(context),
        children: [
          const Text(
            'Nhật ký gồm ngày, khu vực, công việc, sản phẩm, hoạt chất, liều lượng, số lượng, thời gian cách ly, '
            'người thực hiện và các lần thu hoạch. Chỉ gồm bản ghi đã xác nhận và đã đồng bộ.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
                  isExpanded: true,
            initialValue: _orchardId,
            decoration: const InputDecoration(labelText: 'Vườn'),
            items: [for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name))],
            onChanged: (v) => setState(() {
              _orchardId = v;
              _cycleId = null;
            }),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: OneLineLabel('Theo mùa vụ')),
              ButtonSegment(value: false, label: OneLineLabel('Theo khoảng ngày')),
            ],
            selected: {_byCycle},
            onSelectionChanged: (v) => setState(() => _byCycle = v.first),
          ),
          const SizedBox(height: 12),
          if (_byCycle)
            cycles.isEmpty
                ? const Text('Vườn này chưa có mùa vụ. Chọn "Theo khoảng ngày".')
                : DropdownButtonFormField<String>(
                  isExpanded: true,
                    initialValue: _cycleId,
                    decoration: const InputDecoration(labelText: 'Mùa vụ'),
                    items: [
                      for (final c in cycles)
                        DropdownMenuItem(value: c.id, child: Text('${c.name} (từ ${formatDate(c.startDate)})')),
                    ],
                    onChanged: (v) => setState(() => _cycleId = v),
                  )
          else
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text('${formatDate(_d(_range.start))} – ${formatDate(_d(_range.end))}'),
              onPressed: () async {
                final r = await showDateRangePicker(
                  context: context,
                  initialDateRange: _range,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (r != null) setState(() => _range = r);
              },
            ),
          const SizedBox(height: 24),
          Row(
            children: [
              for (final f in ExportFormat.values) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: ready ? () => _export(f) : null,
                    icon: Icon(f.icon),
                    label: Text('Xuất ${f.label}'),
                  ),
                ),
                if (f != ExportFormat.values.last) const SizedBox(width: 12),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
