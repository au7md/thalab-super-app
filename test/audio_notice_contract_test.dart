import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/adhan_sounds.dart';

/// عقد جرد الأصوات في NOTICE.md: كل تسجيل أذان مدمج لازم يكون
/// مذكورًا في NOTICE بملفه وبصمته وحجمه ورخصته ومصدره، وإلا
/// إضافة صوت جديد تمر بلا توثيق حقوق. الجرد يُشتق من الكتالوج
/// والملفات نفسها، لا من قائمة مكررة هنا قد تنحرف عنها.
void main() {
  const unverified = 'المصدر غير موثّق في المستودع — يحتاج تأكيد أحمد '
      '(source not documented in repo — needs Ahmed confirmation)';

  final notice = File('NOTICE.md').readAsStringSync();
  final pomodoro =
      File('lib/features/more/focus/pomodoro_screen.dart').readAsStringSync();

  test('كل تسجيل مرخّص في الكتالوج موثق في NOTICE كاملًا', () {
    expect(AdhanSounds.all, hasLength(7));
    for (final s in AdhanSounds.all) {
      expect(notice, contains('`${s.id}`'), reason: s.id);
      expect(notice, contains('assets/audio/adhan/${s.id}.mp3'),
          reason: 'ملف ${s.id}');
      expect(notice, contains('${s.bytes}'), reason: 'حجم ${s.id}');
      expect(notice, contains(s.sha256), reason: 'بصمة ${s.id}');
      expect(notice, contains(s.sourceUrl), reason: 'مصدر ${s.id}');
      expect(notice, contains(s.licenseUrl), reason: 'رخصة ${s.id}');
    }
    expect(notice, contains('CC0 1.0'));
    expect(notice, contains('CC BY 3.0'));
    expect(notice, contains('CC BY 4.0'));
    expect(notice, contains('2026-12-14'));
    expect(notice, contains('tools/copy_adhan_sounds.sh'));
    expect(notice, contains('android/app/src/main/res/raw/<id>.mp3'));
  });

  test('ملفات الصوت على القرص هي السبعة المرخّصة فقط', () {
    const audioExts = {'.mp3', '.wav', '.ogg', '.m4a', '.aac', '.flac'};
    final files = Directory('assets/audio')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path)
        .where((p) => audioExts.any(p.toLowerCase().endsWith))
        .toList();
    expect(files, hasLength(7), reason: 'ملفات صوت بلا جرد؟ $files');
    for (final path in files) {
      expect(notice, contains(path), reason: path);
    }
    // مجلد التنزيل القديم حُذف، ولا ملف من التسجيلات المزالة باقٍ.
    expect(Directory('adhan_remote').existsSync(), isFalse);
    for (final legacy in AdhanSounds.legacyIds) {
      expect(File('assets/audio/adhan/$legacy.mp3').existsSync(), isFalse,
          reason: legacy);
    }
  });

  test('إزالة التسجيلات القديمة موثقة بسببها وهجرتها', () {
    expect(notice, contains('قال أحمد بتاريخ 2026-12-13'));
    expect(notice, contains('إسلام ويب (IslamWeb)'));
    expect(notice, contains('بقرار\nأحمد في 2026-12-14'));
    expect(notice, contains('يُهاجَر'));
    expect(notice, contains('لا يُمسّ'));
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
    expect(arb, contains('CC0'));
    expect(arb, contains('CC BY 3.0'));
    expect(arb, contains('NOTICE.md'));
    expect(arb, contains('مسؤوليتك وحدك'));
    // لا أسماء التسجيلات المزالة في نصوص الواجهة. «أذان الحرم
    // المكي» الآن اسم تسجيل مرخّص موثّق (makkah_haram) لا المزال.
    expect(arb, contains('CC BY 4.0'));
    expect(arb, isNot(contains('مشاري العفاسي')));
  });
}
