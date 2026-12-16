import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) => TaskRepository(ref.watch(databaseProvider)));

/// Việc đang mở; tham số là id vườn (null = cả trang trại).
final openTasksProvider = StreamProvider.family<List<FarmTask>, String?>((ref, orchardId) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(taskRepositoryProvider).watchOpen(farm.id, orchardId: orchardId);
});

final closedTasksProvider = StreamProvider<List<FarmTask>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(taskRepositoryProvider).watchClosed(farm.id);
});

final taskProvider = StreamProvider.family<FarmTask?, String>((ref, id) => ref.watch(taskRepositoryProvider).watchOne(id));

final currentUserIdProvider = Provider<String?>((ref) {
  final s = ref.watch(authControllerProvider).value;
  return s is SignedIn ? s.userId : null;
});
