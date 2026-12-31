import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/prayer_day.dart';

class PrayerTimesService {
  PrayerTimesService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const int turkeyDiyanetMethod = 13;
  static const String _baseUrl = 'https://api.aladhan.com/v1';

  Future<PrayerDay> fetchDay({
    required double latitude,
    required double longitude,
    required DateTime date,
  }) async {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw RangeError.range(latitude, -90, 90, 'latitude');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw RangeError.range(longitude, -180, 180, 'longitude');
    }

    final datePart =
        '${date.day.toString().padLeft(2, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.year}';

    final uri = Uri.parse('$_baseUrl/timings/$datePart').replace(
      queryParameters: {
        'latitude': latitude.toStringAsFixed(6),
        'longitude': longitude.toStringAsFixed(6),
        'method': '$turkeyDiyanetMethod',
      },
    );

    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Namaz vakitleri alınamadı (HTTP ${response.statusCode}).');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['code'] != 200) {
      throw Exception('Namaz vakti servisi geçerli bir yanıt vermedi.');
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic> || data['timings'] is! Map) {
      throw const FormatException('Namaz vakti yanıtının biçimi beklenenden farklı.');
    }

    final timings = Map<String, dynamic>.from(data['timings'] as Map);
    return PrayerDay.fromApi(date: date, timings: timings);
  }

  void close() => _client.close();
}
