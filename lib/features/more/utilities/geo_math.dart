import 'dart:math' as math;

/// رياضيات المساحة والـ GIS (Dart نقي بدون اعتماد على Flutter).

const double _a = 6378137.0; // نصف القطر الاستوائي WGS84
const double _f = 1 / 298.257223563;
const double _k0 = 0.9996;
final double _e2 = _f * (2 - _f);
final double _ep2 = _e2 / (1 - _e2);

double degToRad(double d) => d * math.pi / 180.0;
double radToDeg(double r) => r * 180.0 / math.pi;

class LatLon {
  final double lat;
  final double lon;
  const LatLon(this.lat, this.lon);
}

class Utm {
  final int zone;
  final bool north;
  final double easting;
  final double northing;
  const Utm(this.zone, this.north, this.easting, this.northing);
}

int utmZoneForLon(double lon) {
  final z = ((lon + 180) / 6).floor() + 1;
  return z.clamp(1, 60);
}

double _centralMeridian(int zone) => degToRad((zone - 1) * 6 - 180 + 3.0);

double _meridianArc(double phi) {
  final e4 = _e2 * _e2;
  final e6 = e4 * _e2;
  return _a *
      ((1 - _e2 / 4 - 3 * e4 / 64 - 5 * e6 / 256) * phi -
          (3 * _e2 / 8 + 3 * e4 / 32 + 45 * e6 / 1024) * math.sin(2 * phi) +
          (15 * e4 / 256 + 45 * e6 / 1024) * math.sin(4 * phi) -
          (35 * e6 / 3072) * math.sin(6 * phi));
}

/// WGS84 (lat/lon بالدرجات العشرية) → UTM. يُحدَّد النطاق تلقائياً ما لم يُمرَّر.
Utm latLonToUtm(double lat, double lon, {int? zone}) {
  final z = zone ?? utmZoneForLon(lon);
  final phi = degToRad(lat);
  final lam = degToRad(lon);
  final lam0 = _centralMeridian(z);

  final sinP = math.sin(phi);
  final cosP = math.cos(phi);
  final tanP = math.tan(phi);
  final n = _a / math.sqrt(1 - _e2 * sinP * sinP);
  final t = tanP * tanP;
  final c = _ep2 * cosP * cosP;
  final aa = (lam - lam0) * cosP;
  final m = _meridianArc(phi);

  final x =
      _k0 *
          n *
          (aa +
              (1 - t + c) * math.pow(aa, 3) / 6 +
              (5 - 18 * t + t * t + 72 * c - 58 * _ep2) *
                  math.pow(aa, 5) /
                  120) +
      500000.0;
  var y =
      _k0 *
      (m +
          n *
              tanP *
              (aa * aa / 2 +
                  (5 - t + 9 * c + 4 * c * c) * math.pow(aa, 4) / 24 +
                  (61 - 58 * t + t * t + 600 * c - 330 * _ep2) *
                      math.pow(aa, 6) /
                      720));
  final north = lat >= 0;
  if (!north) {
    y += 10000000.0;
  }
  return Utm(z, north, x, y);
}

/// UTM → WGS84.
LatLon utmToLatLon(Utm u) {
  final x = u.easting - 500000.0;
  final y = u.north ? u.northing : u.northing - 10000000.0;
  final lam0 = _centralMeridian(u.zone);

  final e4 = _e2 * _e2;
  final e6 = e4 * _e2;
  final m = y / _k0;
  final mu = m / (_a * (1 - _e2 / 4 - 3 * e4 / 64 - 5 * e6 / 256));
  final sq = math.sqrt(1 - _e2);
  final e1 = (1 - sq) / (1 + sq);
  final phi1 =
      mu +
      (3 * e1 / 2 - 27 * math.pow(e1, 3) / 32) * math.sin(2 * mu) +
      (21 * e1 * e1 / 16 - 55 * math.pow(e1, 4) / 32) * math.sin(4 * mu) +
      (151 * math.pow(e1, 3) / 96) * math.sin(6 * mu) +
      (1097 * math.pow(e1, 4) / 512) * math.sin(8 * mu);

  final sinP = math.sin(phi1);
  final cosP = math.cos(phi1);
  final tanP = math.tan(phi1);
  final n1 = _a / math.sqrt(1 - _e2 * sinP * sinP);
  final t1 = tanP * tanP;
  final c1 = _ep2 * cosP * cosP;
  final r1 = _a * (1 - _e2) / math.pow(1 - _e2 * sinP * sinP, 1.5);
  final d = x / (n1 * _k0);

  final phi =
      phi1 -
      (n1 * tanP / r1) *
          (d * d / 2 -
              (5 + 3 * t1 + 10 * c1 - 4 * c1 * c1 - 9 * _ep2) *
                  math.pow(d, 4) /
                  24 +
              (61 +
                      90 * t1 +
                      298 * c1 +
                      45 * t1 * t1 -
                      252 * _ep2 -
                      3 * c1 * c1) *
                  math.pow(d, 6) /
                  720);
  final lam =
      lam0 +
      (d -
              (1 + 2 * t1 + c1) * math.pow(d, 3) / 6 +
              (5 - 2 * c1 + 28 * t1 - 3 * c1 * c1 + 8 * _ep2 + 24 * t1 * t1) *
                  math.pow(d, 5) /
                  120) /
          cosP;
  return LatLon(radToDeg(phi), radToDeg(lam));
}

// ---------------------------------------------------------------- زوايا
double normalizeDeg(double d) {
  var v = d % 360.0;
  if (v < 0) {
    v += 360.0;
  }
  return v;
}

class DmsParts {
  final bool negative;
  final int d;
  final int m;
  final double s;
  const DmsParts(this.negative, this.d, this.m, this.s);
}

/// يحوّل درجات عشرية إلى د/ق/ث مع معالجة التقريب (لا يظهر 60.00 ثانية أبداً).
DmsParts ddToDmsParts(double dd, {int decimals = 2}) {
  final neg = dd < 0;
  final scale = math.pow(10, decimals).toDouble();
  var totalSec = (dd.abs() * 3600 * scale).round() / scale;
  var d = (totalSec / 3600).floor();
  totalSec -= d * 3600;
  var m = (totalSec / 60).floor();
  var s = totalSec - m * 60;
  if (s >= 60) {
    s = 0;
    m += 1;
  }
  if (m >= 60) {
    m = 0;
    d += 1;
  }
  return DmsParts(neg, d, m, s);
}

String formatDms(double dd, {int decimals = 2, String? hemisphere}) {
  final p = ddToDmsParts(dd, decimals: decimals);
  final sign = (p.negative && hemisphere == null) ? '-' : '';
  final h = hemisphere == null ? '' : ' $hemisphere';
  return "$sign${p.d}° ${p.m.toString().padLeft(2, '0')}′ ${p.s.toStringAsFixed(decimals).padLeft(decimals + 3, '0')}″$h";
}

String formatLatDms(double lat, {int decimals = 2}) =>
    formatDms(lat.abs(), decimals: decimals, hemisphere: lat >= 0 ? 'N' : 'S');

String formatLonDms(double lon, {int decimals = 2}) =>
    formatDms(lon.abs(), decimals: decimals, hemisphere: lon >= 0 ? 'E' : 'W');

double dmsToDd(double d, double m, double s) {
  final sign = (d < 0 || d.toString().startsWith('-')) ? -1.0 : 1.0;
  return sign * (d.abs() + m.abs() / 60.0 + s.abs() / 3600.0);
}

// ------------------------------------------------------------ مسافات واتجاهات
const double earthRadiusMeters = 6371008.8;

double haversineMeters(LatLon p1, LatLon p2) {
  final dLat = degToRad(p2.lat - p1.lat);
  final dLon = degToRad(p2.lon - p1.lon);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(degToRad(p1.lat)) *
          math.cos(degToRad(p2.lat)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 *
      earthRadiusMeters *
      math.asin(math.min(1.0, math.sqrt(a.toDouble())));
}

/// السمت الابتدائي (0–360 من الشمال مع عقارب الساعة).
double initialBearingDeg(LatLon p1, LatLon p2) {
  final phi1 = degToRad(p1.lat);
  final phi2 = degToRad(p2.lat);
  final dLon = degToRad(p2.lon - p1.lon);
  final y = math.sin(dLon) * math.cos(phi2);
  final x =
      math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(dLon);
  return normalizeDeg(radToDeg(math.atan2(y, x)));
}

/// المسافة والسمت في المستوى (إحداثيات E,N بالمتر).
double planarDistance(double e1, double n1, double e2, double n2) => math.sqrt(
  math.pow(e2 - e1, 2).toDouble() + math.pow(n2 - n1, 2).toDouble(),
);

double planarAzimuthDeg(double e1, double n1, double e2, double n2) =>
    normalizeDeg(radToDeg(math.atan2(e2 - e1, n2 - n1)));

/// الاتجاه الربعي المساحي: مثال N 45°00′00″ E.
String quadrantBearing(double azimuthDeg) {
  final az = normalizeDeg(azimuthDeg);
  String ns;
  String ew;
  double ang;
  if (az <= 90) {
    ns = 'N';
    ew = 'E';
    ang = az;
  } else if (az <= 180) {
    ns = 'S';
    ew = 'E';
    ang = 180 - az;
  } else if (az <= 270) {
    ns = 'S';
    ew = 'W';
    ang = az - 180;
  } else {
    ns = 'N';
    ew = 'W';
    ang = 360 - az;
  }
  return '$ns ${formatDms(ang, decimals: 1)} $ew';
}

/// نقطة جديدة من نقطة + سمت + مسافة (مستوي).
List<double> planarForward(
  double e,
  double n,
  double azimuthDeg,
  double distance,
) {
  final az = degToRad(azimuthDeg);
  return [e + distance * math.sin(az), n + distance * math.cos(az)];
}

// ----------------------------------------------------------------- مساحات
class PolygonStats {
  final double area; // م²
  final double perimeter; // م
  const PolygonStats(this.area, this.perimeter);
}

/// مساحة ومحيط مضلع (Shoelace) من نقاط [e, n].
PolygonStats polygonStats(List<List<double>> pts) {
  var sum = 0.0;
  var per = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final p = pts[i];
    final q = pts[(i + 1) % pts.length];
    sum += p[0] * q[1] - q[0] * p[1];
    per += planarDistance(p[0], p[1], q[0], q[1]);
  }
  return PolygonStats(sum.abs() / 2.0, per);
}

const double feddanM2 = 4200.8333; // الفدان المصري
const double qiratM2 = feddanM2 / 24; // القيراط
const double sahmM2 = qiratM2 / 24; // السهم

class FeddanParts {
  final int feddan;
  final int qirat;
  final double sahm;
  const FeddanParts(this.feddan, this.qirat, this.sahm);
  @override
  String toString() =>
      '$feddan فدان  $qirat قيراط  ${sahm.toStringAsFixed(2)} سهم';
}

FeddanParts feddanBreakdown(double m2) {
  var rest = m2.abs();
  var f = (rest / feddanM2).floor();
  rest -= f * feddanM2;
  var q = (rest / qiratM2).floor();
  rest -= q * qiratM2;
  var s = double.parse((rest / sahmM2).toStringAsFixed(2));
  if (s >= 24) {
    s -= 24;
    q += 1;
  }
  if (q >= 24) {
    q -= 24;
    f += 1;
  }
  return FeddanParts(f, q, s);
}

/// يقبل أرقاماً بالعربية/الهندية وفاصلة عشرية عربية.
double? parseNum(String input) {
  var s = input.trim();
  if (s.isEmpty) {
    return null;
  }
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i1 = arabic.indexOf(ch);
    final i2 = persian.indexOf(ch);
    if (i1 >= 0) {
      b.write(i1);
    } else if (i2 >= 0) {
      b.write(i2);
    } else if (ch == '٫' || ch == ',') {
      b.write('.');
    } else if (ch == '−' || ch == '–') {
      b.write('-');
    } else {
      b.write(ch);
    }
  }
  return double.tryParse(b.toString());
}

/// تنسيق رقم بدون أصفار زائدة.
String fmtNum(double v, {int decimals = 4}) {
  if (v.isNaN || v.isInfinite) {
    return '—';
  }
  if (v != 0 && (v.abs() >= 1e12 || v.abs() < 1e-6)) {
    return v.toStringAsExponential(4);
  }
  var s = v.toStringAsFixed(decimals);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
  }
  return s == '-0' ? '0' : s;
}
