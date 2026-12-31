import 'dart:math' as math;

class QiblaCalculator {
  static const double kaabaLatitude = 21.422487;
  static const double kaabaLongitude = 39.826206;

  /// Returns the initial great-circle bearing from the user's coordinates
  /// to the Kaaba, measured clockwise from true north in degrees [0, 360).
  static double bearingFrom(double latitude, double longitude) {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw ArgumentError.value(latitude, 'latitude', 'Expected -90 to 90 degrees');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw ArgumentError.value(longitude, 'longitude', 'Expected -180 to 180 degrees');
    }
    final lat1 = _radians(latitude);
    final lat2 = _radians(kaabaLatitude);
    final deltaLon = _radians(kaabaLongitude - longitude);

    final y = math.sin(deltaLon);
    final x = math.cos(lat1) * math.tan(lat2) -
        math.sin(lat1) * math.cos(deltaLon);
    final bearing = math.atan2(y, x) * 180 / math.pi;
    return (bearing + 360) % 360;
  }

  /// Clockwise turn from the sensor heading to a geographic bearing.
  static double? relativeAngle(double bearing, double? heading) {
    if (heading == null || !heading.isFinite || !bearing.isFinite) return null;
    return (bearing - heading) % 360;
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}
