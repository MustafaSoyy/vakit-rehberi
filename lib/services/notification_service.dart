import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/prayer_day.dart';
import 'reminder_plan.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Fallback is only used if the OS does not expose an IANA timezone.
      tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final androidGranted = await android?.requestNotificationsPermission();

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    final iosGranted = await ios?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    // On platforms without a runtime permission prompt, the platform channel
    // may return null; scheduling can still proceed.
    return androidGranted ?? iosGranted ?? true;
  }

  Future<void> _tail = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final task = _tail.then<T>((_) => action());
    _tail = task.then<void>((_) {}, onError: (Object _) {});
    return task;
  }

  Future<void> cancelAll() => _enqueue(() async {
    await initialize();
    await _plugin.cancelAll();
  });

  /// Schedules today's and tomorrow's five prayer notifications.
  /// Sunrise is shown in the timetable but is not treated as a prayer alarm.
  Future<int> scheduleNextTwoDays(List<PrayerDay> days) =>
      _enqueue(() => _schedule(days));

  Future<int> _schedule(List<PrayerDay> days) async {
    await initialize();
    final plan = planReminders(days, DateTime.now());
    if (plan.isEmpty) return 0;
    final previous = await _plugin.pendingNotificationRequests();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'prayer_times',
        'Namaz vakitleri',
        channelDescription: 'Namaz vakti hatırlatmaları',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );

    for (final reminder in plan) {
      final prayer = reminder.prayer;
      await _plugin.zonedSchedule(
        reminder.id,
        '${prayer.name} vakti',
        '${prayer.name} vakti girdi. Hayırlı ibadetler.',
        tz.TZDateTime.from(prayer.at, tz.local),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    // Stable IDs replace matching alarms. Only prune after every write succeeds.
    final keep = plan.map((item) => item.id).toSet();
    for (final request in previous) {
      if (!keep.contains(request.id)) await _plugin.cancel(request.id);
    }
    return plan.length;
  }
}
