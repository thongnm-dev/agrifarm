import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../domain/conflict_compare.dart';
import 'outbox_describe.dart';

/// Dữ liệu của màn so sánh; null khi xung đột đã được xử lý.
class ConflictView {
  const ConflictView({required this.op, required this.server, required this.errorCode, required this.title, required this.fields});
  final SyncOutboxData op;
  final Map<String, dynamic> server;
  final String? errorCode;
  final String title;
  final List<ConflictField> fields;
}

final conflictProvider = FutureProvider.autoDispose.family<ConflictView?, int>((ref, seq) async {
  final db = ref.watch(databaseProvider);
  final role = ref.watch(currentFarmProvider).role;
  await ref.watch(syncServiceProvider).refreshConflict(seq);
  final op = await (db.select(db.syncOutbox)..where((t) => t.seq.equals(seq))).getSingleOrNull();
  if (op == null || op.state != SyncState.conflict.code) return null;
  final p = jsonDecode(op.payload) as Map<String, dynamic>;
  final server = p['server_row'];
  if (server is! Map<String, dynamic>) return null;
  final mine = (p['body'] as Map).cast<String, dynamic>();
  final orchards = {for (final o in await db.select(db.orchards).get()) o.id: o.name};
  final names = {
    ...orchards,
    for (final b in await db.select(db.orchardBlocks).get()) b.id: b.name,
    for (final x in await db.select(db.products).get()) x.id: x.name,
    for (final u in await db.select(db.units).get()) u.id: unitLabel(u.code),
    for (final t in await db.select(db.tasks).get()) ...{
      if (t.assigneeId != null && t.assigneeName != null) t.assigneeId!: t.assigneeName!,
    },
    for (final c in await db.select(db.catalogItems).get()) ...{c.id: c.name, if (c.kind == 'activity_type' && c.code != null) c.code!: c.name},
    ...await _buyerNames(db, op.farmId),
  };
  return ConflictView(
    op: op,
    server: server,
    errorCode: p['error_code'] as String?,
    title: describeOutboxOp(
      entityType: op.entityType,
      operation: op.operation,
      path: '${p['path'] ?? ''}',
      body: mine,
      orchardNames: orchards,
    ).title,
    fields: compareVersions(
      entityType: op.entityType,
      mine: mine,
      server: server,
      names: names,
      showMoney: canSeeMoney(role),
    ),
  );
});

Future<Map<String, String>> _buyerNames(AppDatabase db, String farmId) async {
  final cached = await (db.select(db.cachedResponses)..where((t) => t.key.equals('buyers:$farmId'))).getSingleOrNull();
  final created = await (db.select(db.syncOutbox)..where((t) => t.entityType.equals('buyer'))).get();
  return {
    for (final o in created) o.entityId: '${((jsonDecode(o.payload) as Map)['body'] as Map)['name']}',
    if (cached != null)
      for (final b in ((jsonDecode(cached.body) as Map)['items'] as List? ?? const []).cast<Map>()) '${b['id']}': '${b['name']}',
  };
}

/// WF-18, luồng D: hai máy cùng sửa một bản ghi. Hiện chỗ khác nhau rồi để người dùng chọn giữ bản nào.
class ConflictScreen extends ConsumerStatefulWidget {
  const ConflictScreen({super.key, required this.seq});
  final int seq;

  @override
  ConsumerState<ConflictScreen> createState() => _ConflictScreenState();
}

class _ConflictScreenState extends ConsumerState<ConflictScreen> {
  bool _busy = false;

  Future<void> _resolve({required bool mine}) async {
    setState(() => _busy = true);
    final sync = ref.read(syncServiceProvider);
    if (mine) {
      await sync.keepMine(widget.seq);
    } else {
      await sync.discard(widget.seq);
    }
    if (!mounted) return;
    if (mine) await syncNow(ref, context);
    // Giá trị cũ trên các số liệu do máy chủ tính phải tải lại dù lượt đồng bộ không có gì mới.
    ref.read(syncGenerationProvider.notifier).bump();
    final db = ref.read(databaseProvider);
    final op = await (db.select(db.syncOutbox)..where((t) => t.seq.equals(widget.seq))).getSingleOrNull();
    if (!mounted) return;
    if (mine && op != null && op.state != 'DONE' && op.state != SyncState.pending.code) {
      // Vẫn chưa lưu được: máy khác vừa sửa tiếp, hoặc máy chủ từ chối.
      setState(() => _busy = false);
      if (op.state == SyncState.conflict.code) {
        ref.invalidate(conflictProvider(widget.seq));
        showSnack(context, 'Chưa lưu được: ${op.lastError ?? 'bản ghi vừa đổi tiếp'}', error: true);
        return;
      }
      showSnack(context, 'Chưa lưu được: ${op.lastError ?? 'máy chủ từ chối'}', error: true);
      context.pop();
      return;
    }
    showSnack(
      context,
      !mine
          ? 'Đã lấy bản trên máy chủ'
          : op?.state == SyncState.pending.code
          ? 'Đã giữ bản của bạn, sẽ gửi khi có mạng'
          : 'Đã lưu bản của bạn lên máy chủ',
      success: true,
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(conflictProvider(widget.seq));
    final v = view.value;
    final locked = v != null && serverCopyLocked(v.op.entityType, v.server);
    final sameVersion = v?.errorCode != null && v!.errorCode != 'VERSION_CONFLICT';
    return Scaffold(
      appBar: AppBar(title: const Text('So sánh hai bản')),
      body: view.when(
        skipLoadingOnRefresh: false,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'hai bản', error: e, onRetry: () => ref.refresh(conflictProvider(widget.seq).future)),
        data: (v) => v == null
            ? const EmptyState(icon: Icons.cloud_done_outlined, title: 'Đã xử lý xong', message: 'Bản ghi này không còn xung đột.')
            : _Compare(view: v, locked: locked, sameVersion: sameVersion),
      ),
      bottomNavigationBar: v == null
          ? null
          : FormActionBar(
              children: [
                if (locked)
                  FilledButton(onPressed: _busy ? null : () => _resolve(mine: false), child: const Text('Lấy bản kia'))
                else ...[
                  OutlinedButton(onPressed: _busy ? null : () => _resolve(mine: false), child: const Text('Lấy bản kia')),
                  FilledButton(
                    onPressed: _busy ? null : () => _resolve(mine: true),
                    child: Text(sameVersion ? 'Gửi lại' : 'Giữ của tôi'),
                  ),
                ],
              ],
            ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({required this.view, required this.locked, required this.sameVersion});
  final ConflictView view;
  final bool locked;
  final bool sameVersion;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final diff = view.fields.where((f) => f.differs).toList();
    final same = view.fields.where((f) => !f.differs && !f.bothEmpty).toList();
    final serverAt = DateTime.tryParse('${view.server['updated_at'] ?? ''}');
    String at(DateTime d) => DateFormat('HH:mm dd/MM').format(d.toLocal());
    final reason = locked
        ? 'Bản trên máy chủ đã xác nhận hoặc đã hủy nên không sửa được nữa. Nếu số của bạn mới đúng, '
              'hãy lấy bản kia, rồi hủy bản đó và ghi lại.'
        : sameVersion
        ? '${view.op.lastError ?? 'Máy chủ chưa nhận thay đổi này'}.'
        : 'Bản ghi này đã được sửa ở máy khác trước khi thay đổi của bạn lên máy chủ. '
              'Bạn giữ bản nào thì bản còn lại bị bỏ.';
    return ListView(
      padding: pagePadding(context),
      children: [
        Text(view.title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(reason, style: text.bodyMedium?.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        Text(
          [
            'Của tôi ghi lúc ${at(view.op.createdAt)}',
            if (serverAt != null) 'Bản kia sửa lúc ${at(serverAt)}',
          ].join('\n'),
          style: AppText.muted,
        ),
        const SizedBox(height: 16),
        if (diff.isEmpty)
          Text('Nội dung hai bản giống nhau, chọn bản nào cũng được.', style: text.bodyMedium)
        else
          Text('${diff.length} chỗ khác nhau', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        for (final f in diff)
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(f.label, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _Versions(
                  mine: (title: 'Của tôi', value: f.mine),
                  server: (title: 'Bản kia', value: f.server),
                ),
              ],
            ),
          ),
        if (same.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Giống nhau', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final f in same)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('${f.label}: ${f.mine}', style: text.bodyMedium?.copyWith(color: AppColors.textSecondary)),
            ),
        ],
      ],
    );
  }
}

typedef _Version = ({String title, String value});

class _Versions extends StatelessWidget {
  const _Versions({required this.mine, required this.server});
  final _Version mine;
  final _Version server;

  @override
  Widget build(BuildContext context) {
    final boxes = [_box(context, mine, AppColors.greenSoft), _box(context, server, AppColors.surfaceMuted)];
    // Chữ hệ thống lớn: xếp dọc để số tiền, tên sản phẩm không bị ngắt giữa chừng.
    if (isLargeText(context)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [boxes[0], const SizedBox(height: 8), boxes[1]]);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Expanded(child: boxes[0]), const SizedBox(width: 8), Expanded(child: boxes[1])],
      ),
    );
  }

  Widget _box(BuildContext context, _Version v, Color color) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(v.title, style: text.bodySmall?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text(v.value, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
