import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/fajr_pre_alarm.dart';

import 'support/lib_source.dart';

/// منبّه قبل الفجر: إعدادات/خطة/نسخة احتياطية/عقد Dart↔Kotlin.
/// الأصوات نفسها ملفات fajr_pre_* في res/raw يرفعها مالك
/// التطبيق لاحقًا؛ هنا يُختبَر أن غيابها لا يكسر شيئًا وأن
/// وجودها لاحقًا لا يحتاج تعديل كود (قراءة ديناميكية).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('أسماء موارد fajr_pre_* الصالحة وحدها تُقبل', () {
    expect(FajrPreAlarmSettings.isValidSoundName('fajr_pre_mishary'), isTrue);
    expect(FajrPreAlarmSettings.isValidSoundName('fajr_pre_ahmed_2'), isTrue);
    for (final bad in [
      '',
      'fajr_pre_',
      'fajr_pre_Mishary',
      'fajr_pre_mishary.mp3',
      'fajr_pre_/etc/passwd',
      'mishary_alafasy',
      'fajr_mishary',
      'fajr_pre_2mishary',
    ]) {
      expect(FajrPreAlarmSettings.isValidSoundName(bad), isFalse, reason: bad);
    }
    expect(
      FajrPreAlarmSettings.displayName('fajr_pre_mishary_alafasy'),
      'Mishary Alafasy',
    );
  });

  test('الحفظ والتحميل فعليان والقيم خارج النطاق تُحصر', () async {
    SharedPreferences.setMockInitialValues({
      'fajr_pre_enabled': true,
      'fajr_pre_sound': 'fajr_pre_mishary',
      'fajr_pre_minutes': 999,
      'fajr_pre_repeat': 9,
      'fajr_pre_volume_pct': -5,
      'fajr_pre_vibrate': false,
      'fajr_pre_respect_silent': false,
    });
    final prefs = await SharedPreferences.getInstance();
    final loaded = FajrPreAlarmSettings.load(prefs);
    expect(loaded.enabled, isTrue);
    expect(loaded.sound, 'fajr_pre_mishary');
    expect(loaded.minutesBefore, FajrPreAlarmSettings.maxMinutes);
    expect(loaded.repeatCount, FajrPreAlarmSettings.maxRepeat);
    expect(loaded.volumePct, 0);
    expect(loaded.vibrate, isFalse);
    expect(loaded.respectSilent, isFalse);
    expect(loaded.isSchedulable, isTrue);

    await const FajrPreAlarmSettings(
      enabled: true,
      sound: 'fajr_pre_ahmed',
      minutesBefore: 45,
      repeatCount: 3,
      volumePct: 70,
    ).save(prefs);
    final again = FajrPreAlarmSettings.load(prefs);
    expect(again.sound, 'fajr_pre_ahmed');
    expect(again.minutesBefore, 45);
    expect(again.repeatCount, 3);
    expect(again.volumePct, 70);

    // اسم صوت تالف محفوظ لا يصل للجدولة؛ يرجع للافتراضي.
    SharedPreferences.setMockInitialValues({
      'fajr_pre_enabled': true,
      'fajr_pre_sound': '../secret',
    });
    final prefs2 = await SharedPreferences.getInstance();
    expect(
      FajrPreAlarmSettings.load(prefs2).sound,
      FajrPreAlarmSettings.defaultSound,
    );
  });

  test('الكتالوج والافتراضي الله يناديك سحيرًا أولًا', () {
    expect(FajrPreAlarmSettings.catalog.map((e) => e.resourceName), [
      'fajr_pre_allah_yunadik_suhiran',
      'fajr_pre_ajybwa_daei_allah',
      'fajr_pre_alsalat_khayr_min_alnawm',
    ]);
    expect(
      FajrPreAlarmSettings.defaultSound,
      FajrPreAlarmSettings.catalog.first.resourceName,
    );
    expect(
      const FajrPreAlarmSettings().sound,
      FajrPreAlarmSettings.defaultSound,
    );
    expect(
      const FajrPreAlarmSettings().enabled,
      isTrue,
      reason: 'مفعّل افتراضيًا قبل الفجر بـ15 دقيقة بقرار أحمد',
    );
    expect(const FajrPreAlarmSettings().minutesBefore, 15);
    expect(
      FajrPreAlarmSettings.displayNameFor(
        'fajr_pre_ajybwa_daei_allah',
        arabic: true,
      ),
      'أجيبوا داعي الله',
    );
    expect(
      FajrPreAlarmSettings.displayNameFor(
        'fajr_pre_allah_yunadik_suhiran',
        arabic: true,
      ),
      'الله يناديك سحيرًا',
    );
    expect(
      FajrPreAlarmSettings.displayNameFor(
        'fajr_pre_alsalat_khayr_min_alnawm',
        arabic: true,
      ),
      'الصلاة خير من النوم',
    );
    expect(
      FajrPreAlarmSettings.displayNameFor(
        'fajr_pre_alsalat_khayr_min_alnawm',
        arabic: false,
      ),
      'As-Salatu Khayrun Minan-Nawm',
    );
    // ملف مستقبلي خارج الكتالوج يظهر باسم مشتق وبعد المعروف.
    final sorted = [
      'fajr_pre_zzz_future',
      'fajr_pre_alsalat_khayr_min_alnawm',
      'fajr_pre_ajybwa_daei_allah',
    ]..sort(FajrPreAlarmSettings.compareForDisplay);
    expect(sorted.first, 'fajr_pre_ajybwa_daei_allah');
    expect(sorted.last, 'fajr_pre_zzz_future');
    // الملفات الثلاثة مدمجة فعلًا في res/raw (رفعها أحمد في
    // فرع chore/fajr-pre-sounds ودُمجت ببادئة fajr_pre_).
    // أحجام دقيقة مثبّتة: محتوى «أجيبوا» و«يناديك» كانا منعكسين
    // مقابل اسميهما (حكم هاتف أحمد على التجريبي 61) فبُدّل اسما
    // الملفين؛ أي انعكاس راجع يكسر هذا الاختبار فورًا.
    const expectedSizes = {
      'fajr_pre_ajybwa_daei_allah': 798461,
      'fajr_pre_allah_yunadik_suhiran': 403793,
      'fajr_pre_alsalat_khayr_min_alnawm': 526673,
    };
    for (final e in FajrPreAlarmSettings.catalog) {
      final f = File('android/app/src/main/res/raw/${e.resourceName}.mp3');
      expect(f.existsSync(), isTrue, reason: e.resourceName);
      expect(
        f.lengthSync(),
        expectedSizes[e.resourceName],
        reason: e.resourceName,
      );
    }
  });

  test('الخطة: بلا تفعيل أو بلا صوت فارغة، وبصوت قبل الفجر بدقائقه', () {
    final now = DateTime(2026, 12, 18, 3);
    final fajrs = [
      DateTime(2026, 12, 18, 5, 10),
      DateTime(2026, 12, 19, 5, 11),
    ];
    expect(
      fajrPreAlarmPlan(
        fajrTimes: fajrs,
        settings: const FajrPreAlarmSettings(
          enabled: false,
          sound: 'fajr_pre_x',
        ),
        now: now,
      ),
      isEmpty,
      reason: 'متوقف',
    );
    expect(
      fajrPreAlarmPlan(
        fajrTimes: fajrs,
        settings: const FajrPreAlarmSettings(enabled: true, sound: ''),
        now: now,
      ),
      isEmpty,
      reason: 'مفعّل بلا صوت مختار صراحة لا منبّه وهمي',
    );
    expect(
      fajrPreAlarmPlan(
        fajrTimes: fajrs,
        settings: const FajrPreAlarmSettings(
          enabled: true,
          sound: 'fajr_pre_x',
          minutesBefore: 30,
        ),
        now: now,
      ),
      [DateTime(2026, 12, 18, 4, 40), DateTime(2026, 12, 19, 4, 41)],
    );
    // موعد مضى لا يُجدوَل.
    expect(
      fajrPreAlarmPlan(
        fajrTimes: fajrs,
        settings: const FajrPreAlarmSettings(
          enabled: true,
          sound: 'fajr_pre_x',
          minutesBefore: 30,
        ),
        now: DateTime(2026, 12, 18, 4, 50),
      ),
      [DateTime(2026, 12, 19, 4, 41)],
    );
  });

  test('إعدادات قبل الفجر تسافر في النسخة الاحتياطية محصورة ومنقّاة', () {
    for (final key in [
      'fajr_pre_enabled',
      'fajr_pre_sound',
      'fajr_pre_minutes',
      'fajr_pre_repeat',
      'fajr_pre_volume_pct',
      'fajr_pre_vibrate',
      'fajr_pre_respect_silent',
    ]) {
      expect(isBackupAllowedKey(key), isTrue, reason: key);
    }
    final plan = planRestoreBackupPrefs({
      'fajr_pre_enabled': true,
      'fajr_pre_sound': 'fajr_pre_mishary',
      'fajr_pre_minutes': 500,
      'fajr_pre_repeat': 0,
      'fajr_pre_volume_pct': 250,
    });
    expect(plan['fajr_pre_sound'], 'fajr_pre_mishary');
    expect(plan['fajr_pre_minutes'], FajrPreAlarmSettings.maxMinutes);
    expect(plan['fajr_pre_repeat'], FajrPreAlarmSettings.minRepeat);
    expect(plan['fajr_pre_volume_pct'], 100);
    // مسار جهاز متنكّر كصوت يُصفَّر لا يُزرع.
    expect(
      planRestoreBackupPrefs({
        'fajr_pre_sound': '/sdcard/secret.mp3',
      })['fajr_pre_sound'],
      '',
    );
  });

  test('عقد Dart↔Kotlin: قائمة ديناميكية وتكرار ومستوى وزر إيقاف', () {
    final service = libSource('lib/core/rafiq_notifications_service.dart');
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
    ).readAsStringSync();
    final hub = File('lib/features/rafiq/notifications_hub_prayer_sheet.dart')
        .readAsStringSync();

    expect(service, contains("'listFajrPreSounds'"));
    expect(kotlin, contains('"listFajrPreSounds" ->'));
    expect(kotlin, contains('FAJR_PRE_PATTERN'));
    expect(
      kotlin,
      contains(r'R\$raw'),
      reason: 'قراءة موارد raw ديناميكيًا لا قائمة ثابتة',
    );
    for (final key in ['repeatCount', 'volumePct', 'stopLabel']) {
      expect(service, contains("'$key':"), reason: 'Dart يرسل $key');
      expect(kotlin, contains('m["$key"]'), reason: 'Kotlin يقرأ $key');
    }
    expect(service, contains("'prayerKey': 'fajr_pre'"));
    expect(kotlin, contains('repeatRemaining'));
    // واجهة التحرير: حالة فارغة صادقة، ولا سطر «مدمج» تحت مؤذن.
    expect(hub, contains('notifFajrPreEmpty'));
    expect(hub, contains("ValueKey('fajr_pre_advanced_options')"));
    expect(hub, contains('fajr_pre_advanced_options'));
    expect(hub, isNot(contains('ExpansionTile(')));
    expect(hub, isNot(contains('notifBundledNote')));
    expect(service, isNot(contains('notifBundledNote')));
    for (final arb in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
      expect(
        File(arb).readAsStringSync(),
        isNot(contains('notifBundledNote')),
        reason: arb,
      );
    }
  });
}
