import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/task_repository.dart';
import '../models/task.dart';
import '../util/format.dart';
import 'widget_service.dart';

class ReliabilityStatus {
  const ReliabilityStatus({
    required this.notifications,
    required this.exact,
    required this.battery,
  });
  final bool notifications, exact, battery;
  bool get allGood => notifications && exact && battery;
}

/// Runs when the user taps Done / Snooze on a notification, even if the app is
/// closed. Does its work and exits; nothing stays alive in the background.
@pragma('vm:entry-point')
void notificationBackground(NotificationResponse r) {
  DartPluginRegistrant.ensureInitialized();
  NotificationService.handleAction(r);
}

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(
        tz.getLocation(await FlutterTimezone.getLocalTimezone()));
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_nudge'),
      ),
      onDidReceiveNotificationResponse:
          (_) {}, // a plain tap just opens the app
      onDidReceiveBackgroundNotificationResponse: notificationBackground,
    );
    _ready = true;
  }

  static Future<void> handleAction(NotificationResponse r) async {
    final id = r.payload;
    final action = r.actionId;
    if (id == null || (action != 'done' && action != 'snooze')) return;
    final svc = NotificationService.instance;
    await svc.init();
    final repo = await TaskRepository.open();
    final task = await repo.get(id);
    if (task == null) return;
    if (action == 'done') {
      final next = task.completed();
      await repo.upsert(next);
      await svc.schedule(next);
    } else {
      final until = await svc.snooze(task, 10);
      await repo
          .upsert(task.copyWith(snoozedUntil: until)); // local only, not synced
    }
    await WidgetService.push(await repo.all());
  }

  // ---- permissions ----

  Future<bool> ensurePermission() async {
    if (await Permission.notification.isGranted) return true;
    return (await Permission.notification.request()).isGranted;
  }

  Future<ReliabilityStatus> status() async => ReliabilityStatus(
        notifications: await Permission.notification.isGranted,
        exact: await Permission.scheduleExactAlarm.isGranted,
        battery: await Permission.ignoreBatteryOptimizations.isGranted,
      );

  Future<bool> _canExact() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  // ---- scheduling ----

  Future<void> cancel(Task t) async {
    await init();
    for (var i = 0; i < 4; i++) {
      await _plugin.cancel(t.notifBase + i);
    }
  }

  NotificationDetails _details(Task t) {
    final (id, name, importance, priority) = switch (t.priority) {
      TaskPriority.immediate => (
          'nudge_immediate',
          'Immediate',
          Importance.max,
          Priority.max
        ),
      TaskPriority.high => (
          'nudge_high',
          'High priority',
          Importance.high,
          Priority.high
        ),
      _ => (
          'nudge_default',
          'Reminders',
          Importance.defaultImportance,
          Priority.defaultPriority
        ),
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(
        id,
        name,
        importance: importance,
        priority: priority,
        category: AndroidNotificationCategory.reminder,
        actions: const [
          AndroidNotificationAction('done', 'Done', cancelNotification: true),
          AndroidNotificationAction('snooze', 'Snooze 10 min',
              cancelNotification: true),
        ],
      ),
    );
  }

  Future<AndroidScheduleMode> _mode(Task t) async {
    final wantsExact =
        t.priority == TaskPriority.immediate || t.priority == TaskPriority.high;
    return wantsExact && await _canExact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> _zoned(int id, String title, String body, DateTime at, Task t,
      AndroidScheduleMode mode,
      {DateTimeComponents? match}) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.local),
      _details(t),
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: match,
      payload: t.id,
    );
  }

  /// Hands alarms to the OS and returns. No timers, no services, no wake locks.
  Future<void> schedule(Task t) async {
    await init();
    await cancel(t);
    final due = t.dueAt;
    if (t.done || t.isDeleted || due == null) return;

    final now = DateTime.now();
    var fire = due.subtract(Duration(minutes: t.remindBefore));
    final step = switch (t.repeat) {
      Repeat.daily => 1,
      Repeat.weekly => 7,
      Repeat.none => 0
    };

    if (step == 0) {
      if (fire.isBefore(now)) {
        if (!due.isAfter(now)) return; // already past, nothing to remind about
        fire = due;
      }
    } else {
      while (!fire.isAfter(now)) {
        fire = DateTime(
            fire.year, fire.month, fire.day + step, fire.hour, fire.minute);
      }
    }

    final mode = await _mode(t);
    final body = '${t.category} · due ${dueLabel(due)}';
    await _zoned(t.notifBase, t.title, body, fire, t, mode,
        match: switch (t.repeat) {
          Repeat.daily => DateTimeComponents.time,
          Repeat.weekly => DateTimeComponents.dayOfWeekAndTime,
          Repeat.none => null,
        });

    // Immediate tasks nag twice more, until marked done.
    if (t.priority == TaskPriority.immediate && step == 0) {
      for (final (i, mins) in [(1, 10), (2, 30)]) {
        await _zoned(t.notifBase + i, 'Still open: ${t.title}', body,
            fire.add(Duration(minutes: mins)), t, mode);
      }
    }
  }

  /// Returns when the snooze ends. Pending follow-up nags are dropped.
  Future<DateTime> snooze(Task t, int minutes) async {
    await init();
    await _plugin.cancel(t.notifBase + 1);
    await _plugin.cancel(t.notifBase + 2);
    final until = DateTime.now().add(Duration(minutes: minutes));
    await _zoned(t.notifBase + 3, t.title, 'Snoozed · ${t.category}', until, t,
        await _mode(t));
    return until;
  }
}
