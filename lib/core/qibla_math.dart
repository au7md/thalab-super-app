import 'dart:math' as math;

/// Pure qibla/compass math, extracted from the qibla screen so it can be
/// unit-tested without sensors or widgets.
///
/// Bearings are great-circle initial bearings measured clockwise from true
/// north, in degrees [0, 360). This is plain spherical geometry — no
/// religious content is defined here.
class QiblaMath {
  QiblaMath._();

  /// Coordinates of the Kaaba (Masjid al-Haram, Makkah), as already used by
  /// the qibla screen before this extraction.
  static const double kaabaLat = 21.422487;
  static const double kaabaLng = 39.826206;

  /// Heading difference within which the device counts as facing the qibla.
  static const double alignedToleranceDeg = 5.0;

  static double _rad(double deg) => deg * math.pi / 180.0;
  static double _deg(double rad) => rad * 180.0 / math.pi;

  /// Normalizes any angle to [0, 360).
  static double normalize360(double deg) {
    final r = deg % 360.0;
    return r < 0 ? r + 360.0 : r;
  }

  /// Signed shortest-arc difference `target - heading`, in (-180, 180].
  /// Positive means turn right (clockwise), negative means turn left.
  static double signedDiff(double targetDeg, double headingDeg) {
    final d = normalize360(targetDeg - headingDeg);
    return d > 180.0 ? d - 360.0 : d;
  }

  /// Great-circle initial bearing from (lat, lng) to the Kaaba.
  static double qiblaBearing(double lat, double lng) =>
      initialBearing(lat, lng, kaabaLat, kaabaLng);

  /// Great-circle initial bearing from point 1 to point 2, degrees from
  /// true north. Returns 0 when both points coincide.
  static double initialBearing(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final phi1 = _rad(lat1);
    final phi2 = _rad(lat2);
    final dLambda = _rad(lng2 - lng1);
    final y = math.sin(dLambda) * math.cos(phi2);
    final x =
        math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
    if (x == 0 && y == 0) return 0;
    return normalize360(_deg(math.atan2(y, x)));
  }

  /// Haversine distance in kilometres from (lat, lng) to the Kaaba.
  static double distanceToKaabaKm(double lat, double lng) =>
      haversineKm(lat, lng, kaabaLat, kaabaLng);

  static double haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  /// Converts a magnetic compass heading to a true-north heading.
  ///
  /// Phone compasses read magnetic north, while [qiblaBearing] is
  /// measured from true north. [declinationDeg] is the local magnetic
  /// declination (east positive, west negative — Android's
  /// GeomagneticField convention), so true = magnetic + declination.
  /// In Egypt declination is roughly +4.5°, about the whole
  /// [alignedToleranceDeg] budget, so skipping this correction tilts
  /// the dial by that much everywhere.
  static double trueHeading(double magneticDeg, double declinationDeg) =>
      normalize360(magneticDeg + declinationDeg);

  /// One step of circular exponential smoothing for compass headings.
  ///
  /// Moves [previous] toward [next] along the shortest arc by fraction
  /// [alpha] (0..1), so crossing the 0°/360° seam never spins the dial the
  /// long way around. Returns a value in [0, 360).
  static double smoothHeading(double previous, double next, double alpha) {
    final step = signedDiff(next, previous) * alpha.clamp(0.0, 1.0);
    return normalize360(previous + step);
  }

  /// Whether [headingDeg] faces [targetDeg] within [toleranceDeg].
  static bool isAligned(
    double targetDeg,
    double headingDeg, {
    double toleranceDeg = alignedToleranceDeg,
  }) => signedDiff(targetDeg, headingDeg).abs() <= toleranceDeg;

  /// 8-wind cardinal sector for a bearing: 0=N, 1=NE, 2=E, 3=SE, 4=S,
  /// 5=SW, 6=W, 7=NW. Sector boundaries sit at ±22.5° around each wind.
  static int cardinalSector(double bearingDeg) =>
      ((normalize360(bearingDeg) + 22.5) ~/ 45) % 8;
}
