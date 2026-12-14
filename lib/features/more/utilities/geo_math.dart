import 'dart:math' as math;
import '../../../l10n/app_localizations.dart';

/// رياضيات المساحة والـ GIS (Dart نقي بدون اعتماد على Flutter).
///
/// المصادر والمراجع (كل صيغة هنا منشورة ومعروفة، لا اختراع محلي):
/// - ثوابت WGS84: NIMA TR8350.2 (a = 6378137 م، 1/f = 298.257223563).
/// - إسقاط UTM العرضي لمركاتور: متسلسلات Snyder, "Map Projections —
///   A Working Manual", USGS Professional Paper 1395 (1987)، وهي نفس
///   صيغ DMA TM 8358.2. دقة المتسلسلة داخل النطاق الواحد بحدود
///   المليمتر مقارنةً بحل إسقاطي كامل لنفس المرجع (datum)، لكن الدقة
///   الفعلية على الأرض محدودة بدقة الإدخال ومرجع القياس الأصلي —
///   التحويل لا يصنع دقة غير موجودة في المدخلات.
/// - المسافة الجيوديسية: Vincenty inverse, T. Vincenty (1975),
///   "Direct and Inverse Solutions of Geodesics on the Ellipsoid",
///   Survey Review 23(176). لا يتقارب قرب النقطتين المتقابلتين
///   (antipodal)؛ عندها نرجع null ويُستخدم هافرساين الكروي مع تسميته
///   تقريبًا صراحةً في الواجهة.
/// - هافرساين: صيغة كروية بنصف قطر أرضي متوسط IUGG ‏6371008.8 م؛
///   خطؤها مقابل الإهليجي قد يبلغ ~0.5٪ من المسافة.
/// - مساحة المضلع: صيغة Shoelace (Gauss) في المستوى؛ في الوضع
///   الجغرافي تُسقط النقاط إلى UTM أولًا، فالمساحة مساحة إسقاطية
///   تتأثر بتشوه مقياس UTM (حتى ~0.04٪ عند حواف النطاق).

const double _a = 6378137.0; // نصف القطر الاستوائي WGS84 (م)
const double _f = 1 / 298.257223563; // تفلطح WGS84
const double _k0 = 0.9996; // معامل مقياس UTM على خط الطول المركزي
final double _e2 = _f * (2 - _f); // مربع الاختلاف المركزي الأول
final double _ep2 = _e2 / (1 - _e2); // مربع الاختلاف المركزي الثاني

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

/// خط عرض صالح جغرافيًا (-90..90) وخط طول (-180..180)، وقيم منتهية.
bool isValidLatLon(double lat, double lon) =>
    lat.isFinite && lon.isFinite && lat.abs() <= 90 && lon.abs() <= 180;

/// UTM معرف فقط بين 80° جنوبًا و84° شمالًا (خارجها UPS القطبي).
bool isValidUtmLat(double lat) => lat.isFinite && lat >= -80 && lat <= 84;

int utmZoneForLon(double lon) {
  final z = ((lon + 180) / 6).floor() + 1;
  return z.clamp(1, 60);
}

/// النطاق مع استثناءات UTM الرسمية: النرويج (56–64°N بين 3–12°E يأخذ
/// النطاق 32 ممتدًا) وسفالبارد (72–84°N: النطاقات الفردية 31/33/35/37
/// ممتدة). بدونها تخرج إحداثيات صحيحة رياضيًا لكن مختلفة عن الخرائط
/// الرسمية لتلك المناطق.
int utmZoneForLatLon(double lat, double lon) {
  if (lat >= 56 && lat < 64 && lon >= 3 && lon < 12) return 32;
  if (lat >= 72 && lat <= 84) {
    if (lon >= 0 && lon < 9) return 31;
    if (lon >= 9 && lon < 21) return 33;
    if (lon >= 21 && lon < 33) return 35;
    if (lon >= 33 && lon < 42) return 37;
  }
  return utmZoneForLon(lon);
}

double _centralMeridian(int zone) => degToRad((zone - 1) * 6 - 180 + 3.0);

/// قوس خط الطول من خط الاستواء (Snyder PP1395 صيغة 3-21).
double _meridianArc(double phi) {
  final e4 = _e2 * _e2;
  final e6 = e4 * _e2;
  return _a *
      ((1 - _e2 / 4 - 3 * e4 / 64 - 5 * e6 / 256) * phi -
          (3 * _e2 / 8 + 3 * e4 / 32 + 45 * e6 / 1024) * math.sin(2 * phi) +
          (15 * e4 / 256 + 45 * e6 / 1024) * math.sin(4 * phi) -
          (35 * e6 / 3072) * math.sin(6 * phi));
}

/// WGS84 (lat/lon بالدرجات العشرية) → UTM. يُحدَّد النطاق تلقائياً
/// (مع استثناءات النرويج/سفالبارد) ما لم يُمرَّر صراحةً.
/// المستدعي مسؤول عن التحقق من [isValidUtmLat] وخط الطول.
Utm latLonToUtm(double lat, double lon, {int? zone}) {
  final z = zone ?? utmZoneForLatLon(lat, lon);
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

  final x = _k0 *
          n *
          (aa +
              (1 - t + c) * math.pow(aa, 3) / 6 +
              (5 - 18 * t + t * t + 72 * c - 58 * _ep2) *
                  math.pow(aa, 5) /
                  120) +
      500000.0;
  var y = _k0 *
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

/// UTM → WGS84 (Snyder PP1395 صيغ 8-17..8-21 تقريبًا).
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
  final phi1 = mu +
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

  final phi = phi1 -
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
  final lam = lam0 +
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

/// يحوّل درجات عشرية إلى د/ق/ث مع معالجة التقريب (لا يظهر 60.00 ثانية
/// أبداً، ولا إشارة سالبة على صفر بعد التقريب).
DmsParts ddToDmsParts(double dd, {int decimals = 2}) {
  final scale = math.pow(10, decimals).toDouble();
  var totalSec = (dd.abs() * 3600 * scale).round() / scale;
  final neg = dd < 0 && totalSec > 0;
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

/// DMS → درجات عشرية. الإشارة من الدرجات (وتشمل -0)؛ الدقائق والثواني
/// تُؤخذ بقيمتها المطلقة — التحقق من مداهما (0..60) على المستدعي.
double dmsToDd(double d, double m, double s) {
  final sign = (d < 0 || d.toString().startsWith('-')) ? -1.0 : 1.0;
  return sign * (d.abs() + m.abs() / 60.0 + s.abs() / 3600.0);
}

// ------------------------------------------------------------ مسافات واتجاهات
const double earthRadiusMeters = 6371008.8; // نصف القطر المتوسط IUGG

/// هافرساين الكروي: تقريب سريع، خطؤه حتى ~0.5٪ مقابل الإهليجي.
double haversineMeters(LatLon p1, LatLon p2) {
  final dLat = degToRad(p2.lat - p1.lat);
  final dLon = degToRad(p2.lon - p1.lon);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(degToRad(p1.lat)) *
          math.cos(degToRad(p2.lat)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 *
      earthRadiusMeters *
      math.asin(math.min(1.0, math.sqrt(a.toDouble())));
}

/// السمت الابتدائي الكروي (0–360 من الشمال مع عقارب الساعة).
/// لنقطتين متطابقتين لا سمت معرف — atan2(0,0)=0 هنا، فالتحقق على
/// المستدعي قبل العرض.
double initialBearingDeg(LatLon p1, LatLon p2) {
  final phi1 = degToRad(p1.lat);
  final phi2 = degToRad(p2.lat);
  final dLon = degToRad(p2.lon - p1.lon);
  final y = math.sin(dLon) * math.cos(phi2);
  final x = math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(dLon);
  return normalizeDeg(radToDeg(math.atan2(y, x)));
}

class GeodesicResult {
  final double distanceMeters;

  /// سمت البداية وسمت الرجوع (من النقطة الثانية إلى الأولى)، 0–360.
  /// null عندما تتطابق النقطتان (لا اتجاه معرف).
  final double? forwardAzimuthDeg;
  final double? backAzimuthDeg;
  const GeodesicResult(
    this.distanceMeters,
    this.forwardAzimuthDeg,
    this.backAzimuthDeg,
  );
}

/// Vincenty inverse على إهليجي WGS84 (Vincenty 1975): دقة دون
/// المليمتر للمسافات العادية. يرجع null عند عدم التقارب (نقطتان
/// شبه متقابلتين) — عندها هافرساين هو البديل مع تسميته تقريبًا.
GeodesicResult? vincentyInverse(LatLon p1, LatLon p2) {
  const a = _a;
  const f = _f;
  final b = a * (1 - f);
  final l = degToRad(p2.lon - p1.lon);
  final u1 = math.atan((1 - f) * math.tan(degToRad(p1.lat)));
  final u2 = math.atan((1 - f) * math.tan(degToRad(p2.lat)));
  final sinU1 = math.sin(u1), cosU1 = math.cos(u1);
  final sinU2 = math.sin(u2), cosU2 = math.cos(u2);

  var lambda = l;
  var sinSigma = 0.0, cosSigma = 0.0, sigma = 0.0;
  var cosSqAlpha = 0.0, cos2SigmaM = 0.0;
  var converged = false;
  for (var i = 0; i < 200; i++) {
    final sinLambda = math.sin(lambda), cosLambda = math.cos(lambda);
    sinSigma = math.sqrt(
      math.pow(cosU2 * sinLambda, 2) +
          math.pow(cosU1 * sinU2 - sinU1 * cosU2 * cosLambda, 2),
    );
    if (sinSigma == 0) {
      return const GeodesicResult(0, null, null); // نقطتان متطابقتان
    }
    cosSigma = sinU1 * sinU2 + cosU1 * cosU2 * cosLambda;
    sigma = math.atan2(sinSigma, cosSigma);
    final sinAlpha = cosU1 * cosU2 * sinLambda / sinSigma;
    cosSqAlpha = 1 - sinAlpha * sinAlpha;
    cos2SigmaM =
        cosSqAlpha == 0 ? 0 : cosSigma - 2 * sinU1 * sinU2 / cosSqAlpha;
    final c = f / 16 * cosSqAlpha * (4 + f * (4 - 3 * cosSqAlpha));
    final prev = lambda;
    lambda = l +
        (1 - c) *
            f *
            sinAlpha *
            (sigma +
                c *
                    sinSigma *
                    (cos2SigmaM +
                        c * cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM)));
    if ((lambda - prev).abs() < 1e-12) {
      converged = true;
      break;
    }
  }
  if (!converged) return null;

  final uSq = cosSqAlpha * (a * a - b * b) / (b * b);
  final bigA =
      1 + uSq / 16384 * (4096 + uSq * (-768 + uSq * (320 - 175 * uSq)));
  final bigB = uSq / 1024 * (256 + uSq * (-128 + uSq * (74 - 47 * uSq)));
  final deltaSigma = bigB *
      sinSigma *
      (cos2SigmaM +
          bigB /
              4 *
              (cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM) -
                  bigB /
                      6 *
                      cos2SigmaM *
                      (-3 + 4 * sinSigma * sinSigma) *
                      (-3 + 4 * cos2SigmaM * cos2SigmaM)));
  final distance = b * bigA * (sigma - deltaSigma);

  final sinLambda = math.sin(lambda), cosLambda = math.cos(lambda);
  final forward = normalizeDeg(
    radToDeg(
      math.atan2(cosU2 * sinLambda, cosU1 * sinU2 - sinU1 * cosU2 * cosLambda),
    ),
  );
  // صيغة Vincenty تعطي سمت الاتجاه عند الوصول؛ سمت الرجوع عكسه +180.
  final arrival = normalizeDeg(
    radToDeg(
      math.atan2(cosU1 * sinLambda, -sinU1 * cosU2 + cosU1 * sinU2 * cosLambda),
    ),
  );
  return GeodesicResult(distance, forward, normalizeDeg(arrival + 180));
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

/// مساحة ومحيط مضلع (Shoelace) من نقاط [e, n] مرتبة حول الحدود.
/// أقل من 3 نقاط ليس مضلعًا: المساحة والمحيط صفر (لا محيط مضاعف
/// مضلل لقطعة مستقيمة). المضلع المتقاطع مع نفسه يعطي مساحة صافية
/// (فرق الفصين) لا مجموعها — راجع [polygonSelfIntersects].
PolygonStats polygonStats(List<List<double>> pts) {
  if (pts.length < 3) return const PolygonStats(0, 0);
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

double _cross(List<double> o, List<double> a, List<double> b) =>
    (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);

bool _segmentsCross(
  List<double> p1,
  List<double> p2,
  List<double> p3,
  List<double> p4,
) {
  final d1 = _cross(p3, p4, p1);
  final d2 = _cross(p3, p4, p2);
  final d3 = _cross(p1, p2, p3);
  final d4 = _cross(p1, p2, p4);
  return ((d1 > 0) != (d2 > 0)) &&
      ((d3 > 0) != (d4 > 0)) &&
      d1 != 0 &&
      d2 != 0 &&
      d3 != 0 &&
      d4 != 0;
}

/// هل يتقاطع حد المضلع مع نفسه (شكل ربطة/فراشة)؟ عندها رقم Shoelace
/// مساحة صافية مضللة ويجب تنبيه المستخدم لمراجعة ترتيب النقاط.
/// O(n²) — للمضلعات الكبيرة جدًا يقرر المستدعي حد الفحص.
bool polygonSelfIntersects(List<List<double>> pts) {
  final n = pts.length;
  if (n < 4) return false;
  for (var i = 0; i < n; i++) {
    final a1 = pts[i], a2 = pts[(i + 1) % n];
    for (var j = i + 2; j < n; j++) {
      if (i == 0 && j == n - 1) continue; // ضلعان متجاوران عند الإغلاق
      if (_segmentsCross(a1, a2, pts[j], pts[(j + 1) % n])) return true;
    }
  }
  return false;
}

// الفدان المصري = 4200.8333 م² (24 قيراطًا × 175.0347 م² تقريبًا؛
// القيمة الشائعة رسميًا 4200.83 م²). تقريب معلن لا قيمة دقيقة مطلقة.
const double feddanM2 = 4200.8333;
const double qiratM2 = feddanM2 / 24; // القيراط
const double sahmM2 = qiratM2 / 24; // السهم

class FeddanParts {
  final int feddan;
  final int qirat;
  final double sahm;
  const FeddanParts(this.feddan, this.qirat, this.sahm);

  /// العرض بلغة الواجهة (نفس مفتاح GIS حتى لا تتكرر الترجمة).
  String format(AppLocalizations l10n) => l10n.gisFeddanParts(
        '$feddan',
        '$qirat',
        sahm.toStringAsFixed(2),
      );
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

// ------------------------------------------------------------- مقياس الرسم
/// سم على الخريطة → متر على الطبيعة لمقياس 1:n.
double mapCmToGroundM(double cm, double scaleDenominator) =>
    cm * scaleDenominator / 100;

/// متر على الطبيعة → سم على الخريطة لمقياس 1:n.
double groundMToMapCm(double m, double scaleDenominator) =>
    m * 100 / scaleDenominator;

/// سم² على الخريطة → م² على الطبيعة (تتضاعف بمربع المقام).
double mapAreaCm2ToGroundM2(double cm2, double scaleDenominator) =>
    cm2 * scaleDenominator * scaleDenominator / 10000;

// ---------------------------------------------------------------- الميزانية
class LevelRowInput {
  final double? bs; // قراءة خلفية
  final double? fs; // قراءة أمامية
  const LevelRowInput({this.bs, this.fs});
}

class LevelingResult {
  /// منسوب كل صف (null لصف لم يكتمل حسابه).
  final List<double?> levels;
  final double sumBs;
  final double sumFs;
  final double? lastLevel;

  /// فرق التحقق الحسابي ΣBS−ΣFS مقابل (آخر−أول منسوب). هذا تحقق
  /// حسابي داخلي فقط — يتحقق دائمًا تقريبًا بطبيعة الحساب، وليس
  /// إغلاقًا ميدانيًا على نقطة معلومة.
  final double? arithmeticDiff;

  /// خطأ الإغلاق الحقيقي: آخر منسوب محسوب − منسوب الإغلاق المعلوم
  /// (null إن لم يُدخل منسوب إغلاق).
  final double? misclosure;

  /// صفوف ناقصة كسرت السلسلة (FS مفقودة أو BS تحويل مفقودة).
  final bool hasIncompleteRows;

  const LevelingResult({
    required this.levels,
    required this.sumBs,
    required this.sumFs,
    required this.lastLevel,
    required this.arithmeticDiff,
    required this.misclosure,
    required this.hasIncompleteRows,
  });
}

/// جدول ميزانية بطريقة ارتفاع الجهاز (HI): HI = RL + BS، وRL النقطة
/// التالية = HI − FS، ونقطة التحويل تحمل BS جديدة لموضع جهاز جديد.
/// [closingRl] منسوب نقطة إغلاق معلومة لحساب خطأ الإغلاق الحقيقي.
LevelingResult computeLeveling({
  required double? bmRl,
  required List<LevelRowInput> rows,
  double? closingRl,
}) {
  final levels = List<double?>.filled(rows.length, null);
  var sumBs = 0.0;
  var sumFs = 0.0;
  double? lastRl;
  var incomplete = false;
  if (bmRl != null && rows.isNotEmpty && rows.first.bs != null) {
    levels[0] = bmRl;
    var hi = bmRl + rows.first.bs!;
    sumBs += rows.first.bs!;
    lastRl = bmRl;
    for (var i = 1; i < rows.length; i++) {
      final fs = rows[i].fs;
      if (fs == null) {
        // صف بلا FS: السلسلة تنقطع؛ أي BS فيه بلا منسوب لا معنى لها،
        // والصفوف التالية تُحسب من آخر HI معروف مع علم النقص.
        incomplete = true;
        continue;
      }
      final rl = hi - fs;
      levels[i] = rl;
      sumFs += fs;
      lastRl = rl;
      final bs = rows[i].bs;
      if (bs != null) {
        hi = rl + bs;
        sumBs += bs;
      } else if (i < rows.length - 1 &&
          rows.skip(i + 1).any((r) => r.fs != null)) {
        // نقاط تالية بلا BS تحويل: تُحسب من نفس موضع الجهاز — قد
        // يكون مقصودًا (أرصاد وسيطة) أو نسيانًا؛ نعلّمه ناقصًا ليُنتبه.
        incomplete = true;
      }
    }
  } else if (rows.length > 1) {
    incomplete = bmRl == null || (rows.isNotEmpty && rows.first.bs == null);
  }
  final arithmeticDiff = (bmRl != null && lastRl != null && rows.length > 1)
      ? (sumBs - sumFs) - (lastRl - bmRl)
      : null;
  final misclosure = (closingRl != null && lastRl != null && rows.length > 1)
      ? lastRl - closingRl
      : null;
  return LevelingResult(
    levels: levels,
    sumBs: sumBs,
    sumFs: sumFs,
    lastLevel: lastRl,
    arithmeticDiff: arithmeticDiff,
    misclosure: misclosure,
    hasIncompleteRows: incomplete,
  );
}

// ------------------------------------------------------------------ إدخال
/// يقبل أرقاماً بالعربية/الهندية وفاصلة عشرية عربية أو لاتينية،
/// وفاصل آلاف عربي (٬). يرفض NaN/Infinity نصيًا وعدديًا — قيمة غير
/// منتهية في حقل مساحي خطأ إدخال لا نتيجة.
/// ملحوظة: الفاصلة اللاتينية فاصلة عشرية هنا (29,0661 = 29.0661) لا
/// فاصل آلاف؛ كتابة 315,081 تعني 315.081 لا 315081.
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
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch == '٬' || ch == ' ' || ch == '\u00A0') {
      // فاصل آلاف عربي أو مسافة: يُتجاهل (1٬000 = 1000).
      continue;
    } else if (ch == '−' || ch == '–') {
      b.write('-');
    } else {
      b.write(ch);
    }
  }
  var t = b.toString();
  // فاصلة آلاف إنجليزية (1,000 / 1,234,567.5) ليست فاصلة عشرية؛
  // غير ذلك الفاصلة عشرية كما يكتبها كثيرون (1,5 = 1.5).
  if (RegExp(r'^-?\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(t)) {
    t = t.replaceAll(',', '');
  } else {
    t = t.replaceAll(',', '.');
  }
  final v = double.tryParse(t);
  // tryParse يقبل NaN وInfinity نصيًا؛ ليست أرقامًا يدخلها مستخدم.
  return (v == null || !v.isFinite) ? null : v;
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
