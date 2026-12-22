// حجر JSON التالف: نسخة محفوظة على الجهاز قبل أن يكتب أي حفظ
// لاحق فوق الأصل، بلا محتوى في سجل الأخطاء، وبلا خروج في النسخ
// الاحتياطي (المفتاح خارج قائمة سماح backup_prefs).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/core/corrupt_json_quarantine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('النص التالف يُحجر كما هو ويُقرأ للاسترداد اليدوي', () async {
    CorruptJsonQuarantine.preserve(
      where: 'test:notes-decode',
      raw: '[{"text": "مهم"',
    );
    // الحفظ في الخلفية؛ ننتظر دورة حدث واحدة.
    await Future<void>.delayed(Duration.zero);
    expect(
      await CorruptJsonQuarantine.readQuarantined('test:notes-decode'),
      '[{"text": "مهم"',
    );
    expect(
      await CorruptJsonQuarantine.quarantinedWheres(),
      contains('test:notes-decode'),
    );
  });

  test('تكرار القيمة التالفة نفسها لا يكتب نسخًا جديدة', () async {
    CorruptJsonQuarantine.preserve(where: 'test:dedupe', raw: '{bad');
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    final keysBefore = prefs.getKeys().length;
    CorruptJsonQuarantine.preserve(where: 'test:dedupe', raw: '{bad');
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getKeys().length, keysBefore);
    expect(await CorruptJsonQuarantine.readQuarantined('test:dedupe'), '{bad');
  });

  test('مفاتيح الحجر خارج قائمة سماح النسخ الاحتياطي', () {
    final backup = File('lib/core/backup_prefs.dart').readAsStringSync();
    expect(backup, isNot(contains('corrupt_json_backup')));
  });

  test('مواضع بيانات المستخدم المؤكدة موصولة بالحجر', () {
    const wired = <String>[
      'lib/features/music/playlist_logic.dart',
      'lib/core/study_habits_logic.dart',
      'lib/core/location_places.dart',
      'lib/features/more/quick_notes_screen.dart',
      'lib/features/media/gallery_trash.dart',
      'lib/features/media/gallery_organize.dart',
      'lib/features/more/focus/focus_stats.dart',
      'lib/core/adhkar_progress.dart',
      'lib/features/rafiq/rafiqi_screen.dart',
      'lib/home_widgets/widget_snapshot_service.dart',
      'lib/main.dart',
    ];
    for (final path in wired) {
      expect(
        File(path).readAsStringSync(),
        contains('CorruptJsonQuarantine.preserve'),
        reason: path,
      );
    }
    // نص خزنة مفكوك لا يُنسخ أبدًا خارج مغلّفه.
    expect(
      File('lib/core/vault2_models.dart').readAsStringSync(),
      isNot(contains('CorruptJsonQuarantine')),
    );
  });
}
