import 'dart:math' as math;

class QiblaCalculator {
  static const double kaabaLatitude = 21.422487;
  static const double kaabaLongitude = 39.826206;

  /// Returns the initial great-circle bearing from the user's coordinates
  /// to the Kaaba, measured clockwise from true north in degrees [0, 360).
  static double bearingFrom(double latitude, double longitude) {
    final lat1 = _radians(latitude);
    final lat2 = _radians(kaabaLatitude);
    final deltaLon = _radians(kaabaLongitude - longitude);

    final y = math.sin(deltaLon);
    final x = math.cos(lat1) * math.tan(lat2) -
        math.sin(lat1) * math.cos(deltaLon);
    final bearing = math.atan2(y, x) * 180 / math.pi;
    return (bearing + 360) % 360;
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}
