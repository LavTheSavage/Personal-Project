import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/task.dart';

/// The UI never touches the database directly. To add Supabase later, wrap or
/// replace this class; screens stay untouched.
class TaskRepository {
  TaskRepository._(this._db);
  final Database _db;

  static Future<TaskRepository> open() async {
    final path = p.join(await getDatabasesPath(), 'lel.db');
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE tasks (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          notes TEXT NOT NULL DEFAULT '',
          priority INTEGER NOT NULL,
          category TEXT NOT NULL,
          dueAt INTEGER,
          remindBefore INTEGER NOT NULL DEFAULT 0,
          repeat INTEGER NOT NULL DEFAULT 0,
          done INTEGER NOT NULL DEFAULT 0,
          doneAt INTEGER,
          createdAt INTEGER NOT NULL,
          updatedAt INTEGER NOT NULL,
          isDeleted INTEGER NOT NULL DEFAULT 0,
          notifBase INTEGER NOT NULL
        )'''),
    );
    return TaskRepository._(db);
  }

  Future<List<Task>> all() async {
    final rows = await _db.query('tasks',
        where: 'isDeleted = 0', orderBy: 'createdAt ASC');
    return rows.map(Task.fromMap).toList();
  }

  Future<Task?> get(String id) async {
    final rows =
        await _db.query('tasks', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Task.fromMap(rows.first);
  }

  Future<void> upsert(Task t) => _db.insert('tasks', t.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace);
}
