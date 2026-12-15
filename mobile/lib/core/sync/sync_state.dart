/// Trạng thái đồng bộ của một bản ghi trên máy (ADR-004).
enum SyncState {
  localOnly('LOCAL_ONLY'),
  pending('PENDING'),
  syncing('SYNCING'),
  synced('SYNCED'),
  failed('FAILED'),
  conflict('CONFLICT');

  const SyncState(this.code);
  final String code;

  static SyncState fromCode(String code) =>
      values.firstWhere((s) => s.code == code, orElse: () => SyncState.pending);
}
