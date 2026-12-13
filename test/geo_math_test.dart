import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/utilities/geo_math.dart';
import 'package:thalab_app/features/more/utilities/gis_projects.dart';

void main() {
  group('UTM WGS84', () {
    test('نقطة معروفة: خط الاستواء/غرينتش في النطاق 31N', () {
      // قيمة مرجعية شائعة لـ PROJ: (0,0) -> 31N E166021.443 N0
      final u = latLonToUtm(0, 0);
      expect(u.zone, 31);
      expect(u.north, isTrue);
      expect(u.easting, closeTo(166021.443, 0.01));
      expect(u.northing, closeTo(0, 0.001));
    });

    test('على خط الطول المركزي الـEasting = 500000 تمامًا', () {
      final u = latLonToUtm(29.0661, 33); // مركز النطاق 36
      expect(u.zone, 36);
      expect(u.easting, closeTo(500000, 1e-6));
    });

    test('ذهاب وعودة مليمتري داخل النطاق (شمال وجنوب)', () {
      for (final p in [
        const LatLon(29.0661, 31.0994), // بني سويف
        const LatLon(30.0444, 31.2357), // القاهرة
        const LatLon(-33.8688, 151.2093), // سيدني (جنوب)
        const LatLon(71.0, 8.0),
        const LatLon(-79.0, -45.0),
      ]) {
        final back = utmToLatLon(latLonToUtm(p.lat, p.lon));
        expect(back.lat, closeTo(p.lat, 1e-7), reason: '$p');
        expect(back.lon, closeTo(p.lon, 1e-7), reason: '$p');
      }
    });

    test('استثناءا النرويج وسفالبارد الرسميان', () {
      expect(utmZoneForLatLon(60, 5), 32); // النرويج لا 31
      expect(utmZoneForLatLon(78, 15), 33); // سفالبارد لا 32/34
      expect(utmZoneForLatLon(78, 25), 35);
      expect(utmZoneForLatLon(29, 31), 36); // مصر بلا استثناء
      expect(utmZoneForLon(180), 60);
      expect(utmZoneForLon(-180), 1);
    });

    test('مدى UTM الصادق: -80..84 لا -84..84', () {
      expect(isValidUtmLat(-80), isTrue);
      expect(isValidUtmLat(-80.1), isFalse);
      expect(isValidUtmLat(84), isTrue);
      expect(isValidUtmLat(84.1), isFalse);
      expect(isValidLatLon(90, 180), isTrue);
      expect(isValidLatLon(90.1, 0), isFalse);
      expect(isValidLatLon(double.nan, 0), isFalse);
    });
  });

  group('Vincenty وهافرساين والسمت', () {
    test('مثال Vincenty 1975 المنشور: Flinders Peak ← Buninyong', () {
      final r = vincentyInverse(
        const LatLon(-37.95103342, 144.42486789),
        const LatLon(-37.65282114, 143.92649553),
      )!;
      expect(r.distanceMeters, closeTo(54972.271, 0.01));
      // 306°52′05.37″ وسمت الرجوع 127°10′25.07″
      expect(r.forwardAzimuthDeg, closeTo(306.86816, 0.0001));
      expect(r.backAzimuthDeg, closeTo(127.17363, 0.0001));
    });

    test('نقطتان متطابقتان: صفر وبلا سمت؛ متقابلتان: لا تقارب', () {
      final same = vincentyInverse(
        const LatLon(30, 31),
        const LatLon(30, 31),
      )!;
      expect(same.distanceMeters, 0);
      expect(same.forwardAzimuthDeg, isNull);
      expect(
        vincentyInverse(const LatLon(0, 0), const LatLon(0, 180)),
        isNull,
      );
    });

    test('هافرساين: درجة عرض على الاستواء = R·π/180', () {
      expect(
        haversineMeters(const LatLon(0, 0), const LatLon(1, 0)),
        closeTo(earthRadiusMeters * math.pi / 180, 0.01),
      );
      // القاهرة–الإسكندرية: الكروي أطول من الإهليجي بنحو 0.05٪ هنا
      final sph = haversineMeters(
        const LatLon(30.0444, 31.2357),
        const LatLon(31.2001, 29.9187),
      );
      final geo = vincentyInverse(
        const LatLon(30.0444, 31.2357),
        const LatLon(31.2001, 29.9187),
      )!;
      expect(geo.distanceMeters, closeTo(179886.72, 1));
      expect((sph - geo.distanceMeters) / geo.distanceMeters, lessThan(0.005));
    });

    test('سمت كروي وربعي ومستوٍ', () {
      expect(
        initialBearingDeg(const LatLon(0, 0), const LatLon(1, 0)),
        closeTo(0, 1e-9),
      );
      expect(
        initialBearingDeg(const LatLon(0, 0), const LatLon(0, 1)),
        closeTo(90, 1e-9),
      );
      expect(quadrantBearing(45), contains('N'));
      expect(quadrantBearing(225), contains('S'));
      expect(quadrantBearing(225), contains('W'));
      expect(planarAzimuthDeg(0, 0, 1, 1), closeTo(45, 1e-9));
      expect(planarDistance(0, 0, 3, 4), 5);
      final fwd = planarForward(100, 200, 90, 50);
      expect(fwd[0], closeTo(150, 1e-9));
      expect(fwd[1], closeTo(200, 1e-9));
    });
  });

  group('DMS', () {
    test('ترحيل التقريب لا ينتج 60 ثانية ولا صفرًا سالبًا', () {
      final p = ddToDmsParts(29.99999999);
      expect(p.d, 30);
      expect(p.m, 0);
      expect(p.s, closeTo(0, 1e-9));
      expect(formatDms(-0.0000001), startsWith('0°'));
      expect(formatLatDms(-29.5), endsWith('S'));
      expect(formatLonDms(-31.25), endsWith('W'));
    });

    test('ذهاب وعودة وإشارة -0', () {
      expect(dmsToDd(29, 3, 57.96), closeTo(29.0661, 1e-9));
      expect(dmsToDd(-0.0, 30, 0), closeTo(-0.5, 1e-12));
      final p = ddToDmsParts(-31.0994);
      expect(p.negative, isTrue);
      expect(-dmsToDd(p.d.toDouble(), p.m.toDouble(), p.s),
          closeTo(-31.0994, 1e-6));
    });
  });

  group('مضلع وفدان', () {
    test('مربع ومثلث وأقل من 3 نقاط', () {
      final sq = polygonStats([
        [0, 0],
        [100, 0],
        [100, 100],
        [0, 100],
      ]);
      expect(sq.area, 10000);
      expect(sq.perimeter, 400);
      expect(
        polygonStats([
          [0, 0],
          [10, 0],
        ]).perimeter,
        0,
      );
      expect(polygonStats(const []).area, 0);
    });

    test('تقاطع ذاتي (فراشة) يُكتشف والمربع لا', () {
      expect(
        polygonSelfIntersects([
          [0, 0],
          [10, 10],
          [10, 0],
          [0, 10],
        ]),
        isTrue,
      );
      expect(
        polygonSelfIntersects([
          [0, 0],
          [10, 0],
          [10, 10],
          [0, 10],
        ]),
        isFalse,
      );
    });

    test('فدان كامل وترحيل السهم', () {
      final one = feddanBreakdown(feddanM2);
      expect((one.feddan, one.qirat), (1, 0));
      expect(one.sahm, closeTo(0, 0.01));
      final carry = feddanBreakdown(feddanM2 - 0.001);
      expect(carry.feddan, 1);
      expect(carry.qirat, 0);
    });
  });

  group('مقياس وميزانية وإدخال', () {
    test('مقياس رسم ذهاب وعودة ومساحة بالمربع', () {
      expect(mapCmToGroundM(2.5, 1000), 25);
      expect(groundMToMapCm(25, 1000), 2.5);
      expect(mapAreaCm2ToGroundM2(1, 1000), 100);
    });

    test('ميزانية HI مع نقطة تحويل وخطأ إغلاق حقيقي', () {
      final r = computeLeveling(
        bmRl: 100,
        rows: const [
          LevelRowInput(bs: 1.5),
          LevelRowInput(fs: 1.0, bs: 2.0), // RL=100.5 ثم HI=102.5
          LevelRowInput(fs: 0.5), // RL=102.0
        ],
        closingRl: 101.98,
      );
      expect(r.levels, [100, 100.5, 102.0]);
      expect(r.misclosure, closeTo(0.02, 1e-9));
      expect(r.arithmeticDiff, closeTo(0, 1e-9));
      expect(r.hasIncompleteRows, isFalse);
    });

    test('صف ناقص يُعلَّم ولا يخفيه التحقق الحسابي', () {
      final r = computeLeveling(
        bmRl: 100,
        rows: const [
          LevelRowInput(bs: 1.5),
          LevelRowInput(bs: 2.0), // بلا FS
          LevelRowInput(fs: 0.5),
        ],
      );
      expect(r.hasIncompleteRows, isTrue);
      expect(r.levels[1], isNull);
    });

    test('parseNum: عربي وفواصل ورفض غير المنتهي', () {
      expect(parseNum('٢٩٫٠٦٦١'), closeTo(29.0661, 1e-9));
      expect(parseNum('315٬081.5'), 315081.5);
      expect(parseNum('29,0661'), closeTo(29.0661, 1e-9));
      expect(parseNum('NaN'), isNull);
      expect(parseNum('Infinity'), isNull);
      expect(parseNum('1e999'), isNull);
      expect(parseNum(''), isNull);
      expect(parseNum('abc'), isNull);
    });
  });

  group('مشاريع GIS وتصدير', () {
    const geo = GisProject(
      id: '1',
      name: 'قطعة <أ> & ب',
      mode: GisPointMode.geographic,
      points: [
        [29.0661, 31.0994],
        [29.067, 31.1003],
        [29.0665, 31.101],
      ],
      createdAtMs: 1700000000000,
    );
    const planar = GisProject(
      id: '2',
      name: 'مستوي',
      mode: GisPointMode.planar,
      points: [
        [315000, 3216800],
        [315100, 3216800],
        [315100, 3216900],
      ],
      createdAtMs: 0,
    );

    test('JSON ذهاب وعودة', () {
      final back = decodeGisProjects(encodeGisProjects([geo, planar]));
      expect(back.length, 2);
      expect(back.first.name, geo.name);
      expect(back.first.points[1], [29.067, 31.1003]);
      expect(back.last.mode, GisPointMode.planar);
    });

    test('JSON تالف يُسقط التالف وحده ولا يرمي', () {
      expect(decodeGisProjects(null), isEmpty);
      expect(decodeGisProjects('ليس json'), isEmpty);
      expect(decodeGisProjects('{"a":1}'), isEmpty);
      final mixed = decodeGisProjects(
        '[{"id":"x","name":"سليم","mode":"planar","points":[[0,0],[1,0],[1,1]],"createdAtMs":5},'
        '{"id":"y","name":"خارج المدى","mode":"geographic","points":[[999,0],[1,0],[1,1]]},'
        '{"id":"z","name":"نقطتان","mode":"planar","points":[[0,0],[1,1]]},'
        '42,{"id":"w","name":"نوع خاطئ","mode":"planar","points":[["أ",0],[1,0],[1,1]]}]',
      );
      expect(mixed.map((p) => p.id), ['x']);
    });

    test('تحليل نص النقاط: فواصل وعربي وإغلاق مكرر وسطر خاطئ', () {
      final (pts, err) = parsePolygonPointsText(
        '29.0661,31.0994\n٢٩٫٠٦٧ ٣١٫١٠٠٣\n29.0665;31.101\n29.0661,31.0994',
      );
      expect(err, isNull);
      expect(pts.length, 3);
      final (_, err2) = parsePolygonPointsText('1 2\nسطر خاطئ هنا\n3 4');
      expect(err2, 2);
    });

    test('CSV نظيف وGPX جغرافي فقط مع هروب XML وإغلاق', () {
      final csv = gisProjectToCsv(geo);
      expect(csv, startsWith('point,lat_deg,lon_deg\n1,29.0661000,31.0994000'));
      expect(gisProjectToCsv(planar), contains('point,easting_m,northing_m'));
      final gpx = gisProjectToGpx(geo)!;
      expect(gpx, contains('version="1.1"'));
      expect(gpx, contains('قطعة &lt;أ&gt; &amp; ب'));
      expect('<trkpt'.allMatches(gpx).length, 4); // 3 + إغلاق
      expect(gisProjectToGpx(planar), isNull);
      expect(gisExportFileName('قطعة/أرض: 1', 'csv'), 'قطعة-أرض-1.csv');
      expect(gisExportFileName('///', 'gpx'), 'thalab-gis.gpx');
    });

    test('قرار النسخة: مشاريع GIS مستثناة من النسخة غير المشفرة', () async {
      expect(isBackupSecretKey(gisProjectsPrefsKey), isTrue);
      SharedPreferences.setMockInitialValues(<String, Object>{
        gisProjectsPrefsKey: encodeGisProjects([geo]),
        'prayer_method_override': 'egyptian',
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(snap.containsKey(gisProjectsPrefsKey), isFalse);
      expect(snap['prayer_method_override'], 'egyptian');
      final applied = await restoreBackupPrefs(prefs, {
        gisProjectsPrefsKey: 'محاولة حقن',
      });
      expect(applied, 0);
    });
  });
}
