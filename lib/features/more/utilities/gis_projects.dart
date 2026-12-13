import 'dart:convert';

import 'geo_math.dart';

/// مشاريع مساحية محفوظة (نقاط حدود قطعة) + تصدير CSV/GPX.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر في backup_prefs): مفتاح
/// [gisProjectsPrefsKey] مستثنى من النسخة الاحتياطية غير المشفّرة —
/// إحداثيات حدود أرض المستخدم بدقة السنتيمتر بيانات موقع حساسة لا
/// مكان لها في ملف نصي قابل للمشاركة بالخطأ. الحفظ/النقل المقصود
/// يكون بتصدير CSV/GPX صراحةً من داخل الأداة، وهو ما تنبّه له الواجهة.
const String gisProjectsPrefsKey = 'gis_projects_v1';

const int gisMaxProjects = 50;
const int gisMaxPointsPerProject = 2000;
const int gisMaxProjectNameLength = 80;

enum GisPointMode { planar, geographic }

class GisProject {
  final String id;
  final String name;
  final GisPointMode mode;

  /// نقاط [x, y]: مستوي = [E, N] بالمتر، جغرافي = [lat, lon] بالدرجات.
  final List<List<double>> points;
  final int createdAtMs;

  const GisProject({
    required this.id,
    required this.name,
    required this.mode,
    required this.points,
    required this.createdAtMs,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mode': mode.name,
        'points': points,
        'createdAtMs': createdAtMs,
      };
}

String encodeGisProjects(List<GisProject> projects) =>
    jsonEncode(projects.take(gisMaxProjects).map((p) => p.toJson()).toList());

/// فكّ محصّن: أي تلف (JSON مشوّه، أنواع خاطئة، نقاط غير منتهية أو
/// خارج مدى الجغرافي، تجاوز سقوف) يُسقط المشروع التالف وحده ولا
/// يُسقط القائمة كلها ولا يرمي استثناءً للواجهة.
List<GisProject> decodeGisProjects(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const [];
  }
  if (decoded is! List) return const [];
  final out = <GisProject>[];
  for (final entry in decoded) {
    if (out.length >= gisMaxProjects) break;
    final p = _decodeProject(entry);
    if (p != null) out.add(p);
  }
  return out;
}

GisProject? _decodeProject(Object? entry) {
  if (entry is! Map) return null;
  final id = entry['id'];
  final name = entry['name'];
  final modeName = entry['mode'];
  final rawPoints = entry['points'];
  final created = entry['createdAtMs'];
  if (id is! String || id.isEmpty) return null;
  if (name is! String || name.trim().isEmpty) return null;
  GisPointMode? mode;
  for (final m in GisPointMode.values) {
    if (m.name == modeName) mode = m;
  }
  if (mode == null) return null;
  if (rawPoints is! List ||
      rawPoints.length < 3 ||
      rawPoints.length > gisMaxPointsPerProject) {
    return null;
  }
  final points = <List<double>>[];
  for (final rp in rawPoints) {
    if (rp is! List || rp.length != 2) return null;
    final x = rp[0], y = rp[1];
    if (x is! num || y is! num) return null;
    final xd = x.toDouble(), yd = y.toDouble();
    if (!xd.isFinite || !yd.isFinite) return null;
    if (mode == GisPointMode.geographic && !isValidLatLon(xd, yd)) {
      return null;
    }
    points.add([xd, yd]);
  }
  return GisProject(
    id: id,
    name: name.trim().substring(
          0,
          name.trim().length > gisMaxProjectNameLength
              ? gisMaxProjectNameLength
              : name.trim().length,
        ),
    mode: mode,
    points: points,
    createdAtMs: created is num ? created.toInt() : 0,
  );
}

/// تحليل نقاط الحدود من نص: نقطة في كل سطر، الفاصل مسافة أو فاصلة
/// منقوطة أو فاصلة لاتينية (عند غياب المسافات). الأرقام العربية
/// والفاصلة العشرية العربية مقبولة عبر [parseNum].
/// يرجع (النقاط، رقم السطر الخاطئ أو null). النقطة الأولى مكررة في
/// النهاية (إغلاق صريح شائع في ملفات المساحة) تُحذف لأن المضلع
/// يُغلق تلقائيًا في الحساب.
(List<List<double>>, int?) parsePolygonPointsText(String text) {
  final pts = <List<double>>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty) continue;
    List<String> parts;
    if (line.contains(';')) {
      parts = line.split(';');
    } else if (!line.contains(RegExp(r'\s')) && line.contains(',')) {
      parts = line.split(',');
    } else {
      parts = line.split(RegExp(r'\s+'));
    }
    parts = parts.where((p) => p.trim().isNotEmpty).toList();
    final x = parts.isNotEmpty ? parseNum(parts[0]) : null;
    final y = parts.length >= 2 ? parseNum(parts[1]) : null;
    if (parts.length != 2 || x == null || y == null) {
      return (pts, i + 1);
    }
    pts.add([x, y]);
  }
  if (pts.length > 1 &&
      pts.first[0] == pts.last[0] &&
      pts.first[1] == pts.last[1]) {
    pts.removeLast();
  }
  return (pts, null);
}

String pointsToText(List<List<double>> points, GisPointMode mode) {
  final decimals = mode == GisPointMode.geographic ? 7 : 3;
  return points
      .map(
        (p) =>
            '${p[0].toStringAsFixed(decimals)} ${p[1].toStringAsFixed(decimals)}',
      )
      .join('\n');
}

/// CSV نظيف بلا تعليقات (تقرأه Excel وبرامج GIS مباشرة).
/// الأرقام بصيغة عشرية لاتينية دائمًا مهما كانت لغة الواجهة.
String gisProjectToCsv(GisProject p) {
  final b = StringBuffer();
  if (p.mode == GisPointMode.geographic) {
    b.writeln('point,lat_deg,lon_deg');
    for (var i = 0; i < p.points.length; i++) {
      b.writeln(
        '${i + 1},${p.points[i][0].toStringAsFixed(7)},${p.points[i][1].toStringAsFixed(7)}',
      );
    }
  } else {
    b.writeln('point,easting_m,northing_m');
    for (var i = 0; i < p.points.length; i++) {
      b.writeln(
        '${i + 1},${p.points[i][0].toStringAsFixed(3)},${p.points[i][1].toStringAsFixed(3)}',
      );
    }
  }
  return b.toString();
}

String _xmlEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// GPX 1.1 للمشاريع الجغرافية فقط (المستوي بلا نطاق/مرجع محفوظ لا
/// يمكن تحويله بأمانة إلى lat/lon) — يرجع null للمستوي.
/// النقاط كـ waypoints مرقمة + مسار مغلق (تكرار النقطة الأولى في
/// النهاية كما تتوقع برامج الخرائط لحدود قطعة).
String? gisProjectToGpx(GisProject p) {
  if (p.mode != GisPointMode.geographic) return null;
  final name = _xmlEscape(p.name);
  final time = p.createdAtMs > 0
      ? DateTime.fromMillisecondsSinceEpoch(
          p.createdAtMs,
          isUtc: true,
        ).toIso8601String()
      : null;
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<gpx version="1.1" creator="Thalab" xmlns="http://www.topografix.com/GPX/1/1">',
    )
    ..writeln('  <metadata><name>$name</name>')
    ..writeln(
      time == null ? '  </metadata>' : '    <time>$time</time>\n  </metadata>',
    );
  for (var i = 0; i < p.points.length; i++) {
    b.writeln(
      '  <wpt lat="${p.points[i][0].toStringAsFixed(7)}" lon="${p.points[i][1].toStringAsFixed(7)}"><name>P${i + 1}</name></wpt>',
    );
  }
  b.writeln('  <trk><name>$name</name><trkseg>');
  for (final pt in [...p.points, if (p.points.isNotEmpty) p.points.first]) {
    b.writeln(
      '    <trkpt lat="${pt[0].toStringAsFixed(7)}" lon="${pt[1].toStringAsFixed(7)}"/>',
    );
  }
  b
    ..writeln('  </trkseg></trk>')
    ..writeln('</gpx>');
  return b.toString();
}

/// اسم ملف آمن للتصدير: يحتفظ بالعربية والحروف والأرقام، ويستبدل
/// ما عداها بشرطة، بسقف طول معقول.
String gisExportFileName(String projectName, String extension) {
  var base = projectName
      .trim()
      .replaceAll(RegExp(r'[^\p{L}\p{N}_-]+', unicode: true), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
  if (base.isEmpty) base = 'thalab-gis';
  if (base.length > 60) base = base.substring(0, 60);
  return '$base.$extension';
}
