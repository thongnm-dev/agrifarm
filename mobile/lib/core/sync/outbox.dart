import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';

/// Thao tác chờ đẩy lên server. `path` là đường dẫn REST tương đối với /api/v1.
abstract final class OutboxOps {
  static const create = 'CREATE';
  static const update = 'UPDATE';
}

extension OutboxWriter on AppDatabase {
  Future<void> enqueue({
    required String farmId,
    required String entityType,
    required String entityId,
    required String operation,
    required String path,
    required Map<String, dynamic> body,
    String method = 'POST',
    int? baseVersion,
  }) {
    return into(syncOutbox).insert(SyncOutboxCompanion.insert(
      farmId: farmId,
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payload: jsonEncode({'method': method, 'path': path, 'body': body, 'base_version': ?baseVersion}),
      idempotencyKey: const Uuid().v4(),
    ));
  }

  Stream<List<SyncOutboxData>> watchOpenOutbox() => (select(syncOutbox)
        ..where((t) => t.state.isNotValue('DONE'))
        ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
      .watch();
}
