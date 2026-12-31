import 'package:flutter_test/flutter_test.dart';
import 'package:vakit_rehberi/models/prayer_day.dart';
import 'package:vakit_rehberi/services/reminder_plan.dart';
import 'package:vakit_rehberi/utils/qibla_calculator.dart';

PrayerDay day(DateTime date) => PrayerDay.fromApi(date: date, timings: {
  'Fajr': '06:00', 'Sunrise': '07:30', 'Dhuhr': '12:15',
  'Asr': '15:00', 'Maghrib': '18:00', 'Isha': '19:30',
});

void main() {
  final today = day(DateTime(2026, 12, 31));
  final tomorrow = day(DateTime(2027, 1, 1));

  test('two days across New Year yield ten unique reminders without sunrise', () {
    final plan = planReminders([tomorrow, today, today], today.date);
    expect(plan, hasLength(10));
    expect(plan.map((item) => item.id).toSet(), hasLength(10));
    expect(plan.every((item) => item.prayer.isPrayer), isTrue);
    expect(plan.first.prayer.at, DateTime(2026, 12, 31, 6));
    expect(plan.last.prayer.at, DateTime(2027, 1, 1, 19, 30));
  });

  test('past times and the ten-second boundary are excluded with stable IDs', () {
    final earlier = planReminders([today], today.date);
    final later = planReminders([today], DateTime(2026, 12, 31, 12, 14, 50));
    expect(later.map((item) => item.id), earlier.skip(2).map((item) => item.id));
    expect(planReminders([today], tomorrow.date), isEmpty);
  });

  test('compass crosses north and rejects unavailable readings', () {
    expect(QiblaCalculator.relativeAngle(1, 359), 2);
    expect(QiblaCalculator.relativeAngle(359, 1), 358);
    expect(QiblaCalculator.relativeAngle(90, -90), 180);
    for (final sample in [null, double.nan, double.infinity]) {
      expect(QiblaCalculator.relativeAngle(90, sample), isNull);
    }
  });
}
