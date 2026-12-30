import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/location_places.dart';

void main() {
  group('بحث المدن بلا تشكيل/همزات', () {
    test('«الاسكندريه» تجد الإسكندرية و«عمان» تجد عمّان و«مكه» تجد مكة', () {
      expect(cityMatchesQuery('الإسكندرية', 'مصر', 'الاسكندريه'), isTrue);
      expect(cityMatchesQuery('عمّان', 'الأردن', 'عمان'), isTrue);
      expect(cityMatchesQuery('مكة المكرمة', 'السعودية', 'مكه'), isTrue);
      expect(cityMatchesQuery('أسيوط', 'مصر', 'اسيوط'), isTrue);
    });

    test('يبحث بالإنجليزية في الاسم والبلد إن مُرّرا', () {
      expect(
        cityMatchesQuery(
          'القاهرة',
          'مصر',
          'Cairo',
          nameEn: 'Cairo',
          countryEn: 'Egypt',
        ),
        isTrue,
      );
      expect(
        cityMatchesQuery(
          'القاهرة',
          'مصر',
          'egypt',
          nameEn: 'Cairo',
          countryEn: 'Egypt',
        ),
        isTrue,
      );
      expect(
        cityMatchesQuery(
          'القاهرة',
          'مصر',
          'doha',
          nameEn: 'Cairo',
          countryEn: 'Egypt',
        ),
        isFalse,
      );
    });

    test('يبحث داخل القوسين وفي البلد، والفارغ يطابق الكل', () {
      expect(cityMatchesQuery('القليوبية (بنها)', 'مصر', 'بنها'), isTrue);
      expect(cityMatchesQuery('الرياض', 'السعودية', 'السعوديه'), isTrue);
      expect(cityMatchesQuery('القاهرة', 'مصر', '  '), isTrue);
      expect(cityMatchesQuery('القاهرة', 'مصر', 'الرياض'), isFalse);
    });
  });

  group('مصدر الموقع من الوضع القديم', () {
    test('GPS مباشر = gps، أوفلاين/مجهول مع إحداثيات = manual', () {
      expect(
        parseSavedLocMode('GPS مباشر', hasSavedCoords: true),
        LocationSource.gps,
      );
      expect(
        parseSavedLocMode('أوفلاين', hasSavedCoords: true),
        LocationSource.manual,
      );
      expect(
        parseSavedLocMode(null, hasSavedCoords: true),
        LocationSource.manual,
      );
    });

    test('بلا إحداثيات محفوظة = افتراضي مهما كان الوضع', () {
      expect(
        parseSavedLocMode('GPS مباشر', hasSavedCoords: false),
        LocationSource.fallback,
      );
      expect(
        parseSavedLocMode(null, hasSavedCoords: false),
        LocationSource.fallback,
      );
    });
  });

  group('الأماكن المحفوظة', () {
    test('الإحداثيات تُدوَّر لثلاث خانات عند الحفظ', () {
      final place = SavedPlace(label: 'بيتي', lat: 30.04441, lng: 31.23571);
      expect(place.lat, 30.044);
      expect(place.lng, 31.236);
    });

    test('ترميز/فكّ دائري، والمشوّه يُتخطى لا يُسقط الكل', () {
      final places = [
        SavedPlace(label: 'القاهرة، مصر', lat: 30.0444, lng: 31.2357),
        SavedPlace(label: 'نقطة', lat: 21.4225, lng: 39.8262, fromGps: true),
      ];
      final decoded = decodeSavedPlaces(encodeSavedPlaces(places));
      expect(decoded.map((p) => p.label), ['القاهرة، مصر', 'نقطة']);
      expect(decoded.last.fromGps, isTrue);

      expect(decodeSavedPlaces(null), isEmpty);
      expect(decodeSavedPlaces('not json'), isEmpty);
      expect(decodeSavedPlaces('{"a":1}'), isEmpty);
      final mixed = decodeSavedPlaces(
        '[{"label":"سليم","lat":30,"lng":31},{"label":"","lat":30,"lng":31},'
        '{"label":"خارج النطاق","lat":999,"lng":31},42]',
      );
      expect(mixed.map((p) => p.label), ['سليم']);
    });

    test('لا تكرار بنفس الإحداثيات المدوّرة، والسقف يُفرض', () {
      var places = <SavedPlace>[];
      final (one, added1) = addSavedPlace(
        places,
        SavedPlace(label: 'أ', lat: 30.0444, lng: 31.2357),
      );
      places = one;
      final (_, added2) = addSavedPlace(
        places,
        SavedPlace(label: 'ب', lat: 30.04441, lng: 31.23571),
      );
      expect(added1, isTrue);
      expect(added2, isFalse);
      expect(isPlaceSaved(places, 30.0444, 31.2357), isTrue);

      var full = <SavedPlace>[
        for (var i = 0; i < maxSavedPlaces; i++)
          SavedPlace(label: 'مكان $i', lat: 20.0 + i, lng: 30),
      ];
      final (_, addedFull) = addSavedPlace(
        full,
        SavedPlace(label: 'زائد', lat: 10, lng: 10),
      );
      expect(addedFull, isFalse);
      full = decodeSavedPlaces(
        encodeSavedPlaces([
          ...full,
          SavedPlace(label: 'زائد', lat: 10, lng: 10),
        ]),
      );
      expect(full.length, maxSavedPlaces);
    });

    test('النجمة تبدّل حفظًا/إزالة، والامتلاء يرجع null', () {
      final city = SavedPlace(label: 'طنطا', lat: 30.7865, lng: 31.0004);
      final (saved, nowSaved) = toggleSavedPlace(const [], city);
      expect(nowSaved, isTrue);
      final (removed, nowRemoved) = toggleSavedPlace(saved, city);
      expect(nowRemoved, isFalse);
      expect(removed, isEmpty);

      final full = <SavedPlace>[
        for (var i = 0; i < maxSavedPlaces; i++)
          SavedPlace(label: 'مكان $i', lat: 20.0 + i, lng: 30),
      ];
      final (_, refused) = toggleSavedPlace(full, city);
      expect(refused, isNull);
    });

    test('نزع لاحقة الإحداثيات من تسمية GPS', () {
      expect(stripCoordsSuffix('القاهرة، مصر (30.04, 31.24)'), 'القاهرة، مصر');
      expect(stripCoordsSuffix('القاهرة، مصر'), 'القاهرة، مصر');
    });
  });

  group('قرار النسخة الاحتياطية', () {
    test('الأماكن المحفوظة تدخل النسخة، والإحداثيات الدقيقة تُدوَّر', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        savedPlacesKey: encodeSavedPlaces([
          SavedPlace(label: 'القاهرة، مصر', lat: 30.0444, lng: 31.2357),
        ]),
        'saved_lat': 30.04441,
        'saved_lng': 31.23571,
        'saved_loc_mode': 'GPS مباشر',
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(snap[savedPlacesKey], isNotNull);
      expect(snap['saved_lat'], 30.044);
      expect(snap['saved_lng'], 31.236);
    });

    test('استيراد نسخة قديمة بإحداثيات دقيقة يدوّرها أيضًا', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs(<String, dynamic>{
          'saved_lat': 30.04441,
          'saved_lng': 31.23571,
        }),
      );
      expect(prefs.getDouble('saved_lat'), 30.044);
      expect(prefs.getDouble('saved_lng'), 31.236);
    });
  });
}
