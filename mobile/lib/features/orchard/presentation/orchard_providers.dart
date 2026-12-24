import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/orchard_repository.dart';
import '../domain/orchard.dart';

final orchardRepositoryProvider = Provider<OrchardRepository>((ref) =>
    OrchardRepository(ref.watch(apiClientProvider), ref.watch(databaseProvider)));

final orchardsProvider = StreamProvider<List<Orchard>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(orchardRepositoryProvider).watchOrchards(farm.id);
});

/// Vườn đã lưu trữ: không còn trong danh sách, bộ lọc và form, chỉ xem lại được.
final archivedOrchardsProvider = StreamProvider<List<Orchard>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(orchardRepositoryProvider).watchOrchards(farm.id, archived: true);
});

final orchardProvider = StreamProvider.family<Orchard?, String>((ref, id) =>
    ref.watch(orchardRepositoryProvider).watchOrchard(id));

final blocksProvider = StreamProvider.family<List<OrchardBlock>, String>(
    (ref, orchardId) => ref.watch(orchardRepositoryProvider).watchBlocks(orchardId));
