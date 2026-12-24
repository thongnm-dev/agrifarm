import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';


import '../../../app/theme.dart';
import '../../../core/providers.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/widgets/empty_state.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import 'outbox_describe.dart';
import '../../../core/widgets/load_error.dart';

final _outboxProvider = StreamProvider((ref) => ref.watch(databaseProvider).watchOpenOutbox());


/// WF-18 Trạng thái đồng bộ: bản ghi đang chờ, lỗi và xung đột.
class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ops = ref.watch(_outboxProvider);
    final orchardNames = {
      for (final o in [
        ...ref.watch(orchardsProvider).value ?? const <Orchard>[],
        ...ref.watch(archivedOrchardsProvider).value ?? const <Orchard>[],
      ])
        o.id: o.name,
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trạng thái đồng bộ'),
        actions: [
          IconButton(tooltip: 'Đồng bộ ngay', onPressed: () => syncNow(ref, context), icon: const Icon(Icons.sync)),
        ],
      ),
      body: ops.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'trạng thái đồng bộ', error: e, onRetry: () => ref.refresh(_outboxProvider.future)),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.cloud_done_outlined,
                title: 'Đã đồng bộ',
                message: 'Mọi dữ liệu trên máy đã được lưu lên máy chủ.',
              )
            : ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final op = items[i];
                  final payload = jsonDecode(op.payload) as Map;
                  final d = describeOutboxOp(
                    entityType: op.entityType,
                    operation: op.operation,
                    path: '${payload['path'] ?? ''}',
                    body: (payload['body'] as Map?) ?? const {},
                    orchardNames: orchardNames,
                  );
                  final color = op.state == 'PENDING' ? AppColors.warningText : AppColors.error;
                  final stateLabel = switch (op.state) {
                    'CONFLICT' => 'Xung đột',
                    'FAILED' => 'Lỗi',
                    _ => 'Đang chờ',
                  };
                  // Có bản của máy chủ để so: mở màn so sánh. Lệnh bị trùng (xác nhận, hủy) không có gì để so.
                  final compare = op.state == 'CONFLICT' && payload['server_row'] is Map;
                  return ListTile(
                    onTap: compare ? () => context.push('/sync/conflict/${op.seq}') : null,
                    title: Text(d.title),
                    subtitle: Text(
                      [
                        if (d.detail.isNotEmpty) d.detail,
                        'Ghi lúc ${DateFormat('HH:mm dd/MM').format(op.createdAt.toLocal())}',
                        if (compare)
                          'Đã được sửa ở máy khác. Chạm để so sánh hai bản.'
                        else if (op.lastError != null)
                          op.lastError!,
                      ].join('\n'),
                    ),
                    isThreeLine: op.lastError != null || d.detail.isNotEmpty,
                    trailing: op.state == 'PENDING'
                        ? Text(stateLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700))
                        : compare
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('So sánh', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                              Icon(Icons.chevron_right, color: color),
                            ],
                          )
                        : PopupMenuButton<String>(
                            tooltip: 'Xử lý',
                            onSelected: (v) => _resolve(context, ref, op.seq, v, op.state),
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'retry', child: Text('Thử lại')),
                              PopupMenuItem(
                                value: 'discard',
                                child: Text(
                                  op.state == 'CONFLICT' ? 'Giữ bản trên máy chủ' : 'Bỏ thay đổi trên máy',
                                ),
                              ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(stateLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                                  Icon(Icons.more_vert, color: color),
                                ],
                              ),
                            ),
                          ),
                  );
                },
              ),
      ),
    );
  }
}

Future<void> _resolve(BuildContext context, WidgetRef ref, int seq, String action, String state) async {
  final sync = ref.read(syncServiceProvider);
  if (action == 'retry') {
    await sync.retry(seq);
    if (context.mounted) await syncNow(ref, context);
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(state == 'CONFLICT' ? 'Giữ bản trên máy chủ?' : 'Bỏ thay đổi này?'),
      content: const Text('Thay đổi trên máy sẽ bị bỏ và không gửi lên máy chủ nữa.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
        FilledButton(style: AppButtons.filled, onPressed: () => Navigator.pop(ctx, true), child: const Text('Đồng ý')),
      ],
    ),
  );
  if (ok == true) await sync.discard(seq);
}
