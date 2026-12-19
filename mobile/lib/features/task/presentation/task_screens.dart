import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart' show canConfirm;
import '../../members/domain/member.dart';
import '../../members/presentation/members_screen.dart' show membersProvider;
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../shared_providers.dart';
import '../domain/task.dart';
import 'task_providers.dart';
import 'task_widgets.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/chip_scroll_row.dart';

/// Danh sách việc: "Cần làm" nhóm theo hạn, "Đã xong" gồm việc xong và việc đã hủy.
class TaskListScreen extends ConsumerStatefulWidget {
  const TaskListScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends ConsumerState<TaskListScreen> {
  bool _closed = false;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentFarmProvider).role;
    final open = ref.watch(openTasksProvider(widget.orchardId)).value ?? const <FarmTask>[];
    final closed = (ref.watch(closedTasksProvider).value ?? const <FarmTask>[])
        .where((t) => widget.orchardId == null || t.orchardId == widget.orchardId || t.orchardId == null)
        .toList();
    final orchard = widget.orchardId == null ? null : ref.watch(orchardProvider(widget.orchardId!)).value;
    final groups = <String, List<FarmTask>>{};
    for (final t in open) {
      final d = t.daysUntil();
      final key = d < 0 ? 'Quá hạn' : d == 0 ? 'Hôm nay' : d == 1 ? 'Ngày mai' : d <= 7 ? 'Trong 7 ngày' : 'Sau đó';
      groups.putIfAbsent(key, () => []).add(t);
    }
    final header = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: Text(orchard == null ? 'Công việc' : 'Công việc · ${orchard.name}')),
      floatingActionButton: canConfirm(role)
          ? FloatingActionButton.extended(
              onPressed: () =>
                  context.push(widget.orchardId == null ? '/tasks/new' : '/tasks/new?orchard=${widget.orchardId}'),
              icon: const Icon(Icons.add),
              label: const Text('Thêm việc'),
            )
          : null,
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: OneLineLabel('Cần làm (${open.length})')),
            const ButtonSegment(value: true, label: OneLineLabel('Đã xong')),
          ],
          selected: {_closed},
          onSelectionChanged: (v) => setState(() => _closed = v.first),
        ),
        const SizedBox(height: 8),
        if (!_closed) ...[
          if (open.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Không có việc nào cần làm.', textAlign: TextAlign.center),
            ),
          for (final e in groups.entries) ...[
            Padding(padding: const EdgeInsets.only(top: 12, bottom: 4), child: Text(e.key, style: header)),
            for (final t in e.value) TaskTile(task: t, dense: true),
          ],
        ] else ...[
          if (closed.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Text('Chưa có việc đã xong.', textAlign: TextAlign.center)),
          for (final t in closed) TaskTile(task: t, dense: true),
        ],
      ]),
    );
  }
}

const _repeatOptions = <int?>[null, 7, 10, 14, 21, 30];

/// Thêm/Sửa việc (quản lý trở lên). Lưu trên máy, đồng bộ sau.
class TaskFormScreen extends ConsumerStatefulWidget {
  const TaskFormScreen({super.key, this.taskId, this.orchardId});
  final String? taskId;
  final String? orchardId;

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  late String? _orchardId = widget.orchardId;
  String? _typeCode;
  DateTime _due = DateTime.now();
  TimeOfDay? _time;
  int? _repeat;
  String? _assigneeId;
  FarmTask? _editing;
  bool _filled = false;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _fill(FarmTask t) {
    _filled = true;
    _editing = t;
    _title.text = t.title;
    _notes.text = t.notes ?? '';
    _orchardId = t.orchardId;
    _typeCode = t.activityTypeCode;
    _due = t.dueDate;
    if (t.dueTime != null) {
      final p = t.dueTime!.split(':');
      _time = TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
    }
    _repeat = t.repeatDays;
    _assigneeId = t.assigneeId;
  }

  Future<void> _save(List<Orchard> orchards, List<CatalogEntry> types, List<Member> members) async {
    if (!_form.currentState!.validate()) return;
    final type = types.where((t) => t.code == _typeCode).firstOrNull;
    final draft = TaskDraft(
      title: _title.text.trim(),
      dueOn: isoDate(_due),
      dueTime: _time == null
          ? null
          : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
      orchardId: _orchardId,
      orchardName: orchards.where((o) => o.id == _orchardId).firstOrNull?.name,
      activityTypeCode: type?.code,
      activityTypeName: type?.name,
      repeatDays: _repeat,
      assigneeId: _assigneeId,
      assigneeName: members.where((m) => m.userId == _assigneeId).firstOrNull?.fullName ?? _editing?.assigneeName,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    final repo = ref.read(taskRepositoryProvider);
    if (_editing != null) {
      await repo.update(_editing!, draft);
    } else {
      final farm = ref.read(currentFarmProvider);
      await repo.create(farm.id, draft);
    }
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.taskId != null && !_filled) {
      final t = ref.watch(taskProvider(widget.taskId!)).value;
      if (t == null) {
        return Scaffold(appBar: AppBar(title: const Text('Sửa việc')), body: const Center(child: CircularProgressIndicator()));
      }
      _fill(t);
    }
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final types = ref.watch(catalogKindProvider('activity_type')).value ?? const <CatalogEntry>[];
    final membersAsync = ref.watch(membersProvider);
    final members = (membersAsync.value?.members ?? const <Member>[]).where((m) => m.role != 'VIEWER').toList();
    // Người đang được giao nhưng chưa tải được danh sách (mất mạng): vẫn giữ lựa chọn.
    final assigneeMissing = _assigneeId != null && members.every((m) => m.userId != _assigneeId);
    return Scaffold(
      appBar: AppBar(title: Text(widget.taskId == null ? 'Thêm việc' : 'Sửa việc')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Loại việc', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ChipScrollRow(children: [
            for (final t in types)
              ChoiceChip(
                label: Text(t.name),
                selected: _typeCode == t.code,
                onSelected: (v) => setState(() {
                  _typeCode = v ? t.code : null;
                  if (v && _title.text.trim().isEmpty) _title.text = t.name;
                }),
              ),
          ]),
          const Text('Chọn loại để bấm "Ghi nhận" mở đúng form nhật ký. Bỏ chọn nếu là việc khác.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Việc cần làm *', hintText: 'Ví dụ: Phun thuốc phòng bệnh'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập việc cần làm' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
                  isExpanded: true,
            initialValue: _orchardId,
            decoration: const InputDecoration(labelText: 'Vườn'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Cả trang trại')),
              for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
            ],
            onChanged: (v) => setState(() => _orchardId = v),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _due,
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 2),
                    locale: const Locale('vi'),
                  );
                  if (d != null) setState(() => _due = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Ngày'),
                  child: Text(DateFormat('dd/MM/yyyy').format(_due)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 7, minute: 0));
                  if (t != null) setState(() => _time = t);
                },
                onLongPress: () => setState(() => _time = null),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Giờ',
                    suffixIcon: _time == null
                        ? null
                        : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _time = null)),
                  ),
                  child: Text(_time == null
                      ? 'Cả ngày'
                      : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}'),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
                  isExpanded: true,
            initialValue: _repeatOptions.contains(_repeat) ? _repeat : null,
            decoration: const InputDecoration(
              labelText: 'Lặp lại',
              helperText: 'Làm xong sẽ tự tạo việc mới sau số ngày này',
            ),
            items: [
              for (final r in _repeatOptions)
                DropdownMenuItem(value: r, child: Text(r == null ? 'Không lặp' : 'Sau $r ngày')),
              if (!_repeatOptions.contains(_repeat))
                DropdownMenuItem(value: _repeat, child: Text('Sau $_repeat ngày')),
            ],
            onChanged: (v) => setState(() => _repeat = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
                  isExpanded: true,
            initialValue: _assigneeId,
            decoration: InputDecoration(
              labelText: 'Giao cho',
              helperText: membersAsync.hasError ? 'Cần mạng để tải danh sách thành viên' : null,
            ),
            items: [
              const DropdownMenuItem(value: null, child: Text('Chưa giao (ai cũng làm được)')),
              for (final m in members) DropdownMenuItem(value: m.userId, child: Text(m.isMe ? '${m.fullName} (tôi)' : m.fullName)),
              if (assigneeMissing)
                DropdownMenuItem(value: _assigneeId, child: Text(_editing?.assigneeName ?? 'Người đã giao')),
            ],
            onChanged: (v) => setState(() => _assigneeId = v),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Ghi chú')),
        ]),
      ),
      bottomNavigationBar: FormActionBar(
        children: [FilledButton(onPressed: () => _save(orchards, types, members), child: const Text('Lưu'))],
      ),
    );
  }
}
