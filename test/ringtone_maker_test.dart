import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/music/ringtone_maker.dart';

void main() {
  group('صانع النغمات Mu3 — تحقق التحديد', () {
    test('تحديد صالح، وملف قصير كله صالح كنغمة', () {
      expect(
        validateRingtoneSelection(total: 200, start: 10, end: 40),
        RingtoneProblem.none,
      );
      expect(
        validateRingtoneSelection(total: 20, start: 0, end: 20),
        RingtoneProblem.none,
      );
      expect(
        isWholeFileSelection(total: 20, start: 0, end: 20),
        isTrue,
      );
      expect(
        isWholeFileSelection(total: 200, start: 0, end: 30),
        isFalse,
      );
    });

    test('قصير جدًا/طويل جدًا/خارج الملف/مدة مجهولة كلها صريحة', () {
      expect(
        validateRingtoneSelection(total: 200, start: 10, end: 10.5),
        RingtoneProblem.selectionTooShort,
      );
      expect(
        validateRingtoneSelection(total: 200, start: 0, end: 41),
        RingtoneProblem.selectionTooLong,
      );
      expect(
        validateRingtoneSelection(total: 200, start: 190, end: 210),
        RingtoneProblem.invalidRange,
      );
      expect(
        validateRingtoneSelection(total: 0, start: 0, end: 10),
        RingtoneProblem.invalidTotal,
      );
      expect(
        validateRingtoneSelection(total: double.nan, start: 0, end: 10),
        RingtoneProblem.invalidTotal,
      );
    });

    test('التقييد يحفظ الطول داخل 1..40 وداخل الملف', () {
      expect(clampRingtoneEnd(500, total: 200, start: 10), 50);
      expect(clampRingtoneStart(-5, total: 200, end: 100), 60);
      expect(clampRingtoneStart(99.5, total: 200, end: 100), 99);
      expect(clampRingtoneEnd(10.2, total: 200, start: 10), 11);
    });
  });

  group('صانع النغمات Mu3 — سجل', () {
    RingtoneRecord record(String name, RingtoneOutcome outcome) =>
        RingtoneRecord(
          name: name,
          sourceTitle: 'Song',
          kind: RingtoneKind.alarm,
          startSeconds: 5,
          endSeconds: 25,
          outcome: outcome,
          createdAtMs: 99,
        );

    test('ترميز/فكّ دائري بلا مسارات، والنتيجة الصادقة محفوظة', () {
      final encoded = encodeRingtoneHistory(<RingtoneRecord>[
        record('Wake', RingtoneOutcome.setAsDefault),
        record('Saved', RingtoneOutcome.savedOnly),
      ]);
      expect(encoded, isNot(contains('/storage')));
      final decoded = decodeRingtoneHistory(encoded);
      expect(decoded, hasLength(2));
      expect(decoded.first.outcome, RingtoneOutcome.setAsDefault);
      expect(decoded.last.outcome, RingtoneOutcome.savedOnly);
      expect(decoded.first.lengthSeconds, 20);
    });

    test('فكّ متسامح وإضافة الأحدث أولًا مع سقف', () {
      expect(decodeRingtoneHistory(null), isEmpty);
      expect(decodeRingtoneHistory('junk'), isEmpty);
      expect(decodeRingtoneHistory('[{"n":"x"}]'), isEmpty);
      var history = addRingtoneRecord(
          const <RingtoneRecord>[], record('a', RingtoneOutcome.savedOnly));
      history =
          addRingtoneRecord(history, record('b', RingtoneOutcome.savedOnly));
      expect(history.map((r) => r.name), <String>['b', 'a']);
      final full = List<RingtoneRecord>.generate(
          ringtoneHistoryCap, (i) => record('r$i', RingtoneOutcome.savedOnly));
      final capped =
          addRingtoneRecord(full, record('new', RingtoneOutcome.savedOnly));
      expect(capped, hasLength(ringtoneHistoryCap));
      expect(capped.first.name, 'new');
    });
  });

  test('قرار النسخة: السجل يدخل، والملفات لا تدخل أصلًا', () async {
    expect(isBackupSecretKey(ringtoneHistoryPrefsKey), isFalse);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ringtoneHistoryPrefsKey: encodeRingtoneHistory(const <RingtoneRecord>[]),
    });
    final prefs = await SharedPreferences.getInstance();
    expect(backupSnapshotPrefs(prefs)[ringtoneHistoryPrefsKey], isA<String>());
  });

  test('السجل: صانع النغمات يصل للبحث بالعربية والإنجليزية', () {
    final tool = MoreRegistry.byId('ringtone_maker');
    expect(tool, isNotNull);
    expect(tool!.matches('نغمة'), isTrue);
    expect(tool.matches('ringtone'), isTrue);
    expect(tool.matches('منبه'), isTrue);
  });

  group('صانع النغمات Mu3 — عقد قناة Kotlin', () {
    // لا جهاز هنا: العقد يُحرس نصيًا حتى لا تنكسر أسماء الطرق/
    // الأنواع بين Dart وKotlin بصمت، والتعيين الفعلي تجربة جهاز.
    final mainActivity =
        File('android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt')
            .readAsStringSync();
    final tools = File(
            'android/app/src/main/kotlin/com/au7md/thalab_app/RingtoneTools.kt')
        .readAsStringSync();
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    test('الطرق الثلاث موجودة في القناة', () {
      expect(mainActivity, contains('"canWriteSettings"'));
      expect(mainActivity, contains('"openWriteSettings"'));
      expect(mainActivity, contains('"saveRingtone"'));
    });

    test('التعيين حقيقي: أعلام MediaStore + RingtoneManager + تحقق', () {
      expect(tools, contains('IS_RINGTONE'));
      expect(tools, contains('IS_ALARM'));
      expect(tools, contains('IS_NOTIFICATION'));
      expect(tools, contains('DIRECTORY_RINGTONES'));
      expect(tools, contains('setActualDefaultRingtoneUri'));
      expect(tools, contains('getActualDefaultRingtoneUri'));
      expect(tools, contains('ACTION_MANAGE_WRITE_SETTINGS'));
    });

    test('إذن WRITE_SETTINGS معلن في المانيفست', () {
      expect(manifest, contains('android.permission.WRITE_SETTINGS'));
    });
  });
}
