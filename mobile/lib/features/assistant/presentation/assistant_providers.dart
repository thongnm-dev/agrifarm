import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../auth/presentation/auth_controller.dart';

/// Trợ lý AI (Phase 5) chỉ chạy khi có mạng: số liệu do server tổng hợp và gửi đi.
class AssistantApi {
  AssistantApi(this._ref);
  final Ref _ref;

  String get _base => '/farms/${_ref.read(currentFarmProvider).id}/assistant';

  Future<Map<String, dynamic>> status() => _ref.read(apiClientProvider).get(_base);

  Future<List<Map<String, dynamic>>> checks(String? orchardId) async {
    final r = await _ref.read(apiClientProvider).get('$_base/checks', query: {'orchard_id': ?orchardId});
    return (r['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> history() async {
    final r = await _ref.read(apiClientProvider).get('$_base/history');
    return (r['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  /// Bật kèm nhà cung cấp = chủ trang trại đồng ý gửi số liệu tổng hợp tới nhà cung cấp đó.
  Future<Map<String, dynamic>> setEnabled(bool enabled, {String? provider}) =>
      _ref.read(apiClientProvider).put('$_base/settings', body: {'enabled': enabled, 'provider': ?provider});

  /// question rỗng = rà soát tổng quát.
  Future<Map<String, dynamic>> ask(String question, String? orchardId) =>
      _ref.read(apiClientProvider).post('$_base/ask', body: {'question': question, 'orchard_id': ?orchardId});
}

final assistantApiProvider = Provider<AssistantApi>(AssistantApi.new);

final assistantStatusProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(assistantApiProvider).status(),
);

final dataChecksProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String?>(
  (ref, orchardId) => ref.watch(assistantApiProvider).checks(orchardId),
);

final assistantHistoryProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) => ref.watch(assistantApiProvider).history(),
);
