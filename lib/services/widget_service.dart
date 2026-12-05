import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';

/// Pushes the top four open tasks to the home screen widget whenever tasks
/// change. The widget never polls, so it costs nothing in between.
class WidgetService {
  static Future<void> push(List<Task> all) async {
    try {
      final now = DateTime.now();
      final endToday = DateTime(now.year, now.month, now.day + 1);
      bool overdue(Task t) => t.dueAt != null && t.dueAt!.isBefore(now);
      final open = all
          .where((t) =>
              !t.done &&
              !t.isDeleted &&
              (t.dueAt != null
                  ? t.dueAt!.isBefore(endToday)
                  : t.priority == TaskPriority.immediate))
          .toList()
        ..sort((a, b) {
          if (overdue(a) != overdue(b)) return overdue(a) ? -1 : 1;
          final c = a.priority.index.compareTo(b.priority.index);
          return c != 0
              ? c
              : (a.dueAt ?? endToday).compareTo(b.dueAt ?? endToday);
        });

      await HomeWidget.saveWidgetData<int>('count', open.length);
      for (var i = 0; i < 4; i++) {
        final t = i < open.length ? open[i] : null;
        final meta = t == null
            ? ''
            : overdue(t)
                ? 'Overdue'
                : t.dueAt == null
                    ? ''
                    : DateFormat.jm().format(t.dueAt!);
        await HomeWidget.saveWidgetData<String>('title$i', t?.title ?? '');
        await HomeWidget.saveWidgetData<String>('meta$i', meta);
        await HomeWidget.saveWidgetData<int>('prio$i', t?.priority.index ?? 2);
      }
      await HomeWidget.updateWidget(androidName: 'NudgeWidgetProvider');
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'home screen widget',
        context: ErrorDescription('while updating task widget data'),
      ));
    }
  }
}
