import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/finance.dart';

final allocationProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(apiClientProvider).get('/farms/${farm.id}/finance/allocation');
});

const allocationMethods = {
  'AREA': ('Theo diện tích', 'Vườn rộng hơn chịu phần lớn hơn. Mặc định.'),
  'TREES': ('Theo số cây', 'Theo tổng số cây hiện tại của các khu vực.'),
  'MANUAL': ('Tỷ lệ nhập tay', 'Tự nhập % cho từng vườn, tổng bằng 100%.'),
};

/// Cài đặt "Cách phân bổ chi phí chung" (Phase 1b, ADR-017 quy tắc 4). Cần mạng.
class AllocationScreen extends ConsumerStatefulWidget {
  const AllocationScreen({super.key});

  @override
  ConsumerState<AllocationScreen> createState() => _AllocationScreenState();
}

class _AllocationScreenState extends ConsumerState<AllocationScreen> {
  String? _method;
  final _percents = <String, TextEditingController>{};
  bool _reapply = false;
  DateTime _applyFrom = DateTime(DateTime.now().year);
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _percents.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(Map<String, dynamic> st) {
    if (_method != null) return;
    _method = st['method'] as String;
    for (final o in (st['orchards'] as List).cast<Map<String, dynamic>>()) {
      _percents[o['orchard_id'] as String] = TextEditingController(
        text: formatNumber(money(st['method'] == 'MANUAL' ? o['manual_percent'] : o['percent'])),
      );
    }
  }

  double get _manualTotal =>
      _percents.values.fold(0, (s, c) => s + (double.tryParse(parseDecimalInput(c.text) ?? '') ?? 0));

  Future<void> _save() async {
    final farm = ref.read(currentFarmProvider);
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).put(
        '/farms/${farm.id}/finance/allocation',
        body: {
          'method': _method,
          if (_method == 'MANUAL')
            'shares': [
              for (final e in _percents.entries) {'orchard_id': e.key, 'percent': parseDecimalInput(e.value.text) ?? '0'},
            ],
          if (_reapply) 'apply_from': DateFormat('yyyy-MM-dd').format(_applyFrom),
        },
      );
      ref.invalidate(allocationProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu cách phân bổ')));
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    final editable = canManageFarm(farm.role);
    final data = ref.watch(allocationProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Phân bổ chi phí chung')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e is ApiException ? e.message : '$e')),
        data: (st) {
          _init(st);
          final orchards = (st['orchards'] as List).cast<Map<String, dynamic>>();
          final manualOk = (_manualTotal - 100).abs() < 0.0001;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              const Text(
                'Khoản chi không gắn vườn (điện, lương tháng, sửa máy...) được chia cho các vườn khi xem báo cáo từng vườn. '
                'Khoản đã chia giữ nguyên khi thêm vườn mới.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Text('Đang dùng: ${st['basis_label']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: _method,
                onChanged: (v) {
                  if (editable && v != null) setState(() => _method = v);
                },
                child: Column(
                  children: [
                    for (final e in allocationMethods.entries)
                      RadioListTile<String>(
                        value: e.key,
                        enabled: editable,
                        title: Text(e.value.$1),
                        subtitle: Text(e.value.$2),
                      ),
                  ],
                ),
              ),
              const Divider(),
              for (final o in orchards)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(o['name'] as String),
                  subtitle: Text(
                    '${formatNumber(money(o['area_ha']))} ha · ${o['tree_count']} cây',
                  ),
                  trailing: _method == 'MANUAL'
                      ? SizedBox(
                          width: 96,
                          child: TextField(
                            controller: _percents[o['orchard_id']],
                            enabled: editable,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            textAlign: TextAlign.end,
                            decoration: const InputDecoration(suffixText: '%', isDense: true),
                            onChanged: (_) => setState(() {}),
                          ),
                        )
                      : Text(
                          _method == st['method'] ? '${formatNumber((money(o['percent']) * 10).round() / 10)}%' : '–',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              if (_method == 'MANUAL')
                Text(
                  'Tổng: ${formatNumber(_manualTotal)}%',
                  textAlign: TextAlign.end,
                  style: TextStyle(color: manualOk ? AppColors.primary : AppColors.error, fontWeight: FontWeight.w700),
                ),
              if (orchards.isEmpty) const Text('Chưa có vườn nào: chi phí chung để nguyên, chưa phân bổ.'),
              if ((st['unallocated_count'] as num? ?? 0) > 0)
                Text('${st['unallocated_count']} khoản chưa phân bổ vì chưa có vườn.'),
              if (editable) ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _reapply,
                  onChanged: (v) => setState(() => _reapply = v),
                  title: const Text('Chia lại các khoản đã phân bổ'),
                  subtitle: Text(
                    _reapply
                        ? 'Các khoản từ ${formatDate(DateFormat('yyyy-MM-dd').format(_applyFrom))} sẽ được chia lại theo cách mới.'
                        : 'Tắt: chỉ áp dụng cho khoản chi mới, số của các kỳ trước giữ nguyên.',
                  ),
                ),
                if (_reapply)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.event),
                      label: Text('Từ ngày ${formatDate(DateFormat('yyyy-MM-dd').format(_applyFrom))}'),
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _applyFrom,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (d != null) setState(() => _applyFrom = d);
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving || (_method == 'MANUAL' && !manualOk) ? null : _save,
                  child: const Text('Lưu'),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Chỉ chủ trang trại đổi được cách phân bổ.'),
                ),
            ],
          );
        },
      ),
    );
  }
}
