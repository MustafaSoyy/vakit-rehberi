import '../models/prayer_day.dart';

typedef Reminder = ({int id, PrayerTime prayer});

List<Reminder> planReminders(List<PrayerDay> days, DateTime now) {
  final cutoff = now.add(const Duration(seconds: 10));
  final reminders = <int, PrayerTime>{};
  for (final day in days) {
    final date = day.date;
    final dateKey = (date.year % 100) * 10000 + date.month * 100 + date.day;
    for (final (index, prayer) in day.prayerEntries.indexed) {
      if (prayer.at.isAfter(cutoff)) {
        reminders[dateKey * 10 + index] = prayer;
      }
    }
  }
  return reminders.entries
      .map((entry) => (id: entry.key, prayer: entry.value))
      .toList()
    ..sort((a, b) => a.prayer.at.compareTo(b.prayer.at));
}
