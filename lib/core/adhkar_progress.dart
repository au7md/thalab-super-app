import 'package:shared_preferences/shared_preferences.dart';

/// توحيد احتساب تقدّم الأذكار اليومي بين كل المداخل.
///
/// قبلها كان قارئ مركز الأذكار يحفظ `adhkar_v2_<قسم>_<تاريخ>` فقط،
/// بينما بانر رفيق وإكمال عادة الأذكار يقرآن `adhkar_completed_today`
/// الذي تكتبه الشاشة القديمة وحدها — فقراءة الورد من مدخل رفيق
/// الرئيسي لا تُحتسب. الآن أي حفظ من القارئ يحدّث المفتاح الموحّد
/// بمجموع أقسام اليوم، دون إنقاص ما سجّلته الشاشة القديمة في اليوم نفسه.
abstract final class AdhkarProgress {
  static const List<String> categoryKeys = [
    'sabah',
    'masaa',
    'istiqaz',
    'nawm',
    'salah',
    'asma',
    'ruqyah',
    'hisn',
  ];

  static String dateKey(DateTime now) => '${now.year}-${now.month}-${now.day}';

  static String categoryStoreKey(String categoryKey, String date) =>
      'adhkar_v2_${categoryKey}_$date';

  /// يسجّل إنجاز قسم ويعيد مجموع أذكار اليوم الموحّد.
  static Future<int> recordCategoryDone(
    SharedPreferences prefs, {
    required String categoryKey,
    required int doneCount,
    DateTime? now,
  }) async {
    final today = dateKey(now ?? DateTime.now());
    await prefs.setInt(categoryStoreKey(categoryKey, today), doneCount);
    var total = 0;
    for (final key in categoryKeys) {
      total += prefs.getInt(categoryStoreKey(key, today)) ?? 0;
    }
    final sameDay = prefs.getString('adhkar_progress_date') == today;
    final previous =
        sameDay ? (prefs.getInt('adhkar_completed_today') ?? 0) : 0;
    final unified = total > previous ? total : previous;
    await prefs.setString('adhkar_progress_date', today);
    await prefs.setInt('adhkar_completed_today', unified);
    return unified;
  }
}
