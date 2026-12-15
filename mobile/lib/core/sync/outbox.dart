import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';

/// Thao tác chờ đẩy lên server. `path` là đường dẫn REST tương đối với /api/v1.
abstract final class OutboxOps {
  static const create = 'CREATE';
}

extension OutboxWriter on AppDatabase {
  Future<void> enqueue({
    required String farmId,
    required String entityType,
    required String entityId,
    required String operation,
    required String path,
    required Map<String, dynamic> body,
  }) {
    return into(syncOutbox).insert(SyncOutboxCompanion.insert(
      farmId: farmId,
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payload: jsonEncode({'path': path, 'body': body}),
      idempotencyKey: const Uuid().v4(),
    ));
  }

  Stream<List<SyncOutboxData>> watchOpenOutbox() => (select(syncOutbox)
        ..where((t) => t.state.isNotValue('DONE'))
        ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
      .watch();
}
