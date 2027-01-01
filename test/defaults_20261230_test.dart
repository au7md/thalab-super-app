import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/fajr_pre_alarm.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/l10n/app_localizations_ar.dart';
import 'package:thalab_app/l10n/app_localizations_en.dart';

void main() {
  test('افتراضيات أحمد 2026-12-30 بلا ميكروفون في البداية', () {
    final onboarding = File(
      'lib/features/onboarding/onboarding_permissions.dart',
    ).readAsStringSync();
    expect(onboarding, isNot(contains('Icons.mic_rounded')));
    expect(onboarding, isNot(contains('onboardingTourMic')));

    for (final path in [
      'lib/core/rafiq_notifications_sync.dart',
      'lib/features/rafiq/notifications_hub_load.dart',
      'lib/features/rafiq/prayer_times_location.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, contains("? 15 : 0"), reason: path);
      expect(source, isNot(contains('? 20 : 15')), reason: path);
    }

    final sync = File('lib/core/rafiq_notifications_sync.dart')
        .readAsStringSync();
    final load = File('lib/features/rafiq/notifications_hub_load.dart')
        .readAsStringSync();
    for (final source in [sync, load]) {
      expect(source, contains("getBool('notif_daily_dhikr') ?? false"));
      expect(source, isNot(contains("getBool('notif_rafiqi_daily')")));
    }
    expect(sync, contains("prefs.remove('notif_rafiqi_daily')"));
  });
  appearanceAndAlarmContracts();
  defaultsBehaviorContracts();
}

void appearanceAndAlarmContracts() {
  test('حجم الخط عادي صريح في النص والمظهر بلون الثيم ونقط المنبه للفارغ', () {
    final appearance = File(
      'lib/features/more/system/app_settings_appearance_part.dart',
    ).readAsStringSync();
    final screen = File('lib/features/more/system/app_settings_screen.dart')
        .readAsStringSync();
    final alarm = File('lib/features/more/alarm/alarm_design.dart')
        .readAsStringSync();
    // أمر أحمد 2027-01-01: «عادي» زر صريح بين أصغر وأكبر
    // يرجّع الافتراضي ١٫٠، لا إلغاء ضمني بإعادة دوس المختار.
    expect(appearance, contains('settingsTextSizeNormal'));
    expect(appearance, contains('setTextScale(normal)'));
    expect(appearance, isNot(contains('currentScale == smaller ? 1.0')));
    expect(appearance, isNot(contains('currentScale == larger ? 1.0')));
    expect(screen, contains('ThemeController.instance.accent.value.primary'));
    expect(alarm, contains('value == null || value!.trim().isEmpty'));
    final profile = File('lib/features/more/system/profile_and_settings.dart')
        .readAsStringSync();
    expect(profile, contains('null => now'));
    expect(profile, contains('final saved => saved'));
    expect(profile, isNot(contains('now.year - 20')));
  });
}

void defaultsBehaviorContracts() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تثبيت جديد: افتراضيات 2026-12-30 كاملة', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // الفجر إسلام صبحي وباقي الصلوات ناصر القطامي.
    expect(AdhanSounds.defaultMuezzinFor('fajr'), 'catalog_fajr_islam_sobhi');
    for (final key in ['dhuhr', 'asr', 'maghrib', 'isha']) {
      expect(
        AdhanSounds.defaultMuezzinFor(key),
        'catalog_nasser_qatami',
        reason: key,
      );
      expect(prefs.containsKey('prayer_muezzin_$key'), isFalse);
    }
    // منبّه قبل الفجر مفعّل قبل 15 بصوت «الله يناديك سحيرًا».
    final fajrPre = FajrPreAlarmSettings.load(prefs);
    expect(fajrPre.enabled, isTrue);
    expect(fajrPre.minutesBefore, 15);
    expect(fajrPre.sound, 'fajr_pre_allah_yunadik_suhiran');
    // ألوان المظهر خمس سمات بالضبط، ودرجات الخط أصغر/عادي/أكبر.
    expect(ThalabAccentPreset.values, hasLength(5));
    expect(ThemeController.textScaleChoices, [0.85, 1.0, 1.15]);
    // الإشعارات بلا اسم: لا «يا صديقي» ولا فراغ معلّق.
    final ar = AppLocalizationsAr();
    final en = AppLocalizationsEn();
    expect(ar.notifEveningTitle(''), 'أذكار المساء');
    expect(ar.notifEveningTitle(' يا أحمد'), 'أذكار المساء يا أحمد');
    expect(ar.notifTestAdhanBody(''), startsWith('أهلاً،'));
    expect(en.notifEveningTitle(''), 'Evening adhkar');
    expect(en.notifEveningTitle(', Ahmed'), 'Evening adhkar, Ahmed');
    expect(en.notifTestAdhanBody(''), startsWith('Hello,'));
    expect(en.notifTestAdhanBody(', Ahmed'), startsWith('Hello, Ahmed,'));
    for (final path in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
      final arb = File(path).readAsStringSync();
      expect(arb, isNot(contains('notifDefaultName')), reason: path);
      expect(arb, isNot(contains('يا صديقي')), reason: path);
    }
  });

  test('تحديث من 1.2.0 باختيارات محفوظة: لا شيء يتغير', () async {
    // اختيارات صريحة من النسخة المنشورة: عفاسي للظهر، تنبيه
    // نظام للعشاء، قبل/بعد مضبوطان، منبّه قبل فجر بصوت آخر
    // و30 دقيقة ومقفول وذكر يومي مفعّل صراحة.
    SharedPreferences.setMockInitialValues({
      'prayer_muezzin_dhuhr': 'catalog_afasy',
      'prayer_muezzin_isha': 'default',
      'prayer_notif_dhuhr_before': 5,
      'prayer_notif_dhuhr_after': 10,
      'prayer_notif_fajr_after': 20,
      'fajr_pre_enabled': false,
      'fajr_pre_sound': 'fajr_pre_ajybwa_daei_allah',
      'fajr_pre_minutes': 30,
      'notif_daily_dhikr': true,
    });
    final prefs = await SharedPreferences.getInstance();
    // هجرة المؤذنين لا تمس اختيارًا جائزًا لفرضه ولا تنبيه النظام.
    expect(await AdhanSounds.migrateRemovedSelections(), 0);
    expect(prefs.getString('prayer_muezzin_dhuhr'), 'catalog_afasy');
    expect(prefs.getString('prayer_muezzin_isha'), 'default');
    expect(prefs.getInt('prayer_notif_dhuhr_before'), 5);
    expect(prefs.getInt('prayer_notif_dhuhr_after'), 10);
    expect(prefs.getInt('prayer_notif_fajr_after'), 20);
    final fajrPre = FajrPreAlarmSettings.load(prefs);
    expect(fajrPre.enabled, isFalse);
    expect(fajrPre.sound, 'fajr_pre_ajybwa_daei_allah');
    expect(fajrPre.minutesBefore, 30);
    expect(prefs.getBool('notif_daily_dhikr'), isTrue);
  });

  test('تحديث بلا اختيارات: الافتراضيات الجديدة وحدها تسري', () async {
    // مستخدم 1.2.0 لم يفتح التخصيص قط: لا مفاتيح محفوظة،
    // فتسري افتراضيات 2026-12-30 عند أول جدولة/عرض، وتلغي
    // المزامنة أي مجدول قديم (cancelAll) قبل إعادة البناء
    // فلا يبقى رفيقي/ذكر ولا منبّه قبل فجر مكرر من النسخة
    // السابقة. «قبل» الفجر صفر قسرًا فلا يتكرر مع منبّهه.
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('notif_daily_dhikr'), isNull);
    final sync = File('lib/core/rafiq_notifications_sync.dart')
        .readAsStringSync();
    expect(sync, contains('await _plugin.cancelAll();'));
    expect(sync, contains('await _nativeCancelAll();'));
    expect(sync, contains("final beforeMins = key == 'fajr'"));
    expect(
      FajrPreAlarmSettings.load(prefs).sound,
      'fajr_pre_allah_yunadik_suhiran',
    );
  });
}
