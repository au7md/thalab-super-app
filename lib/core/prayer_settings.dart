import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات المستخدم لمواقيت الصلاة: طريقة الحساب، وتعديل ±دقايق لكل صلاة.
///
/// القيم محفوظة في SharedPreferences ومخزّنة في الذاكرة كمان، لأن حساب
/// المواقيت ([prayerParamsFor]) متزامن وبيتنادى من أماكن كتير (الشاشة،
/// الإشعارات، الويدجت) — فتغيير واحد هنا بيسري على كلهم.
class PrayerSettings {
  PrayerSettings._();

  /// '' = تلقائي حسب الموقع (السلوك الأصلي).
  static String methodOverride = '';

  /// مذهب حساب العصر: 'shafi' (الجمهور: شافعي/مالكي/حنبلي — الظل مثل
  /// الشيء) وهو الافتراضي الأصلي، أو 'hanafi' (الحنفي — الظل مثلا الشيء).
  /// مكتبة adhan تسمّي الأول Madhab.shafi والثاني Madhab.hanafi.
  static String asrMadhab = 'shafi';

  static Madhab get madhab =>
      asrMadhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

  /// خيارات مذهب العصر: (مفتاح ثابت، الاسم بالعربي).
  static const List<(String, String)> asrMadhabs = [
    ('shafi', 'الجمهور — مثل الظل (شافعي، مالكي، حنبلي)'),
    ('hanafi', 'الحنفي — مثلا الظل'),
  ];

  /// تعديل بالدقايق لكل صلاة (سالب = قبل، موجب = بعد).
  static int fajrOffset = 0;
  static int sunriseOffset = 0;
  static int dhuhrOffset = 0;
  static int asrOffset = 0;
  static int maghribOffset = 0;
  static int ishaOffset = 0;

  static const List<String> offsetKeys = [
    'fajr',
    'sunrise',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];

  static String labelFor(String key) => switch (key) {
        'fajr' => 'الفجر',
        'sunrise' => 'الشروق',
        'dhuhr' => 'الظهر',
        'asr' => 'العصر',
        'maghrib' => 'المغرب',
        'isha' => 'العشاء',
        _ => key,
      };

  static int offsetFor(String key) => switch (key) {
        'fajr' => fajrOffset,
        'sunrise' => sunriseOffset,
        'dhuhr' => dhuhrOffset,
        'asr' => asrOffset,
        'maghrib' => maghribOffset,
        'isha' => ishaOffset,
        _ => 0,
      };

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    methodOverride = prefs.getString('prayer_method') ?? '';
    asrMadhab =
        prefs.getString('prayer_asr_madhab') == 'hanafi' ? 'hanafi' : 'shafi';
    fajrOffset = prefs.getInt('prayer_offset_fajr') ?? 0;
    sunriseOffset = prefs.getInt('prayer_offset_sunrise') ?? 0;
    dhuhrOffset = prefs.getInt('prayer_offset_dhuhr') ?? 0;
    asrOffset = prefs.getInt('prayer_offset_asr') ?? 0;
    maghribOffset = prefs.getInt('prayer_offset_maghrib') ?? 0;
    ishaOffset = prefs.getInt('prayer_offset_isha') ?? 0;
  }

  static Future<void> setMethod(String method) async {
    methodOverride = method;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_method', method);
  }

  static Future<void> setAsrMadhab(String value) async {
    asrMadhab = value == 'hanafi' ? 'hanafi' : 'shafi';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_asr_madhab', asrMadhab);
  }

  static Future<void> setOffset(String key, int minutes) async {
    final clamped = minutes.clamp(-30, 30);
    switch (key) {
      case 'fajr':
        fajrOffset = clamped;
      case 'sunrise':
        sunriseOffset = clamped;
      case 'dhuhr':
        dhuhrOffset = clamped;
      case 'asr':
        asrOffset = clamped;
      case 'maghrib':
        maghribOffset = clamped;
      case 'isha':
        ishaOffset = clamped;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('prayer_offset_$key', clamped);
  }

  static Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('prayer_method');
    await prefs.remove('prayer_asr_madhab');
    for (final k in offsetKeys) {
      await prefs.remove('prayer_offset_$k');
    }
    methodOverride = '';
    asrMadhab = 'shafi';
    fajrOffset = sunriseOffset = dhuhrOffset = 0;
    asrOffset = maghribOffset = ishaOffset = 0;
  }

  static PrayerAdjustments get adjustments => PrayerAdjustments(
        fajr: fajrOffset,
        sunrise: sunriseOffset,
        dhuhr: dhuhrOffset,
        asr: asrOffset,
        maghrib: maghribOffset,
        isha: ishaOffset,
      );

  static bool get hasCustomisation =>
      methodOverride.isNotEmpty ||
      asrMadhab != 'shafi' ||
      offsetKeys.any((k) => offsetFor(k) != 0);

  /// طرق الحساب المتاحة للمستخدم: (مفتاح adhan، الاسم بالعربي).
  static const List<(String, String)> methods = [
    ('', 'تلقائي حسب الموقع'),
    ('egyptian', 'الهيئة المصرية العامة للمساحة'),
    ('ummalqura', 'أم القرى — مكة المكرمة'),
    ('muslimworldleague', 'رابطة العالم الإسلامي'),
    ('karachi', 'جامعة العلوم الإسلامية — كراتشي'),
    ('dubai', 'دبي'),
    ('kuwait', 'الكويت'),
    ('qatar', 'قطر'),
    ('turkey', 'تركيا'),
    ('northamerica', 'ISNA — أمريكا الشمالية'),
  ];
}
