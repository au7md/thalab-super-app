import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/adhan_sounds.dart';

/// عقد جرد الأصوات في NOTICE.md: 14 مؤذنًا مدمجًا رفعهم المالك
/// واعتمدهم، بلا ترخيص موثّق في المستودع. أصوات التركيز
/// والأجواء حُذفت نهائيًا فلا روابط بث ولا ذكر لها.
void main() {
  final notice = File('NOTICE.md').readAsStringSync();
  final pomodoro = File('lib/features/more/focus/pomodoro_screen.dart')
      .readAsStringSync();

  test('14 مؤذنًا مدمجًا باعتماد المالك، والهجرة موثقة', () {
    expect(notice, contains('17 ملف صوت مدمجًا (14 أذان + 3 منبّه قبل الفجر)'));
    expect(notice, contains('12 لأي صلاة و2 أذان فجر'));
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
    // الجرد الكامل: نقرة سبحة مولّدة داخل المشروع فقط، لا أصوات
    // أذان ولا أجواء محزومة في assets.
    expect(files, [
      'assets/audio/tasbih_click.wav',
    ], reason: 'ملفات صوت محزومة بلا جرد؟ $files');
    expect(Directory('assets/audio/adhan').existsSync(), isFalse);
    expect(Directory('adhan_remote').existsSync(), isFalse);
    for (final legacy in AdhanSounds.legacyIds) {
      expect(
        File('assets/audio/adhan/$legacy.mp3').existsSync(),
        isFalse,
        reason: legacy,
      );
    }
  });

  test('أصوات التركيز محذوفة: لا روابط بث ولا ذكر أجواء', () {
    final urls = RegExp(r'''["'](https?://[^"'\s]+)["']''')
        .allMatches(pomodoro)
        .map((m) => m.group(1)!)
        .toSet();
    expect(urls, isEmpty, reason: 'روابط بث باقية في مؤقّت التركيز');
    expect(notice.toLowerCase(), isNot(contains('pixabay')));
    final arb = libSource('lib/l10n/app_ar.arb');
    expect(arb, isNot(contains('licensesAmbience')));
  });

  test('أصوات المستخدم المستوردة مسؤوليته ولا تدخل النسخة الاحتياطية', () {
    expect(notice, contains('أصوات الأذان المستوردة من المستخدم'));
    expect(notice, contains('مسؤولية استخدامه على المستخدم'));
    expect(notice, contains('لا تدخل النسخة الاحتياطية'));
    final arb = libSource('lib/l10n/app_ar.arb');
    expect(arb, contains('NOTICE.md'));
    expect(arb, contains('مسؤوليتك وحدك'));
    expect(arb, contains('17 صوتًا مدمجًا'));
  });
}
