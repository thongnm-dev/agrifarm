import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../app/theme.dart';
import '../../../core/providers.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/quick_date_field.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_chip_picker.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../domain/finance.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/page_width.dart';

/// Đọc số tiền người dùng gõ ("1.200.000", "1200000") về số nguyên VND.
double? parseVndInput(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  final v = double.tryParse(digits);
  return v == null || v <= 0 ? null : v;
}

/// WF-19 Ghi khoản thu/chi. Không có hạng mục phân bón/thuốc: vật tư đi qua Nhập kho.
class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({super.key, this.orchardId, this.income = false, this.editId});
  final String? orchardId;
  final bool income;

  /// Sửa bản nháp thu/chi đã lưu.
  final String? editId;

  @override
  ConsumerState<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  late String _kind = widget.income ? 'REVENUE' : 'EXPENSE';
  String? _category;
  late String? _orchardId = widget.orchardId;
  DateTime _occurred = DateTime.now();
  DateTime? _paid;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _amountError;
  String? _categoryError;
  late bool _editLoading = widget.editId != null;
  String? _editSig;

  String _sig() => [_kind, _category, _orchardId, isoDate(_occurred), _paid, _amount.text, _note.text.trim()].join('|');

  @override
  void initState() {
    super.initState();
    if (widget.editId != null) _loadEdit(widget.editId!);
  }

  Future<void> _loadEdit(String id) async {
    final db = ref.read(databaseProvider);
    final row = await (db.select(db.ledgerRecords)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (!mounted) return;
    if (row == null) {
      context.pop();
      return;
    }
    final data = jsonDecode(row.data) as Map<String, dynamic>;
    setState(() {
      _kind = data['kind'] as String? ?? (row.direction == 'IN' ? 'REVENUE' : 'EXPENSE');
      _category = data['category'] as String?;
      _orchardId = data['orchard_id'] as String? ?? row.orchardId;
      _occurred = DateTime.tryParse(row.occurredOn) ?? _occurred;
      final paid = data['paid_on'] as String?;
      _paid = paid == null ? null : DateTime.tryParse(paid);
      _amount.text = formatVndInput(num.tryParse('${data['amount_vnd'] ?? row.amount}') ?? 0);
      _note.text = data['description'] as String? ?? '';
      _editLoading = false;
      _editSig = _sig();
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2015),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );

  Future<void> _save({required bool confirm}) async {
    final amount = parseVndInput(_amount.text);
    // Báo lỗi ngay dưới ô cần sửa, không dùng thông báo ở đáy màn hình.
    setState(() {
      _amountError = amount == null ? 'Nhập số tiền' : null;
      _categoryError = _category == null ? (_kind == 'EXPENSE' ? 'Chọn chi tiền gì' : 'Chọn thu tiền gì') : null;
    });
    if (amount == null || _category == null) return;
    try {
      await ensureSeasonOpen(ref, [?_orchardId], isoDate(_occurred));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return;
    }
    final farm = ref.read(currentFarmProvider);
    final orchards = ref.read(orchardsProvider).value ?? const <Orchard>[];
    setState(() => _saving = true);
    await ref
        .read(financeRepositoryProvider)
        .saveTransaction(
          farm.id,
          kind: _kind,
          category: _category!,
          amount: amount,
          occurredOn: isoDate(_occurred),
          paidOn: _paid == null ? null : isoDate(_paid!),
          orchardId: _orchardId,
          orchardName: orchards.where((o) => o.id == _orchardId).firstOrNull?.name,
          description: _note.text.trim().isEmpty ? null : _note.text.trim(),
          confirm: confirm,
          editId: widget.editId,
        );
    if (!mounted) return;
    if (widget.editId != null) {
      showSnack(context, confirm ? 'Đã lưu và xác nhận' : 'Đã lưu thay đổi', success: true);
      context.pop();
      return;
    }
    showSnack(context, confirm ? 'Đã lưu khoản ${_kind == 'EXPENSE' ? 'chi' : 'thu'}' : 'Đã lưu nháp', success: true);
    context.pop();
  }


  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(currentFarmProvider);
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final cats = financeCategories.where((c) => c.kind == _kind).toList();
    final confirmAllowed = canConfirm(farm.role);
    final dirty = widget.editId != null
        ? !_editLoading && _sig() != _editSig
        : _amount.text.trim().isNotEmpty || _note.text.trim().isNotEmpty;
    return DiscardGuard(
      dirty: dirty && !_saving,
      child: Scaffold(
      appBar: AppBar(title: Text(widget.editId == null ? 'Ghi khoản thu/chi' : 'Sửa bản nháp thu/chi')),
      body: _editLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: pagePadding(context, top: 8, bottom: 24),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'EXPENSE', label: OneLineLabel('Chi'), icon: Icon(Icons.north_east)),
              ButtonSegment(value: 'REVENUE', label: OneLineLabel('Thu'), icon: Icon(Icons.south_west)),
            ],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() {
              _kind = v.first;
              _category = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            onChanged: (_) => setState(() => _amountError = null),
            keyboardType: TextInputType.number,
            inputFormatters: const [VndInputFormatter()],
            style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w800),
            decoration: InputDecoration(labelText: 'Số tiền', suffixText: 'đ', errorText: _amountError),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
                  isExpanded: true,
            key: ValueKey(_kind),
            initialValue: _category,
            decoration: InputDecoration(labelText: _kind == 'EXPENSE' ? 'Chi tiền gì' : 'Thu tiền gì', errorText: _categoryError),
            items: [for (final c in cats) DropdownMenuItem(value: c.code, child: Text(c.name))],
            onChanged: (v) => setState(() {
              _category = v;
              _categoryError = null;
            }),
          ),
          if (_category == 'DURIAN_SALE')
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Nếu đã có phiếu bán cho lần bán này, đừng ghi thêm ở đây để tránh tính doanh thu hai lần.',
                style: TextStyle(color: AppColors.warningText, fontSize: AppText.caption),
              ),
            ),
          const SizedBox(height: 12),
          QuickDateField(
            label: _kind == 'EXPENSE' ? 'Ngày chi' : 'Ngày thu',
            value: _occurred,
            onChanged: (d) => setState(() => _occurred = d),
            lastDate: DateTime.now().add(const Duration(days: 365)),
          ),
          // Phần lớn khoản thu chi trả tiền ngay trong ngày: ẩn ngày trả tiền, chỉ mở khi người dùng cần.
          if (_paid == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () async {
                  final d = await _pick(_occurred);
                  if (d != null) setState(() => _paid = d);
                },
                icon: const Icon(Icons.event_available),
                label: Text(_kind == 'EXPENSE' ? 'Trả tiền vào ngày khác?' : 'Nhận tiền vào ngày khác?'),
              ),
            )
          else ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final d = await _pick(_paid!);
                if (d != null) setState(() => _paid = d);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _kind == 'EXPENSE' ? 'Ngày trả tiền' : 'Ngày nhận tiền',
                  suffixIcon: IconButton(
                    tooltip: _kind == 'EXPENSE' ? 'Trả cùng ngày' : 'Nhận cùng ngày',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _paid = null),
                  ),
                ),
                child: Text(formatDate(isoDate(_paid!))),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OrchardChipPicker(
            label: _kind == 'EXPENSE' ? 'Chi cho vườn nào' : 'Thu từ vườn nào',
            orchards: orchards,
            selectedId: _orchardId,
            noneLabel: 'Chung cả trang trại',
            onChanged: (v) => setState(() => _orchardId = v),
          ),
          if (_orchardId == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              // Gợi ý theo loại: ví dụ tiền điện, xăng xe chỉ đúng với khoản chi.
              child: Text(
                _kind == 'EXPENSE'
                    ? 'Ví dụ: tiền điện, xăng xe. App tự chia cho các vườn.'
                    : 'Khoản thu không riêng vườn nào, ví dụ tiền hỗ trợ, cho thuê máy.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          const SizedBox(height: 12),
          if (_kind == 'EXPENSE')
            AppTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Mua phân, thuốc?'),
              subtitle: const Text('Ghi qua Nhập kho để chi phí tính đúng theo lần sử dụng'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.pushReplacement('/purchases/new'),
            ),
          TextField(
            controller: _note,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
        ],
      ),
      bottomNavigationBar: FormActionBar(
        children: [
          if (confirmAllowed) ...[
            OutlinedButton(onPressed: _saving ? null : () => _save(confirm: false), child: const Text('Lưu nháp')),
            FilledButton(onPressed: _saving ? null : () => _save(confirm: true), child: const Text('Lưu')),
          ] else
            FilledButton(onPressed: _saving ? null : () => _save(confirm: false), child: const Text('Lưu')),
        ],
      ),
      ),
    );
  }
}
