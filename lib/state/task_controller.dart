import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/task_repository.dart';
import '../models/task.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';
import '../services/widget_service.dart';

final repositoryProvider = Provider<TaskRepository>((_) => throw UnimplementedError());

final taskControllerProvider =
    AsyncNotifierProvider<TaskController, List<Task>>(TaskController.new);

class TaskController extends AsyncNotifier<List<Task>> {
  TaskRepository get _repo => ref.read(repositoryProvider);
  NotificationService get _notify => NotificationService.instance;
  Timer? _debounce;

  @override
  Future<List<Task>> build() async {
    ref.onDispose(() => _debounce?.cancel());
    final tasks = await _repo.all();
    WidgetService.push(tasks);
    return tasks;
  }

  List<Task> get _current => state.valueOrNull ?? const [];

  // After any edit: refresh the widget now, sync a moment later.
  void _changed() {
    WidgetService.push(_current);
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), syncNow);
  }

  Future<void> refresh() async {
    state = AsyncData(await _repo.all());
    WidgetService.push(_current);
  }

  Future<void> syncNow() async {
    if (await SyncService.instance.sync(_repo)) await refresh();
  }

  // State updates first so lists react instantly, then the disk catches up.
  Future<void> save(Task t) async {
    final n = t.copyWith(updatedAt: DateTime.now(), clearSnooze: true);
    final exists = _current.any((x) => x.id == n.id);
    state = AsyncData(exists
        ? [for (final x in _current) x.id == n.id ? n : x]
        : [..._current, n]);
    await _repo.upsert(n);
    if (n.dueAt != null) await _notify.ensurePermission();
    await _notify.schedule(n);
    _changed();
  }

  Future<void> toggle(Task t) async {
    final n = t.done
        ? t.copyWith(done: false, clearDoneAt: true, updatedAt: DateTime.now())
        : t.completed();
    state = AsyncData([for (final x in _current) x.id == n.id ? n : x]);
    await _repo.upsert(n);
    await _notify.schedule(n);
    _changed();
  }

  Future<void> cancelSnooze(Task t) async {
    final n = t.copyWith(clearSnooze: true);
    state = AsyncData([for (final x in _current) x.id == n.id ? n : x]);
    await _repo.upsert(n);
    await _notify.schedule(n); // also clears the pending snooze alarm
  }

  Future<void> remove(Task t) async {
    final n = t.copyWith(isDeleted: true, updatedAt: DateTime.now());
    state = AsyncData(_current.where((x) => x.id != t.id).toList());
    await _repo.upsert(n);
    await _notify.cancel(t);
    _changed();
  }

  Future<void> restore(Task t) async {
    final n = t.copyWith(isDeleted: false, updatedAt: DateTime.now());
    state = AsyncData([..._current, n]);
    await _repo.upsert(n);
    await _notify.schedule(n);
    _changed();
  }
}
