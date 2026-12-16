import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_data.dart';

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
    // المفضلة قسم في المركز الموحّد؛ قراءتها تُحتسب كأي قسم (كما كانت
    // تُحتسب من تبويب المفضلة في الشاشة القديمة).
    'favorites',
  ];

  /// مفتاح المفضلة كما كتبته الشاشة القديمة: قائمة `text.hashCode` كنصوص.
  /// يبقى كما هو حرفيًا حتى لا تضيع مفضلة محفوظة عند التوحيد.
  static const String favoritesPrefsKey = 'adhkar_favorites';

  /// ترتيب تبويبات الشاشة القديمة لكل قسم، لترحيل تقدّم اليوم فقط.
  /// الأسماء الحسنى (تبويب 7) لم يكن لها عدّاد تقدّم فلا تُرحَّل.
  static const Map<String, int> legacyTabByCategory = {
    'sabah': 0,
    'masaa': 1,
    'salah': 2,
    'nawm': 3,
    'istiqaz': 4,
    'ruqyah': 6,
    'favorites': 8,
  };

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
    // إعادة تعيين صريحة لقسم (doneCount=0) تُنقص الموحّد لمجموع
    // الأقسام الفعلي؛ غيرها لا يُنقص ما سجّلته الشاشة القديمة.
    final unified =
        doneCount == 0 ? total : (total > previous ? total : previous);
    await prefs.setString('adhkar_progress_date', today);
    await prefs.setInt('adhkar_completed_today', unified);
    return unified;
  }

  /// يرحّل تقدّم اليوم من الشاشة القديمة (`adhkar_progress_items` بصيغة
  /// `<تبويب>-<hashCode النص>:<نقرات>`) إلى مفاتيح القارئ الموحّد.
  ///
  /// القارئ تسلسلي: يبدأ من أول ذكر لم يكتمل. لذلك يُرحَّل فقط أطول
  /// بادئة مكتملة بالترتيب من أول القسم — لا ندّعي أن أذكارًا لاحقة
  /// اكتملت خارج الترتيب صارت «مقروءة» في مواضع لم تُقرأ. مجموع اليوم
  /// `adhkar_completed_today` لا يُمسّ هنا، و[recordCategoryDone] لا
  /// يُنقصه في اليوم نفسه، فلا يضيع العدّ الإجمالي. مفاتيح الشاشة
  /// القديمة تبقى كما هي (نسخ احتياطي/رجوع)، والترحيل لا يُنقص قيمة
  /// موحّدة موجودة أبدًا ولا يعمل إلا لتقدّم اليوم نفسه.
  static Future<void> migrateLegacyDailyProgress(
    SharedPreferences prefs, {
    required Map<String, List<DhikrItem>> itemsByCategory,
    DateTime? now,
  }) async {
    final today = dateKey(now ?? DateTime.now());
    if (prefs.getString('adhkar_progress_date') != today) return;
    final saved = prefs.getStringList('adhkar_progress_items') ?? const [];
    if (saved.isEmpty) return;
    final legacy = <String, int>{};
    for (final entry in saved) {
      final sep = entry.lastIndexOf(':');
      if (sep <= 0) continue;
      legacy[entry.substring(0, sep)] =
          int.tryParse(entry.substring(sep + 1)) ?? 0;
    }
    for (final e in itemsByCategory.entries) {
      final tab = legacyTabByCategory[e.key];
      if (tab == null) continue;
      var prefix = 0;
      for (final item in e.value) {
        if ((legacy['$tab-${item.text.hashCode}'] ?? 0) >= item.count) {
          prefix++;
        } else {
          break;
        }
      }
      if (prefix == 0) continue;
      final key = categoryStoreKey(e.key, today);
      if (prefix > (prefs.getInt(key) ?? 0)) {
        await prefs.setInt(key, prefix);
      }
    }
  }
}
