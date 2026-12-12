import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';

void main() {
  test('مركز الأذكار يشمل مختارات الحصن وكل الأقسام', () {
    final cats = adhkarCategories();
    expect(cats.map((c) => c.key),
        containsAll(['sabah', 'masaa', 'hisn', 'ruqyah', 'asma']));
    final hisn = cats.firstWhere((c) => c.key == 'hisn');
    expect(hisn.title, contains('مختارات'));
    expect(hisn.items.length, greaterThan(0));
  });

  test('حفظ القارئ يحتسب في المفتاح الموحّد دون إنقاص القديم', () async {
    SharedPreferences.setMockInitialValues({
      'adhkar_progress_date': '2026-12-12',
      'adhkar_completed_today': 5,
    });
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime(2026, 12, 12, 8);
    var total = await AdhkarProgress.recordCategoryDone(prefs,
        categoryKey: 'sabah', doneCount: 3, now: now);
    expect(total, 5); // لا ينقص ما سجلته الشاشة القديمة
    total = await AdhkarProgress.recordCategoryDone(prefs,
        categoryKey: 'masaa', doneCount: 4, now: now);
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
    final total = await AdhkarProgress.recordCategoryDone(prefs,
        categoryKey: 'sabah', doneCount: 2, now: DateTime(2026, 12, 12));
    expect(total, 2);
  });
}
