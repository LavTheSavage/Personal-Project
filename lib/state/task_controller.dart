import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/task_repository.dart';
import '../models/task.dart';
import '../services/notification_service.dart';

final repositoryProvider =
    Provider<TaskRepository>((_) => throw UnimplementedError());

final taskControllerProvider =
    AsyncNotifierProvider<TaskController, List<Task>>(TaskController.new);

class TaskController extends AsyncNotifier<List<Task>> {
  TaskRepository get _repo => ref.read(repositoryProvider);
  NotificationService get _notify => NotificationService.instance;

  @override
  Future<List<Task>> build() => _repo.all();

  List<Task> get _current => state.valueOrNull ?? const [];

  Future<void> refresh() async => state = AsyncData(await _repo.all());

  // State updates first so lists react instantly, then the disk catches up.
  Future<void> save(Task t) async {
    final n = t.copyWith(updatedAt: DateTime.now());
    final exists = _current.any((x) => x.id == n.id);
    state = AsyncData(exists
        ? [for (final x in _current) x.id == n.id ? n : x]
        : [..._current, n]);
    await _repo.upsert(n);
    if (n.dueAt != null) await _notify.ensurePermission();
    await _notify.schedule(n);
  }

  Future<void> toggle(Task t) async {
    final n = t.done
        ? t.copyWith(done: false, clearDoneAt: true, updatedAt: DateTime.now())
        : t.completed();
    state = AsyncData([for (final x in _current) x.id == n.id ? n : x]);
    await _repo.upsert(n);
    await _notify.schedule(n);
  }

  Future<void> remove(Task t) async {
    final n = t.copyWith(isDeleted: true, updatedAt: DateTime.now());
    state = AsyncData(_current.where((x) => x.id != t.id).toList());
    await _repo.upsert(n);
    await _notify.cancel(t);
  }

  Future<void> restore(Task t) async {
    final n = t.copyWith(isDeleted: false, updatedAt: DateTime.now());
    state = AsyncData([..._current, n]);
    await _repo.upsert(n);
    await _notify.schedule(n);
  }
}
