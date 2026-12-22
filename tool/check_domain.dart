import '../lib/models/prayer_day.dart';
import '../lib/utils/qibla_calculator.dart';

PrayerDay parse(String dawn) => PrayerDay.fromApi(
  date: DateTime(2026, 12, 31),
  timings: {'Fajr': dawn, 'Sunrise': '07:10', 'Dhuhr': '12:00',
    'Asr': '15:00', 'Maghrib': '17:00', 'Isha': '19:00'},
);

void check(bool valid, String message) {
  if (!valid) throw StateError(message);
}

void main() {
  final day = parse(' 5:03 (+03) ');
  check(day.entries.first.timeText == '05:03', 'zero padding');
  check(day.entries.first.at == DateTime(2026, 12, 31, 5, 3), 'calendar date');
  check(day.prayerEntries.length == 5, 'five prayer notifications');
  check(day.prayerEntries.every((p) => p.key != 'Sunrise'), 'exclude sunrise');
  for (final input in ['', '24:00', '12:60', '123:00', '12:000', 'bad 05:00']) {
    try {
      parse(input);
      throw StateError('Accepted invalid input: $input');
    } on FormatException {
      continue;
    }
  }
  final meridian = QiblaCalculator.kaabaLongitude;
  check(QiblaCalculator.bearingFrom(40, meridian) == 180, 'due south');
  check(QiblaCalculator.bearingFrom(0, meridian) == 0, 'due north');
  for (final coordinates in <List<double>>[
    [double.nan, 0], [91, 0], [-91, 0], [0, 181], [0, -181], [0, double.infinity],
  ]) {
    try {
      QiblaCalculator.bearingFrom(coordinates[0], coordinates[1]);
      throw StateError('Accepted invalid coordinates: $coordinates');
    } on ArgumentError {
      continue;
    }
  }
  print('Prayer time and bearing checks passed.');
}
