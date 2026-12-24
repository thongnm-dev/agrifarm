import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/finance.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/form_widgets.dart';

final allocationProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(apiClientProvider).get('/farms/${farm.id}/finance/allocation');
});

const allocationMethods = {
  'AREA': ('Theo diện tích', 'Vườn rộng hơn chịu phần lớn hơn. Mặc định.'),
  'TREES': ('Theo số cây', 'Theo tổng số cây hiện tại của từng vườn.'),
  'MANUAL': ('Tỷ lệ nhập tay', 'Tự nhập % cho từng vườn, tổng bằng 100%.'),
};

/// Server lưu tỷ lệ tới 4 số lẻ; [formatNumber] chỉ hiện 3 nên mở ra lưu lại sẽ lệch.
final _percent = NumberFormat('#,##0.####', 'vi');

/// Làm tròn các tỷ lệ còn 1 số lẻ mà tổng vẫn đúng 100: phần lệch dồn vào vườn có tỷ lệ lớn nhất.
List<double> roundShares(List<double> shares) {
  if (shares.isEmpty) return const [];
  final tenths = [for (final s in shares) (s * 10).round()];
  final sum = tenths.fold(0, (a, b) => a + b);
  if (sum == 0) return List.filled(shares.length, 0);
  var largest = 0;
  for (var i = 1; i < tenths.length; i++) {
    if (tenths[i] > tenths[largest]) largest = i;
  }
  tenths[largest] += 1000 - sum;
  return [for (final t in tenths) t / 10];
}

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
    final orchards = (st['orchards'] as List).cast<Map<String, dynamic>>();
    final manual = st['method'] == 'MANUAL';
    final shares = [for (final o in orchards) money(manual ? o['manual_percent'] : o['percent'])];
    // Tỷ lệ gợi ý theo diện tích hay số cây có nhiều số lẻ (33,333…), cộng lại thành 100,001% và
    // nút Lưu bị khóa. Tỷ lệ người dùng đã tự nhập thì giữ nguyên.
    final shown = manual ? shares : roundShares(shares);
    for (final (i, o) in orchards.indexed) {
      _percents[o['orchard_id'] as String] = TextEditingController(text: _percent.format(shown[i]));
    }
  }

  /// Làm tròn 4 số lẻ (đúng độ chính xác server lưu) để bỏ sai số cộng số thực.
  double get _manualTotal {
    final sum = _percents.values.fold<double>(0, (s, c) => s + (double.tryParse(parseDecimalInput(c.text) ?? '') ?? 0));
    return (sum * 10000).round() / 10000;
  }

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
        showSnack(context, 'Đã lưu cách phân bổ', success: true);
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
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
        error: (e, _) => LoadError(what: 'cách phân bổ', error: e, onRetry: () => ref.refresh(allocationProvider.future)),
        data: (st) {
          _init(st);
          final orchards = (st['orchards'] as List).cast<Map<String, dynamic>>();
          final manualOk = _manualTotal == 100;
          return ScrollWithActionBar(
            action: editable
                ? FilledButton(
                    onPressed: _saving || (_method == 'MANUAL' && !manualOk) ? null : _save,
                    child: const Text('Lưu'),
                  )
                : null,
            child: ListView(
            padding: pagePadding(context, top: 8, bottom: 32),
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
                          width: 120,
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
                  [
                    'Tổng: ${_percent.format(_manualTotal)}%',
                    if (!manualOk)
                      _manualTotal < 100
                          ? 'còn thiếu ${_percent.format(100 - _manualTotal)}%'
                          : 'thừa ${_percent.format(_manualTotal - 100)}%',
                  ].join(' · '),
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
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Chỉ chủ trang trại đổi được cách phân bổ.'),
                ),
            ],
          ));
        },
      ),
    );
  }
}
