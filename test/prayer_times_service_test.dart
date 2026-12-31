import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'package:vakit_rehberi/services/prayer_times_service.dart';

void main() {
  test('invalid coordinates are rejected before contacting the API', () async {
    var requests = 0;
    final service = PrayerTimesService(client: MockClient((request) async {
      requests++;
      throw StateError('An invalid location triggered a request');
    }));
    addTearDown(service.close);

    final date = DateTime(2027, 1, 1);
    for (final (latitude, longitude) in [
      (double.nan, 35.0),
      (39.0, double.infinity),
      (-91.0, 35.0),
      (39.0, 181.0),
    ]) {
      await expectLater(
        service.fetchDay(latitude: latitude, longitude: longitude, date: date),
        throwsRangeError,
      );
    }
    expect(requests, 0);
  });
}
