import 'package:flutter_test/flutter_test.dart';
import 'package:vakit_rehberi/utils/qibla_calculator.dart';

void main() {
  test('bearing from the Kaaba is finite and normalized', () {
    final bearing = QiblaCalculator.bearingFrom(
      QiblaCalculator.kaabaLatitude,
      QiblaCalculator.kaabaLongitude,
    );
    expect(bearing.isFinite, isTrue);
    expect(bearing, greaterThanOrEqualTo(0));
    expect(bearing, lessThan(360));
  });

  test('bearing from Istanbul points generally southeast', () {
    final bearing = QiblaCalculator.bearingFrom(41.0082, 28.9784);
    expect(bearing, greaterThan(130));
    expect(bearing, lessThan(160));
  });
}
