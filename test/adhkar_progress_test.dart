import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';

void main() {
  test('مركز الأذكار بأقسامه فقط بلا مختارات حصن', () {
    final cats = adhkarCategories();
    expect(cats.map((c) => c.key), [
      'sabah',
      'masaa',
      'istiqaz',
      'nawm',
      'salah',
      'asma',
      'ruqyah',
      'safar',
      'manzil',
      'taam',
      'hamm',
      'istighfar',
      'qurani',
    ]);
    expect(AdhkarProgress.categoryKeys, isNot(contains('hisn')));
  });

  test('حفظ القارئ يحتسب في المفتاح الموحّد دون إنقاص القديم', () async {
    SharedPreferences.setMockInitialValues({
      'adhkar_progress_date': '2026-12-12',
      'adhkar_completed_today': 5,
    });
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime(2026, 12, 12, 8);
    var total = await AdhkarProgress.recordCategoryDone(
      prefs,
      categoryKey: 'sabah',
      doneCount: 3,
      now: now,
    );
    expect(total, 5); // لا ينقص ما سجلته الشاشة القديمة
    total = await AdhkarProgress.recordCategoryDone(
      prefs,
      categoryKey: 'masaa',
      doneCount: 4,
      now: now,
    );
    expect(total, 7);
    expect(prefs.getInt('adhkar_completed_today'), 7);
    expect(prefs.getString('adhkar_progress_date'), '2026-12-12');
  });

  test('يوم جديد يبدأ من الصفر', () async {
    SharedPreferences.setMockInitialValues({
      'adhkar_progress_date': '2026-12-11',
      'adhkar_completed_today': 40,
    });
    final prefs = await SharedPreferences.getInstance();
    final total = await AdhkarProgress.recordCategoryDone(
      prefs,
      categoryKey: 'sabah',
      doneCount: 2,
      now: DateTime(2026, 12, 12),
    );
    expect(total, 2);
  });

  test('ترحيل تقدّم الشاشة القديمة: بادئة مكتملة فقط وبلا إنقاص', () async {
    final items = AdhkarRepository.morningAdhkar;
    String entry(int i, int taps) => '0-${items[i].text.hashCode}:$taps';
    SharedPreferences.setMockInitialValues({
      'adhkar_progress_date': '2026-12-12',
      'adhkar_completed_today': 9,
      'adhkar_progress_items': [
        entry(0, items[0].count),
        entry(1, items[1].count),
        entry(2, 0),
        entry(3, items[3].count),
      ],
    });
    final prefs = await SharedPreferences.getInstance();
    await AdhkarProgress.migrateLegacyDailyProgress(
      prefs,
      itemsByCategory: {'sabah': items},
      now: DateTime(2026, 12, 12, 8),
    );
    expect(prefs.getInt('adhkar_v2_sabah_2026-12-12'), 2);
    expect(prefs.getInt('adhkar_completed_today'), 9);
    expect(prefs.getStringList('adhkar_progress_items'), hasLength(4));
    await prefs.setInt('adhkar_v2_sabah_2026-12-12', 5);
    await AdhkarProgress.migrateLegacyDailyProgress(
      prefs,
      itemsByCategory: {'sabah': items},
      now: DateTime(2026, 12, 12, 9),
    );
    expect(prefs.getInt('adhkar_v2_sabah_2026-12-12'), 5);
  });

  test('ترحيل الشاشة القديمة لا يعمل لتقدّم يوم سابق', () async {
    final items = AdhkarRepository.eveningAdhkar;
    SharedPreferences.setMockInitialValues({
      'adhkar_progress_date': '2026-12-11',
      'adhkar_progress_items': [
        '1-${items[0].text.hashCode}:${items[0].count}',
      ],
    });
    final prefs = await SharedPreferences.getInstance();
    await AdhkarProgress.migrateLegacyDailyProgress(
      prefs,
      itemsByCategory: {'masaa': items},
      now: DateTime(2026, 12, 12),
    );
    expect(prefs.getInt('adhkar_v2_masaa_2026-12-12'), isNull);
  });
}
