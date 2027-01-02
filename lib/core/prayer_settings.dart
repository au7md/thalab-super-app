import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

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

  /// مفاتيح خيارات مذهب العصر الثابتة؛ الاسم بلغة الواجهة من
  /// [madhabLabelFor] (مفاتيح asrMadhab* في ARB).
  static const List<String> asrMadhabs = ['shafi', 'hanafi'];

  static String madhabLabelFor(AppLocalizations l10n, String key) =>
      key == 'hanafi' ? l10n.asrMadhabHanafi : l10n.asrMadhabShafi;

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

  /// اسم الصلاة بلغة الواجهة (مفاتيح prayer* في ARB)؛ مصدر واحد
  /// للشاشات والإشعارات والودجات بدل أسماء عربية صلبة مكررة.
  static String labelFor(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => l10n.prayerFajr,
    'sunrise' => l10n.prayerSunrise,
    'dhuhr' => l10n.prayerDhuhr,
    'asr' => l10n.prayerAsr,
    'maghrib' => l10n.prayerMaghrib,
    'isha' => l10n.prayerIsha,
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
    // prayer_method_override مفتاح قديم ما زال يسافر في النسخة
    // الاحتياطية: نسخة منه وحدها كانت تُزرع ميتة ولا تُقرأ أبدًا
    // فتضيع طريقة الحساب المستعادة. يُقرأ احتياطيًا فقط.
    methodOverride =
        prefs.getString('prayer_method') ??
        prefs.getString('prayer_method_override') ??
        '';
    asrMadhab = prefs.getString('prayer_asr_madhab') == 'hanafi'
        ? 'hanafi'
        : 'shafi';
    // نفس نطاق setOffset: قيمة مستعادة خارج ±٣٠ تُحصر عند
    // التحميل لا تُطبَّق كما هي على كل حساب مواقيت.
    fajrOffset = (prefs.getInt('prayer_offset_fajr') ?? 0).clamp(-30, 30);
    sunriseOffset = (prefs.getInt('prayer_offset_sunrise') ?? 0).clamp(-30, 30);
    dhuhrOffset = (prefs.getInt('prayer_offset_dhuhr') ?? 0).clamp(-30, 30);
    asrOffset = (prefs.getInt('prayer_offset_asr') ?? 0).clamp(-30, 30);
    maghribOffset = (prefs.getInt('prayer_offset_maghrib') ?? 0).clamp(-30, 30);
    ishaOffset = (prefs.getInt('prayer_offset_isha') ?? 0).clamp(-30, 30);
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
    await prefs.remove('prayer_method_override');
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

  /// مفاتيح طرق الحساب المتاحة (مفاتيح adhan الثابتة)؛ الاسم بلغة
  /// الواجهة من [methodLabelFor] (مفاتيح method* في ARB).
  static const List<String> methods = [
    '',
    'egyptian',
    'ummalqura',
    'muslimworldleague',
    'karachi',
    'dubai',
    'kuwait',
    'qatar',
    'turkey',
    'northamerica',
  ];

  static String methodLabelFor(AppLocalizations l10n, String key) =>
      switch (key) {
        '' => l10n.methodAuto,
        'egyptian' => l10n.methodEgyptian,
        'ummalqura' => l10n.methodUmmAlQura,
        'muslimworldleague' => l10n.methodMuslimWorldLeague,
        'karachi' => l10n.methodKarachi,
        'dubai' => l10n.methodDubai,
        'kuwait' => l10n.methodKuwait,
        'qatar' => l10n.methodQatar,
        'turkey' => l10n.methodTurkey,
        'northamerica' => l10n.methodNorthAmerica,
        _ => key,
      };
}
