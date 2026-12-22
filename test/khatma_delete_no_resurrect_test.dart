// حذف الختمة الوحيدة لا يُحييها: الحفظ بقائمة فارغة كان يصفّر
// المفاتيح القديمة بدل مسحها، فوجودها (ولو فارغة/صفرًا) جعل
// loadKhatmas يعتبرها ختمة قديمة ويعيد إنشاء المحذوفة.
// _MushafStore خاص بجزء من مكتبة المصحف، فهذا اختبار عقد نصي
// على نفس أسلوب verse_toolbar_test، لا اختبار سلوك واجهة.
import 'package:flutter_test/flutter_test.dart';

import './support/lib_source.dart';

void main() {
  final src = libSource('lib/features/rafiq/quran_mushaf_data.dart');

  test('حفظ قائمة ختمات فارغة يمسح المفاتيح القديمة لا يصفّرها', () {
    final emptySave = src.substring(
      src.indexOf('if (sorted.isEmpty)'),
      src.indexOf('await prefs.setString(', src.indexOf('if (sorted.isEmpty)')),
    );
    for (final key in [
      '_kKhatmaPlansKey',
      "'khatmah_goal_days'",
      "'quran_completed_pages'",
      "'khatmah_pages_read'",
      "'quran_is_khatmah_entry'",
    ]) {
      expect(emptySave, contains('prefs.remove($key)'), reason: key);
    }
    // التصفير هو أصل العطل: مفتاح موجود بقيمة فارغة/صفر يبدو
    // ختمة قديمة عند القراءة التالية.
    expect(emptySave, isNot(contains('setStringList')));
    expect(emptySave, isNot(contains('setInt')));
    expect(emptySave, isNot(contains('setBool')));
  });

  test('قائمة خطط فارغة صريحة لا تسقط للختمة القديمة', () {
    final load = src.substring(
      src.indexOf('static Future<List<_KhatmaPlan>> loadKhatmas'),
      src.indexOf('static Future<void> saveKhatmas'),
    );
    final explicitEmpty = load.indexOf('return const [];');
    final legacyFallback = load.indexOf('final hasLegacy =');
    expect(explicitEmpty, isNonNegative);
    expect(legacyFallback, isNonNegative);
    expect(explicitEmpty, lessThan(legacyFallback));
  });
}
