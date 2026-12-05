import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/task_repository.dart';
import '../models/task.dart';
import 'notification_service.dart';

/// Local database stays the source of truth. Sync runs on open, on resume and
/// shortly after a change; there is no background polling.
/// Conflicts: the row with the newer updatedAt wins. Snoozes never sync.
class SyncService {
  SyncService._();
  static final instance = SyncService._();
  static bool enabled = false;

  bool _busy = false;
  String? lastError;

  SupabaseClient get _db => Supabase.instance.client;
  bool get signedIn => enabled && _db.auth.currentSession != null;
  String? get email => enabled ? _db.auth.currentUser?.email : null;

  Future<void> signIn(String email, String password) =>
      _db.auth.signInWithPassword(email: email, password: password);

  Future<AuthResponse> signUp(String email, String password) =>
      _db.auth.signUp(email: email, password: password);

  Future<void> signOut() => _db.auth.signOut();

  /// Returns true when tasks on this phone changed because of the sync.
  Future<bool> sync(TaskRepository repo) async {
    if (!signedIn || _busy) return false;
    _busy = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final started = DateTime.now().millisecondsSinceEpoch;
      final lastPull = prefs.getString('sync.lastPull') ?? '1970-01-01T00:00:00Z';
      final lastPush = prefs.getInt('sync.lastPush') ?? 0;

      // Pull by server time (synced_at), so a phone that was offline for days
      // still delivers its edits to the other phone.
      final rows = await _db
          .from('tasks')
          .select()
          .gt('synced_at', lastPull)
          .order('synced_at', ascending: true);
      final local = {for (final t in await repo.everything()) t.id: t};
      final pulled = <String>{};
      var newest = lastPull;
      for (final r in rows) {
        newest = r['synced_at'] as String;
        final mine = local[r['id'] as String];
        final remote = _fromRemote(r, mine);
        if (mine == null || remote.updatedAt.isAfter(mine.updatedAt)) {
          await repo.upsert(remote);
          await NotificationService.instance.schedule(remote);
          pulled.add(remote.id);
        }
      }

      final dirty = local.values.where((t) =>
          t.updatedAt.millisecondsSinceEpoch > lastPush && !pulled.contains(t.id));
      if (dirty.isNotEmpty) {
        await _db.from('tasks').upsert([for (final t in dirty) _toRemote(t)]);
      }

      await prefs.setString('sync.lastPull', newest);
      await prefs.setInt('sync.lastPush', started);
      lastError = null;
      return pulled.isNotEmpty;
    } catch (e) {
      lastError = e.toString();
      return false;
    } finally {
      _busy = false;
    }
  }

  Map<String, dynamic> _toRemote(Task t) => {
        'id': t.id,
        'title': t.title,
        'notes': t.notes,
        'priority': t.priority.index,
        'category': t.category,
        'due_at': t.dueAt?.toUtc().toIso8601String(),
        'remind_before': t.remindBefore,
        'repeat': t.repeat.index,
        'done': t.done,
        'done_at': t.doneAt?.toUtc().toIso8601String(),
        'created_at': t.createdAt.toUtc().toIso8601String(),
        'updated_at': t.updatedAt.toUtc().toIso8601String(),
        'is_deleted': t.isDeleted,
      };

  Task _fromRemote(Map<String, dynamic> r, Task? mine) {
    DateTime? d(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();
    final id = r['id'] as String;
    return Task(
      id: id,
      title: r['title'] as String,
      notes: r['notes'] as String? ?? '',
      priority: TaskPriority.values[r['priority'] as int],
      category: r['category'] as String,
      dueAt: d(r['due_at']),
      remindBefore: r['remind_before'] as int,
      repeat: Repeat.values[r['repeat'] as int],
      done: r['done'] as bool,
      doneAt: d(r['done_at']),
      createdAt: d(r['created_at'])!,
      updatedAt: d(r['updated_at'])!,
      isDeleted: r['is_deleted'] as bool,
      notifBase: mine?.notifBase ?? (id.hashCode & 0x0FFFFFFF) * 4,
    );
  }
}
