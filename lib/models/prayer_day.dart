class PrayerTime {
  const PrayerTime({
    required this.key,
    required this.name,
    required this.timeText,
    required this.at,
    required this.isPrayer,
  });

  final String key;
  final String name;
  final String timeText;
  final DateTime at;
  final bool isPrayer;
}

class PrayerDay {
  const PrayerDay({required this.date, required this.entries});

  final DateTime date;
  final List<PrayerTime> entries;

  List<PrayerTime> get prayerEntries =>
      entries.where((entry) => entry.isPrayer).toList(growable: false);

  factory PrayerDay.fromApi({
    required DateTime date,
    required Map<String, dynamic> timings,
  }) {
    const definitions = <(String, String, String, bool)>[
      ('Fajr', 'İmsak', 'Fajr', true),
      ('Sunrise', 'Güneş', 'Sunrise', false),
      ('Dhuhr', 'Öğle', 'Dhuhr', true),
      ('Asr', 'İkindi', 'Asr', true),
      ('Maghrib', 'Akşam', 'Maghrib', true),
      ('Isha', 'Yatsı', 'Isha', true),
    ];

    final entries = definitions.map((definition) {
      final key = definition.$1;
      final name = definition.$2;
      final apiKey = definition.$3;
      final isPrayer = definition.$4;
      final raw = timings[apiKey]?.toString() ?? '';
      final match = RegExp(r'^(\d{1,2}):(\d{2})(?:\s+\([^)]+\))?
      if (match == null) {
        throw FormatException('API yanıtında $apiKey saati okunamadı: $raw');
      }

      final hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      if (hour > 23 || minute > 59) {
        throw FormatException('Geçersiz vakit: $apiKey ($raw)');
      }
      final at = DateTime(date.year, date.month, date.day, hour, minute);
      final timeText =
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

      return PrayerTime(
        key: key,
        name: name,
        timeText: timeText,
        at: at,
        isPrayer: isPrayer,
      );
    }).toList(growable: false);

    return PrayerDay(date: DateTime(date.year, date.month, date.day), entries: entries);
  }
}
)
          .firstMatch(raw.trim());
      if (match == null) {
        throw FormatException('API yanıtında $apiKey saati okunamadı: $raw');
      }

      final hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      final at = DateTime(date.year, date.month, date.day, hour, minute);
      final timeText =
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

      return PrayerTime(
        key: key,
        name: name,
        timeText: timeText,
        at: at,
        isPrayer: isPrayer,
      );
    }).toList(growable: false);

    return PrayerDay(date: DateTime(date.year, date.month, date.day), entries: entries);
  }
}
