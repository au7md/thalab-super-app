import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

/// عقود بوابة ما قبل الإصدار: أصل الثعلب webp، لا توقيع debug
/// صامت، بصمة الشهادة وعدد mp3 مثبّتان في التحقق، صلاحيات
/// workflow مقلّلة، حمولات الإشعار/الويدجت لا يبتلعها حارس
/// الدفع، سقف لصق الاستيراد، حافظة الجيب محروسة، وعدّادات
/// معزولة ومسجل مهدّأ وسقف ذاكرة صور.
void main() {
  String read(String path) => path.contains('prayer_times_screen')
      ? [
              'prayer_times_screen.dart',
              'prayer_times_location.dart',
              'prayer_times_cards.dart',
              'prayer_times_prayer_card.dart',
              'prayer_times_settings_sheet.dart',
              'prayer_times_widget_prefs.dart',
              'prayer_times_nawafil.dart',
            ]
            .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
            .join('\n')
      : path.contains('ramadan_mode_screen')
      ? [
              'ramadan_mode_screen.dart',
              'ramadan_logic.dart',
              'ramadan_gate.dart',
              'ramadan_full.dart',
              'ramadan_crescent.dart',
              'ramadan_day.dart',
              'ramadan_khatma.dart',
              'ramadan_lastten.dart',
              'ramadan_timetable.dart',
            ]
            .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
            .join('\n')
      : path.contains('hijri_events_screen')
      ? [
              'hijri_events_screen.dart',
              'hijri_logic.dart',
              'hijri_settings.dart',
              'hijri_day_details.dart',
              'hijri_events_list.dart',
              'hijri_calendar_tab.dart',
              'hijri_converter.dart',
            ]
            .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
            .join('\n')
      : libSource(path);

  test('أصل الثعلب webp في pubspec والثابت معًا، لا png', () {
    expect(read('pubspec.yaml'), contains('assets/images/fox_icon.webp'));
    expect(read('pubspec.yaml'), isNot(contains('fox_icon.png')));
    final mascot = read('lib/core/fox_mascot.dart');
    expect(mascot, contains("'assets/images/fox_icon.webp'"));
    expect(mascot, isNot(contains('fox_icon.png')));
  });

  test('بناء release بلا key.properties يفشل إلا بعلم صريح', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('allowDebugSignedRelease'));
    expect(gradle, contains('THALAB_ALLOW_DEBUG_SIGNED_RELEASE'));
    expect(gradle, contains('throw GradleException'));
    expect(gradle, contains('assembleRelease'));
    // بوابة R8 في CI تمرّر العلم صراحة، لا تعتمد على صمت.
    expect(
      read('.github/workflows/ci.yml'),
      contains("THALAB_ALLOW_DEBUG_SIGNED_RELEASE: '1'"),
    );
  });

  test('verify_apk يثبّت بصمة الشهادة و18 ملف mp3 بلا انحراف', () {
    final verify = read('tools/verify_apk.sh');
    expect(
      verify,
      contains(
        '8b6384e95ad0857efdaeb84f3dc7cb3522eee22cc5cd5b4f6d058b5f842cba49',
      ),
    );
    // 14 أذان + 3 قبل الفجر + صوت منبّه واحد مدمج (الأربعة
    // الباقية تُنزَّل). الرقم واحد في السكربت والوثائق والواقع:
    // كان السكربت يطلب 20 والـworkflow يقول 17 والملفات 18،
    // فبوابة الإصدار الموقّع كانت ستفشل دائمًا.
    expect(verify, contains('-eq 18'));
    expect(verify, isNot(contains('-eq 20')));
    expect(verify, contains('18 ملف mp3'));
    final release = read('docs/RELEASE.md');
    expect(release, contains('18 ملف mp3'));
    expect(release, isNot(contains('20 ملف mp3')));
    final workflow = read('.github/workflows/release-signed-apk.yml');
    expect(workflow, contains('18 ملف mp3'));
    expect(workflow, isNot(contains('17 ملف mp3')));
    expect(workflow, isNot(contains('20 ملف mp3')));
    final rawMp3 = Directory('android/app/src/main/res/raw')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.mp3'))
        .length;
    expect(rawMp3, 18);
  });

  test('صلاحيات release: البناء قراءة والكتابة للـdraft وحده', () {
    final wf = read('.github/workflows/release-signed-apk.yml');
    final buildAt = wf.indexOf('  build:');
    final draftAt = wf.indexOf('  draft-release:');
    expect(buildAt, greaterThanOrEqualTo(0));
    expect(draftAt, greaterThan(buildAt));
    // أعلى الملف قراءة فقط، والكتابة داخل وظيفة الـdraft فقط.
    expect(wf.substring(0, buildAt), contains('contents: read'));
    expect(wf.substring(0, draftAt), isNot(contains('contents: write')));
    expect(wf.substring(draftAt), contains('contents: write'));
    expect(wf, contains('needs: build'));
    // أسرار التوقيع في وظيفة البناء وحدها.
    expect(wf.substring(draftAt), isNot(contains('KEYSTORE_BASE64')));
  });

  test('حمولات الإشعار/الويدجت مستثناة من حارس 600ms', () {
    final main = read('lib/main.dart');
    expect(main, contains('bool fromPayload = false'));
    expect(main, contains('if (!fromPayload &&'));
    expect(main, contains('_openScreen(screen, fromPayload: true)'));
    expect(main, contains('maximumSizeBytes = 64 << 20'));
  });

  test('لصق الاستيراد له نفس سقف الملف قبل أي فك', () {
    final backup = read('lib/features/more/backup/backup_screen.dart');
    // داخل _restore نفسه: ذكر أسبق في مسار ملف مقيّد الحجم أصلًا.
    final restore = backup.substring(backup.indexOf('Future<void> _restore'));
    final cap = restore.indexOf('raw.length > _maxImportBytes');
    expect(cap, greaterThanOrEqualTo(0));
    expect(cap, lessThan(restore.indexOf('isEncryptedBackupJson(raw)')));
    expect(backup, contains('backupImportTooLarge'));
  });

  test('حافظة الجيب محروسة بـtry/catch نسخًا ومسحًا', () {
    final vault = read('lib/features/more/vault2/vault2_actions_part.dart');
    final copy = vault.substring(vault.indexOf('Future<void> _copySecret'));
    final body = copy.substring(0, copy.indexOf('\n  }'));
    expect('try {'.allMatches(body).length, greaterThanOrEqualTo(2));
    expect(body, contains('Clipboard.setData'));
    expect(body, contains('Clipboard.getData'));
  });

  test('عدّادا المواقيت ورمضان معزولان بنبضة لا setState للشاشة', () {
    final prayer = read('lib/features/rafiq/prayer_times_screen.dart');
    expect(prayer, contains('ValueNotifier<DateTime> _tick'));
    expect(prayer, contains('_tick.value = now'));
    final ramadan = read('lib/features/rafiq/ramadan_mode_screen.dart');
    expect(ramadan, contains('ValueNotifier<DateTime> _tick'));
    expect(ramadan, contains('_tick.value = _now()'));
    // بوابة الانتظار والبطلان والمحطات كلها على النبضة.
    expect(
      'valueListenable: _tick'.allMatches(ramadan).length,
      greaterThanOrEqualTo(4),
    );
  });

  test('المسجل: عداد 50ms مستقل وموجة 90ms لا تحجبانه', () {
    final recorder = read('lib/features/music/voice_recorder_screen.dart');
    expect(recorder, contains('Duration(milliseconds: 50)'));
    expect(recorder, contains('Duration(milliseconds: 90)'));
    expect(recorder, contains('Duration(milliseconds: 500)'));
    expect(recorder, isNot(contains('Duration(milliseconds: 150)')));
  });
}
