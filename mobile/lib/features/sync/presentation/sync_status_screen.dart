import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/providers.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_actions.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/widgets/empty_state.dart';

final _outboxProvider = StreamProvider((ref) => ref.watch(databaseProvider).watchOpenOutbox());

const _entityLabels = {
  'orchard': 'Vườn',
  'orchard_block': 'Khu vực',
  'product': 'Sản phẩm',
  'crop_cycle': 'Mùa vụ',
  'growth_stage': 'Chuyển giai đoạn',
  'activity': 'Hoạt động',
  'harvest': 'Thu hoạch',
  'sale': 'Phiếu bán',
  'finance_txn': 'Khoản thu/chi',
  'buyer': 'Người mua',
  'purchase': 'Nhập kho',
};

/// WF-18 Trạng thái đồng bộ: bản ghi đang chờ, lỗi và xung đột.
class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ops = ref.watch(_outboxProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trạng thái đồng bộ'),
        actions: [
          IconButton(tooltip: 'Đồng bộ ngay', onPressed: () => syncNow(ref, context), icon: const Icon(Icons.sync)),
        ],
      ),
      body: ops.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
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
                  final body = (jsonDecode(op.payload) as Map)['body'] as Map;
                  final color = op.state == 'PENDING' ? AppColors.warning : AppColors.error;
                  final stateLabel = switch (op.state) {
                    'CONFLICT' => 'Xung đột',
                    'FAILED' => 'Lỗi',
                    _ => 'Đang chờ',
                  };
                  return ListTile(
                    title: Text(
                      '${_entityLabels[op.entityType] ?? op.entityType}: ${body['name'] ?? body['performed_on'] ?? body['started_on'] ?? ''}',
                    ),
                    subtitle: Text(
                      [
                        'Tạo lúc ${DateFormat('HH:mm dd/MM').format(op.createdAt)}',
                        if (op.lastError != null) op.lastError!,
                      ].join('\n'),
                    ),
                    isThreeLine: op.lastError != null,
                    trailing: op.state == 'PENDING'
                        ? Text(stateLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700))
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
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Đồng ý')),
      ],
    ),
  );
  if (ok == true) await sync.discard(seq);
}
