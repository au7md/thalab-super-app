/// تنظيم المستخدم الشخصي لأدوات «المزيد»: المفضلة (تثبيت صريح بنجمة أو
/// ضغط مطوّل) والأدوات الأخيرة (آخر ما فُتح فعلًا).
///
/// منطق نقي بلا Flutter ولا تخزين: [ThalabHubService] يقرأ ويكتب
/// SharedPreferences، وهنا فقط قواعد القوائم — حتى تُختبر وحدها.
///
/// المفاتيح هي نفسها المستخدمة قبل هذه الوحدة (`thalab_fav_tools` و
/// `thalab_recent_tools`) فلا ترحيل ولا فقد لبيانات مستخدم حالي.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر في more_favorites_test):
/// - المفضلة تدخل النسخة: تنظيم اختاره المستخدم صراحةً ويتوقع
///   استرجاعه على جهاز جديد، مثل علامات المصحف. تُصدَّر أصلًا في حقل
///   `favoriteTools` وفي لقطة الإعدادات.
/// - الأخيرة لا تدخل: سجل استعمال عابر (معرّفات أدوات فقط، بلا محتوى
///   ولا أوقات) يكشف عادات الاستعمال في ملف نصي غير مشفّر قابل
///   للمشاركة، ولا قيمة لاسترجاعه. مستثناة صراحةً في backup_prefs
///   (تصديرًا واستيرادًا، فنسخة قديمة لا تكتب فوق أخيرة الجهاز الحالي).
abstract final class ToolOrganization {
  /// مفتاح المفضلة في SharedPreferences (قائمة معرّفات بترتيب التثبيت).
  static const String favoritesKey = 'thalab_fav_tools';

  /// مفتاح الأدوات الأخيرة في SharedPreferences (الأحدث أولًا).
  static const String recentsKey = 'thalab_recent_tools';

  /// سقف الأخيرة: قسم وصول سريع لا سجل كامل، فلا يكبر بلا حد.
  static const int recentsCap = 6;

  /// معرّفات قديمة أُعيدت تسميتها (خزنتان صارتا خزنة واحدة).
  static const Map<String, String> _renamed = <String, String>{
    'vault2': 'vault',
  };

  /// تنظيف قائمة معرّفات مخزّنة أو مستوردة: ترحيل الأسماء القديمة،
  /// إسقاط الفارغ، وبلا تكرار مع الحفاظ على أول ظهور (هو ترتيب
  /// التثبيت للمفضلة وحداثة الاستعمال للأخيرة).
  ///
  /// المعرّفات غير المعروفة حاليًا تُحفظ كما هي ولا تُحذف: قد تكون
  /// لأداة من إصدار أحدث، وحذفها عند قراءة إصدار أقدم فقد صامت.
  /// العرض وحده يتجاهل ما لا يجده في السجل.
  static List<String> normalize(Iterable<String> ids, {int? cap}) {
    final out = <String>[];
    for (final raw in ids) {
      final id = _renamed[raw.trim()] ?? raw.trim();
      if (id.isEmpty || out.contains(id)) continue;
      out.add(id);
      if (cap != null && out.length >= cap) break;
    }
    return out;
  }

  static List<String> normalizeFavorites(Iterable<String> ids) =>
      normalize(ids);

  static List<String> normalizeRecents(Iterable<String> ids) =>
      normalize(ids, cap: recentsCap);

  static bool isFavorite(Iterable<String> favorites, String id) =>
      normalizeFavorites(favorites).contains(_renamed[id] ?? id);

  /// تثبيت/إلغاء تثبيت: الجديد يُضاف آخر القائمة (ترتيب التثبيت هو
  /// ترتيب العرض، فلا تقفز المفضلة القديمة كل مرة)، والموجود يُزال.
  static List<String> toggleFavorite(Iterable<String> favorites, String id) {
    final out = normalizeFavorites(favorites);
    final mapped = _renamed[id.trim()] ?? id.trim();
    if (mapped.isEmpty) return out;
    if (!out.remove(mapped)) out.add(mapped);
    return out;
  }

  /// تسجيل استعمال: الأداة تصعد للأول بلا تكرار، والأقدم يسقط بعد
  /// [recentsCap]. إعادة فتح نفس الأداة لا تصنع نسخًا منها.
  static List<String> registerRecent(Iterable<String> recents, String id) {
    final mapped = _renamed[id.trim()] ?? id.trim();
    final out = normalizeRecents(recents)..remove(mapped);
    if (mapped.isEmpty) return out;
    return normalizeRecents(<String>[mapped, ...out]);
  }
}
