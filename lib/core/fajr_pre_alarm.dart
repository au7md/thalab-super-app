import 'package:shared_preferences/shared_preferences.dart';

/// منبّه «قبل الفجر»: صوت يوقظ قبل أذان الفجر بدقائق يختارها
/// المستخدم، من ملفات في `res/raw` بأسماء تبدأ بـ`fajr_pre_`.
/// المقاطع الثلاثة الحالية رفعها أحمد بنفسه (فرع
/// chore/fajr-pre-sounds، مجلد fajr_pre_sounds) ودُمجت هنا
/// ببادئة fajr_pre_؛ الافتراضي للمستخدم «الله يناديك سحيرًا».
/// القائمة تُقرأ ديناميكيًا من موارد الجهاز الأصلية وقت فتح
/// التخصيص، فملف جديد في الريبو يظهر وحده في البناء التالي
/// (باسم مشتق من اسم المورد حتى يُضاف للكتالوج)، وغياب أي
/// ملف يعني قائمة فارغة بحالة صادقة ولا كسر.
///
/// المفاتيح تسافر في النسخة الاحتياطية (backup_prefs.dart):
/// الاختيار اسم مورد لا مسار جهاز، فعلى بناء بلا الملف يبقى
/// الاختيار محفوظًا ويقع التشغيل على نغمة النظام حتى يعود
/// الملف، تمامًا كاختيار صوت مستورد غائب.
class FajrPreAlarmSettings {
  final bool enabled;

  /// اسم مورد raw المختار (`fajr_pre_*`) أو فارغ = لا صوت بعد.
  final String sound;
  final int minutesBefore;
  final int repeatCount;
  final int volumePct;
  final bool vibrate;

  /// احترام وضع الصامت/الاهتزاز (لا صوت حتى يرجع الوضع العادي،
  /// كنظام الأذان)؛ إطفاؤه يعني منبّهًا يرنّ كمنبّهات النظام.
  final bool respectSilent;

  const FajrPreAlarmSettings({
    this.enabled = true,
    // الافتراضي للمستخدم «الله يناديك سحيرًا» مختارًا مسبقًا؛
    // مفعّل افتراضيًا قبل الفجر بـ15 دقيقة (قرار أحمد)؛
    // أي اختيار محفوظ سابق يُحترم كما هو.
    this.sound = defaultSound,
    this.minutesBefore = 15,
    this.repeatCount = 1,
    this.volumePct = 100,
    this.vibrate = true,
    this.respectSilent = true,
  });

  static const String enabledKey = 'fajr_pre_enabled';
  static const String soundKey = 'fajr_pre_sound';
  static const String minutesKey = 'fajr_pre_minutes';
  static const String repeatKey = 'fajr_pre_repeat';
  static const String volumeKey = 'fajr_pre_volume_pct';
  static const String vibrateKey = 'fajr_pre_vibrate';
  static const String respectSilentKey = 'fajr_pre_respect_silent';

  /// الصوت الافتراضي: «الله يناديك سحيرًا».
  static const String defaultSound = 'fajr_pre_allah_yunadik_suhiran';

  /// كتالوج المقاطع المعروفة بأسمائها العربية/الإنجليزية،
  /// الافتراضي أولًا. القائمة المعروضة تأتي من موارد الجهاز
  /// فعلًا؛ الكتالوج للأسماء والترتيب فقط، وملف مستقبلي غير
  /// معروف يظهر بعده باسم مشتق من اسم مورده.
  static const List<FajrPreSound> catalog = [
    FajrPreSound(
      'fajr_pre_allah_yunadik_suhiran',
      'الله يناديك سحيرًا',
      'Allah Yunadik Suhiran',
    ),
    FajrPreSound(
      'fajr_pre_ajybwa_daei_allah',
      'أجيبوا داعي الله',
      "Ajibu Da'i Allah",
    ),
    FajrPreSound(
      'fajr_pre_alsalat_khayr_min_alnawm',
      'الصلاة خير من النوم',
      'As-Salatu Khayrun Minan-Nawm',
    ),
  ];

  static FajrPreSound? catalogEntry(String resourceName) {
    for (final e in catalog) {
      if (e.resourceName == resourceName) return e;
    }
    return null;
  }

  /// ترتيب العرض: الكتالوج بترتيبه (الافتراضي أولًا) ثم أي
  /// ملف مستقبلي أبجديًا.
  static int compareForDisplay(String a, String b) {
    final ia = catalog.indexWhere((e) => e.resourceName == a);
    final ib = catalog.indexWhere((e) => e.resourceName == b);
    if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
    if (ia >= 0) return -1;
    if (ib >= 0) return 1;
    return a.compareTo(b);
  }

  static const int minMinutes = 5;
  static const int maxMinutes = 120;
  static const int minRepeat = 1;
  static const int maxRepeat = 5;

  /// خيارات الدقائق المعروضة (النطاق المحفوظ أوسع: ٥–١٢٠).
  static const List<int> minuteOptions = [5, 10, 15, 20, 30, 45, 60, 90, 120];

  /// هل سيُجدوَل فعلًا؟ مفعَّل وبصوت مختار صالح الاسم. التفعيل
  /// وحده قبل وصول أي ملف لا يصنع منبّهًا بصوت لم يختره أحد.
  bool get isSchedulable => enabled && isValidSoundName(sound);

  FajrPreAlarmSettings copyWith({
    bool? enabled,
    String? sound,
    int? minutesBefore,
    int? repeatCount,
    int? volumePct,
    bool? vibrate,
    bool? respectSilent,
  }) => FajrPreAlarmSettings(
    enabled: enabled ?? this.enabled,
    sound: sound ?? this.sound,
    minutesBefore: (minutesBefore ?? this.minutesBefore).clamp(
      minMinutes,
      maxMinutes,
    ),
    repeatCount: (repeatCount ?? this.repeatCount).clamp(minRepeat, maxRepeat),
    volumePct: (volumePct ?? this.volumePct).clamp(0, 100),
    vibrate: vibrate ?? this.vibrate,
    respectSilent: respectSilent ?? this.respectSilent,
  );

  static FajrPreAlarmSettings load(SharedPreferences prefs) =>
      FajrPreAlarmSettings(
        enabled: prefs.getBool(enabledKey) ?? true,
        sound: () {
          final s = prefs.getString(soundKey) ?? '';
          // غياب اختيار (أو قيمة تالفة من نسخة معدّلة) يرجع
          // للافتراضي «الله يناديك سحيرًا» لا لفراغ.
          return isValidSoundName(s) ? s : defaultSound;
        }(),
        minutesBefore: (prefs.getInt(minutesKey) ?? 15).clamp(
          minMinutes,
          maxMinutes,
        ),
        repeatCount: (prefs.getInt(repeatKey) ?? 1).clamp(minRepeat, maxRepeat),
        volumePct: (prefs.getInt(volumeKey) ?? 100).clamp(0, 100),
        vibrate: prefs.getBool(vibrateKey) ?? true,
        respectSilent: prefs.getBool(respectSilentKey) ?? true,
      );

  Future<void> save(SharedPreferences prefs) async {
    await prefs.setBool(enabledKey, enabled);
    await prefs.setString(soundKey, isValidSoundName(sound) ? sound : '');
    await prefs.setInt(minutesKey, minutesBefore.clamp(minMinutes, maxMinutes));
    await prefs.setInt(repeatKey, repeatCount.clamp(minRepeat, maxRepeat));
    await prefs.setInt(volumeKey, volumePct.clamp(0, 100));
    await prefs.setBool(vibrateKey, vibrate);
    await prefs.setBool(respectSilentKey, respectSilent);
  }

  /// اسم مورد raw صالح لصوت قبل الفجر: بادئة `fajr_pre_` ثم
  /// حروف صغيرة/أرقام/شرطات سفلية (قاعدة أسماء موارد أندرويد).
  /// أي اسم آخر (مسار، امتداد، حروف كبيرة) يُرفض فلا يصل
  /// للنظام الأصلي أصلًا.
  static bool isValidSoundName(String name) =>
      RegExp(r'^fajr_pre_[a-z][a-z0-9_]*$').hasMatch(name);

  /// اسم العرض بلغة الواجهة: من الكتالوج للمقاطع المعروفة،
  /// ومشتق من اسم المورد لملف مستقبلي لم يدخل الكتالوج بعد.
  static String displayNameFor(String resourceName, {required bool arabic}) =>
      catalogEntry(resourceName)?.nameFor(arabic) ?? displayName(resourceName);

  /// اسم عرض مشتق من اسم المورد: `fajr_pre_mishary_alafasy`
  /// تصبح «Mishary Alafasy» (لملفات مستقبلية خارج الكتالوج).
  static String displayName(String resourceName) {
    final tail = resourceName.startsWith('fajr_pre_')
        ? resourceName.substring('fajr_pre_'.length)
        : resourceName;
    final words = tail
        .split('_')
        .where((w) => w.isNotEmpty)
        .map(
          (w) => w.length == 1
              ? w.toUpperCase()
              : '${w[0].toUpperCase()}${w.substring(1)}',
        );
    final out = words.join(' ');
    return out.isEmpty ? resourceName : out;
  }
}

/// مقطع قبل فجر معروف: اسم مورده في raw واسمه بالعربية
/// والإنجليزية كما سمّاه أحمد.
class FajrPreSound {
  final String resourceName;
  final String nameAr;
  final String nameEn;
  const FajrPreSound(this.resourceName, this.nameAr, this.nameEn);
  String nameFor(bool arabic) => arabic ? nameAr : nameEn;
}

/// خطة منبّه قبل الفجر نقية وقابلة للاختبار: لكل فجر قادم
/// موعد = الفجر − الدقائق المختارة، والماضي لا يُجدوَل،
/// وبلا تفعيل/صوت مختار الخطة فارغة.
List<DateTime> fajrPreAlarmPlan({
  required Iterable<DateTime> fajrTimes,
  required FajrPreAlarmSettings settings,
  required DateTime now,
}) {
  if (!settings.isSchedulable) return const [];
  final out = <DateTime>[];
  for (final fajr in fajrTimes) {
    final at = fajr.subtract(Duration(minutes: settings.minutesBefore));
    if (at.isAfter(now)) out.add(at);
  }
  out.sort();
  return out;
}
