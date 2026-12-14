import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/prayer_day.dart';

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

  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
  }

  /// Schedules today's and tomorrow's five prayer notifications.
  /// Sunrise is shown in the timetable but is not treated as a prayer alarm.
  Future<int> scheduleNextTwoDays(List<PrayerDay> days) async {
    await initialize();
    await _plugin.cancelAll();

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

    var scheduledCount = 0;
    final now = tz.TZDateTime.now(tz.local);

    for (final day in days) {
      for (var index = 0; index < day.prayerEntries.length; index++) {
        final prayer = day.prayerEntries[index];
        final scheduledDate = tz.TZDateTime.from(prayer.at, tz.local);
        if (!scheduledDate.isAfter(now.add(const Duration(seconds: 10)))) {
          continue;
        }

        final id = _notificationId(day.date, index);
        await _plugin.zonedSchedule(
          id,
          '${prayer.name} vakti',
          '${prayer.name} vakti girdi. Hayırlı ibadetler.',
          scheduledDate,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        scheduledCount++;
      }
    }

    return scheduledCount;
  }

  int _notificationId(DateTime date, int index) {
    // Stable, positive ID: YYMMDD * 10 + prayer index.
    final yymmdd = (date.year % 100) * 10000 + date.month * 100 + date.day;
    return yymmdd * 10 + index;
  }
}
