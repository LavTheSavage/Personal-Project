import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

enum TaskPriority { immediate, high, medium, low }

extension TaskPriorityX on TaskPriority {
  String get label => switch (this) {
        TaskPriority.immediate => 'Immediate',
        TaskPriority.high => 'High',
        TaskPriority.medium => 'Medium',
        TaskPriority.low => 'Low',
      };
}

enum Repeat { none, daily, weekly }

const categories = ['Chores', 'Assignment', 'Personal', 'Other'];

DateTime _plusDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

/// UUID ids, timestamps and a soft-delete flag are here from day one so a
/// Supabase sync layer can be added later without reshaping the data.
@immutable
class Task {
  const Task({
    required this.id,
    required this.title,
    this.notes = '',
    this.priority = TaskPriority.medium,
    this.category = 'Other',
    this.dueAt,
    this.remindBefore = 0,
    this.repeat = Repeat.none,
    this.done = false,
    this.doneAt,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    required this.notifBase,
    this.snoozedUntil,
  });

  final String id;
  final String title;
  final String notes;
  final TaskPriority priority;
  final String category;
  final DateTime? dueAt;
  final int remindBefore; // minutes
  final Repeat repeat;
  final bool done;
  final DateTime? doneAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final int notifBase; // reserves notifBase .. notifBase + 3 for notifications
  final DateTime? snoozedUntil; // this phone only, never synced

  bool get isSnoozed => snoozedUntil != null && snoozedUntil!.isAfter(DateTime.now());

  factory Task.create({
    required String title,
    String notes = '',
    TaskPriority priority = TaskPriority.medium,
    String category = 'Other',
    DateTime? dueAt,
    int remindBefore = 0,
    Repeat repeat = Repeat.none,
  }) {
    final id = const Uuid().v4();
    final now = DateTime.now();
    return Task(
      id: id,
      title: title,
      notes: notes,
      priority: priority,
      category: category,
      dueAt: dueAt,
      remindBefore: remindBefore,
      repeat: repeat,
      createdAt: now,
      updatedAt: now,
      notifBase: (id.hashCode & 0x0FFFFFFF) * 4,
    );
  }

  Task copyWith({
    String? title,
    String? notes,
    TaskPriority? priority,
    String? category,
    DateTime? dueAt,
    bool clearDue = false,
    int? remindBefore,
    Repeat? repeat,
    bool? done,
    DateTime? doneAt,
    bool clearDoneAt = false,
    DateTime? updatedAt,
    bool? isDeleted,
    DateTime? snoozedUntil,
    bool clearSnooze = false,
  }) =>
      Task(
        id: id,
        title: title ?? this.title,
        notes: notes ?? this.notes,
        priority: priority ?? this.priority,
        category: category ?? this.category,
        dueAt: clearDue ? null : (dueAt ?? this.dueAt),
        remindBefore: remindBefore ?? this.remindBefore,
        repeat: repeat ?? this.repeat,
        done: done ?? this.done,
        doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isDeleted: isDeleted ?? this.isDeleted,
        notifBase: notifBase,
        snoozedUntil: clearSnooze ? null : (snoozedUntil ?? this.snoozedUntil),
      );

  /// One-off tasks become done. Recurring tasks roll to the next occurrence.
  Task completed() {
    final now = DateTime.now();
    if (repeat == Repeat.none || dueAt == null) {
      return copyWith(done: true, doneAt: now, updatedAt: now, clearSnooze: true);
    }
    final step = repeat == Repeat.daily ? 1 : 7;
    var next = _plusDays(dueAt!, step);
    while (next.isBefore(now)) {
      next = _plusDays(next, step);
    }
    return copyWith(dueAt: next, updatedAt: now, clearSnooze: true);
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'notes': notes,
        'priority': priority.index,
        'category': category,
        'dueAt': dueAt?.millisecondsSinceEpoch,
        'remindBefore': remindBefore,
        'repeat': repeat.index,
        'done': done ? 1 : 0,
        'doneAt': doneAt?.millisecondsSinceEpoch,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
        'isDeleted': isDeleted ? 1 : 0,
        'notifBase': notifBase,
        'snoozedUntil': snoozedUntil?.millisecondsSinceEpoch,
      };

  static DateTime? _ms(Object? v) =>
      v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);

  factory Task.fromMap(Map<String, Object?> m) => Task(
        id: m['id'] as String,
        title: m['title'] as String,
        notes: m['notes'] as String? ?? '',
        priority: TaskPriority.values[m['priority'] as int],
        category: m['category'] as String? ?? 'Other',
        dueAt: _ms(m['dueAt']),
        remindBefore: m['remindBefore'] as int? ?? 0,
        repeat: Repeat.values[m['repeat'] as int? ?? 0],
        done: (m['done'] as int? ?? 0) == 1,
        doneAt: _ms(m['doneAt']),
        createdAt: _ms(m['createdAt'])!,
        updatedAt: _ms(m['updatedAt'])!,
        isDeleted: (m['isDeleted'] as int? ?? 0) == 1,
        notifBase: m['notifBase'] as int,
        snoozedUntil: _ms(m['snoozedUntil']),
      );
}
