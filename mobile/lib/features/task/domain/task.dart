import 'package:intl/intl.dart';

import '../../../core/sync/sync_state.dart';

/// Việc cần làm / nhắc việc (Phase 2).
class FarmTask {
  const FarmTask({
    required this.id,
    required this.farmId,
    required this.title,
    required this.dueOn,
    required this.status,
    required this.syncState,
    this.orchardId,
    this.orchardName,
    this.activityTypeCode,
    this.activityTypeName,
    this.dueTime,
    this.repeatDays,
    this.assigneeId,
    this.assigneeName,
    this.notes,
    this.doneAt,
    this.doneByName,
    this.activityId,
    this.serverVersion,
  });

  final String id;
  final String farmId;
  final String title;

  /// yyyy-MM-dd
  final String dueOn;

  /// HH:mm, null = cả ngày
  final String? dueTime;
  final String status;
  final SyncState syncState;
  final String? orchardId;
  final String? orchardName;
  final String? activityTypeCode;
  final String? activityTypeName;
  final int? repeatDays;
  final String? assigneeId;
  final String? assigneeName;
  final String? notes;
  final DateTime? doneAt;
  final String? doneByName;
  final String? activityId;
  final int? serverVersion;

  bool get isOpen => status == 'OPEN';
  DateTime get dueDate => DateTime.parse(dueOn);

  /// Số ngày từ hôm nay tới hạn (âm = quá hạn).
  int daysUntil([DateTime? now]) {
    final n = now ?? DateTime.now();
    return dueDate.difference(DateTime(n.year, n.month, n.day)).inDays;
  }

  bool isOverdue([DateTime? now]) => isOpen && daysUntil(now) < 0;

  /// Việc tới hạn hôm nay hoặc đã quá hạn: hiện nút "Ghi nhận".
  bool isDue([DateTime? now]) => isOpen && daysUntil(now) <= 0;
}

/// Dữ liệu form tạo/sửa việc.
class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.dueOn,
    this.orchardId,
    this.orchardName,
    this.activityTypeCode,
    this.activityTypeName,
    this.dueTime,
    this.repeatDays,
    this.assigneeId,
    this.assigneeName,
    this.notes,
  });

  final String title;
  final String dueOn;
  final String? orchardId;
  final String? orchardName;
  final String? activityTypeCode;
  final String? activityTypeName;
  final String? dueTime;
  final int? repeatDays;
  final String? assigneeId;
  final String? assigneeName;
  final String? notes;

  Map<String, dynamic> toJson() => {
        'title': title,
        'due_on': dueOn,
        'orchard_id': orchardId,
        'activity_type_code': activityTypeCode,
        'due_time': dueTime,
        'repeat_days': repeatDays,
        'assignee_id': assigneeId,
        'notes': notes,
      };
}

/// "Hôm nay", "Ngày mai", "Hôm qua", "Quá hạn 3 ngày", "Th 5, 18/12".
String dueLabel(FarmTask t, [DateTime? now]) {
  final d = t.daysUntil(now);
  return switch (d) {
    0 => 'Hôm nay',
    1 => 'Ngày mai',
    -1 when t.isOpen => 'Quá hạn 1 ngày',
    < -1 when t.isOpen => 'Quá hạn ${-d} ngày',
    _ => DateFormat('dd/MM').format(t.dueDate),
  };
}

/// Dòng phụ: "Vườn A · 16:00 · Anh Ba · lặp 14 ngày".
String taskSubtitle(FarmTask t) => [
      t.orchardName ?? 'Cả trang trại',
      ?t.dueTime,
      ?t.assigneeName,
      if (t.repeatDays != null) 'lặp ${t.repeatDays} ngày',
    ].join(' · ');
