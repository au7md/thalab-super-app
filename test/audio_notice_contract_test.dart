import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/adhan_sounds.dart';

/// عقد جرد الأصوات في NOTICE.md: 18 مؤذنًا مدمجًا رفعهم المالك
/// واعتمدهم، بلا ترخيص موثّق في المستودع — وأصوات
/// الأجواء غير الموثقة مذكورة بصدق لكل أصل.
void main() {
  const unverified = 'المصدر غير موثّق في المستودع — يحتاج تأكيد أحمد '
      '(source not documented in repo — needs Ahmed confirmation)';

  final notice = File('NOTICE.md').readAsStringSync();
  final pomodoro =
      File('lib/features/more/focus/pomodoro_screen.dart').readAsStringSync();

  test('18 مؤذنًا مدمجًا باعتماد المالك، والهجرة موثقة', () {
    expect(notice, contains('18 تسجيلات أذان مدمجة'));
    expect(notice, contains('13 لأي صلاة و5 أذان فجر'));
    expect(notice, contains('لا ترخيص موثّق في المستودع'));
    expect(notice, contains('تنبيه النظام القياسي'));
    expect(notice, contains('يُهاجَر'));
    expect(notice, contains('لا يُمسّ'));
    expect(notice, isNot(contains('assets/audio/adhan')));
    expect(notice, isNot(contains('copy_adhan_sounds')));
    expect(File('tools/copy_adhan_sounds.sh').existsSync(), isFalse);
  });

  test('لا ملفات صوت محزومة على القرص', () {
    const audioExts = {'.mp3', '.wav', '.ogg', '.m4a', '.aac', '.flac'};
    final assets = Directory('assets');
    final files = assets
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path)
        .where((p) => audioExts.any(p.toLowerCase().endsWith))
        .toList();
    expect(files, isEmpty, reason: 'ملفات صوت محزومة بلا جرد؟ $files');
    expect(Directory('assets/audio').existsSync(), isFalse);
    expect(Directory('adhan_remote').existsSync(), isFalse);
    for (final legacy in AdhanSounds.legacyIds) {
      expect(File('assets/audio/adhan/$legacy.mp3').existsSync(), isFalse,
          reason: legacy);
    }
  });

  test('كل رابط بث أجواء في الكود مذكور في NOTICE', () {
    final urls = RegExp(r'''["'](https?://[^"'\s]+)["']''')
        .allMatches(pomodoro)
        .map((m) => m.group(1)!)
        .toSet();
    expect(urls, hasLength(3), reason: 'روابط أصوات الأجواء في الكود');
    for (final url in urls) {
      expect(notice, contains(url), reason: url);
    }
    // أجواء Pixabay ما زالت غير موثقة لكل أصل على حدة.
    expect(unverified.allMatches(notice).length, greaterThanOrEqualTo(3));
  });

  test('أصوات المستخدم المستوردة مسؤوليته ولا تدخل النسخة الاحتياطية', () {
    expect(notice, contains('أصوات الأذان المستوردة من المستخدم'));
    expect(notice, contains('مسؤولية استخدامه على المستخدم'));
    expect(notice, contains('لا تدخل النسخة الاحتياطية'));
    final arb = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(arb, contains('NOTICE.md'));
    expect(arb, contains('مسؤوليتك وحدك'));
    expect(arb, contains('18 مؤذنًا مدمجًا'));
  });
}
