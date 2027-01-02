// Task reminders: a local notification at each open task's due time (also when the app is closed).
import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'clock.dart';
import 'i18n.dart';

class Reminders {
  Reminders._();

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Timer? _debounce;

  static Future<void> init() async {
    if (_ready) return;
    initTimeZones();
    const settings = InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher'));
    await _plugin.initialize(settings);
    _ready = true;
  }

  /// Asks for the notification permission (Android 13 and later).
  static Future<bool> requestPermission() async {
    try {
      await init();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return (await android?.requestNotificationsPermission()) ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Asks Android for permission to schedule exact alarms (Android 12+). Returns whether exact timing is allowed.
  static Future<bool> requestExactAlarms() async {
    try {
      await init();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return false;
      if (await android.canScheduleExactNotifications() ?? false) return true;
      await android.requestExactAlarmsPermission();
      return await android.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shows one notification now, to check that alerts reach the user.
  static Future<bool> showTest(String title, String body) async {
    try {
      if (!await requestPermission()) return false;
      await _plugin.show(
        _testId,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'task_due',
            'Task due time',
            channelDescription: 'Alerts when a task is due',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static const int _testId = 0x3ffffff0;

  /// Re-schedules after a save; several saves in a row are merged into one pass.
  static void scheduleSoon(Map<String, dynamic> db) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () => syncTasks(db));
  }

  /// Cancels every reminder, then schedules one for each open task whose due time is still ahead.
  static Future<void> syncTasks(Map<String, dynamic> db) async {
    try {
      await init();
      await _plugin.cancelAll();
      final prefs = db['preferences'];
      if (prefs is Map && prefs['taskAlerts'] == false) return;
      final tasks = db['tasks'];
      if (tasks is! List) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      // Exact timing only when Android allows it (Android 14+ can withhold it); otherwise close to the time.
      final exact = await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.canScheduleExactNotifications() ??
          false;
      var count = 0;
      for (final e in tasks.whereType<Map>()) {
        if (count >= 60) break;
        final due = e['dueAt'];
        if (e['done'] == true || due is! num || due <= now) continue;
        await _plugin.zonedSchedule(
          _idFor(e['id'].toString()),
          I18n.ar ? 'موعد المهمة' : 'Task due',
          (e['title'] ?? '').toString(),
          tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, due.toInt()),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'task_due',
              'Task due time',
              channelDescription: 'Alerts when a task is due',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
        count++;
      }
    } catch (_) {
      // Reminders are optional: a failure here must never block saving the data.
    }
  }

  /// Stable id per task (String.hashCode is not guaranteed across runs).
  static int _idFor(String s) {
    var h = 0;
    for (final c in s.codeUnits) {
      h = (h * 31 + c) & 0x3fffffff;
    }
    return h;
  }
}
