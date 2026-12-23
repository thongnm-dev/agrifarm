import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/util/formatters.dart';
import '../../../core/widgets/record_sheet.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../shared_providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';

/// Mở một dòng chứng từ: phiếu bán sang màn chi tiết; thu hoạch và khoản thu/chi mở bảng
/// chi tiết có Xác nhận / Hủy.
void openLedgerRecord(BuildContext context, WidgetRef ref, db.LedgerRecord r) {
  if (r.kind == LedgerKind.sale) {
    context.push('/sales/${r.id}');
    return;
  }
  final farm = ref.read(currentFarmProvider);
  final repo = ref.read(financeRepositoryProvider);
  final data = _json(r.data);
  final lines = <(String, String)>[('Ngày', formatDate(r.occurredOn))];
  if (r.kind == LedgerKind.harvest) {
    if (r.subtitle.isNotEmpty) lines.add(('Vườn', r.subtitle));
    final items = (data['items'] as List? ?? const []).whereType<Map>().where((i) => money(i['weight_kg']) > 0);
    for (final i in items) {
      final grade = i['grade_name'] as String?;
      if (grade != null) lines.add((grade, '${formatQty(money(i['weight_kg']))} kg'));
    }
    if (r.quantity != null) lines.add(('Tổng', '${formatQty(money(r.quantity))} kg'));
  } else {
    lines.add((r.direction == 'IN' ? 'Thu từ' : 'Chi cho', r.subtitle));
    if (r.amount != null) lines.add(('Số tiền', formatVnd(money(r.amount))));
  }
  final notes = data['notes'];
  if (notes is String && notes.isNotEmpty) lines.add(('Ghi chú', notes));
  if (r.kind == LedgerKind.harvest && r.saleId != null) lines.add(('Phiếu bán', 'Đã gắn vào phiếu bán'));

  showRecordSheet(
    context,
    title: r.title,
    status: r.status,
    lines: lines,
    canManage: canConfirm(farm.role),
    draftNote: r.kind == LedgerKind.harvest
        ? 'Bản nháp chưa được tính vào sản lượng. Kiểm tra số kg rồi bấm Xác nhận.'
        : 'Bản nháp chưa được tính vào tổng thu chi. Kiểm tra số tiền rồi bấm Xác nhận.',
    onConfirm: () async {
      await ensureSeasonOpen(ref, [?r.orchardId], r.occurredOn);
      await repo.confirmRecord(farm.id, r.kind, r.id);
    },
    onCancel: (reason) async {
      if (r.status == 'CONFIRMED') await ensureSeasonOpen(ref, [?r.orchardId], r.occurredOn);
      await repo.cancelRecord(farm.id, r.kind, r.id, reason: reason);
    },
    onEdit: canWrite(farm.role)
        ? () => context.push(r.kind == LedgerKind.harvest ? '/harvests/${r.id}/edit' : '/finance/${r.id}/edit')
        : null,
  );
}

Map<String, dynamic> _json(String s) {
  try {
    final v = jsonDecode(s);
    return v is Map<String, dynamic> ? v : const {};
  } catch (_) {
    return const {};
  }
}
