import 'dart:convert';
import '../models/prayer_day.dart';

/// One location, two explicit calendar dates. Never reuse yesterday's hours.
String timetableSnapshot(double lat, double lon, List<PrayerDay> days) {
  return jsonEncode({
    'latitude': lat,
    'longitude': lon,
    'days': {
      for (final day in days)
        day.date.toIso8601String(): {
          for (final entry in day.entries) entry.key: entry.timeText,
        },
    },
  });
}

List<PrayerDay> cachedDays(String? raw, double lat, double lon, DateTime now) {
  if (raw == null) return [];
  try {
    final data = jsonDecode(raw);
    if (data is! Map || data['latitude'] != lat || data['longitude'] != lon) {
      return [];
    }
    final days = data['days'];
    if (days is! Map) return [];
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    if (days[today.toIso8601String()] is! Map<String, dynamic>) return [];
    return [
      for (final date in [today, tomorrow])
        if (days[date.toIso8601String()] is Map<String, dynamic>)
          PrayerDay.fromApi(date: date, timings: days[date.toIso8601String()]),
    ];
  } on FormatException {
    return [];
  }
}
