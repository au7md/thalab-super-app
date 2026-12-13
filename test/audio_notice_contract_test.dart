import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد جرد الأصوات في NOTICE.md: كل أصل صوتي من طرف ثالث يوزّعه
/// التطبيق أو يبثّه لازم يكون مذكورًا في NOTICE بحالته، وإلا
/// إضافة صوت جديد تمر بلا توثيق حقوق. الجرد يُشتق من الكود
/// والملفات نفسها، لا من قائمة مكررة هنا قد تنحرف عنها.
void main() {
  const unverified = 'المصدر غير موثّق في المستودع — يحتاج تأكيد أحمد '
      '(source not documented in repo — needs Ahmed confirmation)';

  final notice = File('NOTICE.md').readAsStringSync();
  final adhanCode = File('lib/core/adhan_sounds.dart').readAsStringSync();
  final pomodoro =
      File('lib/features/more/focus/pomodoro_screen.dart').readAsStringSync();

  test('كل تسجيل أذان في الكود مذكور في NOTICE بملفه وبصمته وحجمه', () {
    // AdhanSound('id', bytes, 'sha256') — الاسم والملاحظة من ARB.
    final sounds = RegExp(
      r"AdhanSound\('([a-z_]+)',\s*(\d+),\s*'([0-9a-f]{64})'\)",
    ).allMatches(adhanCode).toList();
    expect(sounds, hasLength(10), reason: 'عدد تسجيلات الأذان في الكود');
    for (final m in sounds) {
      final id = m.group(1)!;
      expect(notice, contains('`$id`'), reason: id);
      expect(notice, contains('$id.mp3'), reason: 'ملف $id');
      expect(notice, contains(m.group(2)!), reason: 'حجم $id');
      expect(notice, contains(m.group(3)!), reason: 'بصمة $id');
    }
    // المدمج ومسار نسخه وموضع التنزيل موثقة بآليتها الحقيقية.
    expect(notice, contains('assets/audio/adhan/haram.mp3'));
    expect(notice, contains('tools/copy_adhan_sounds.sh'));
    expect(notice, contains('android/app/src/main/res/raw/haram.mp3'));
    expect(notice, contains('adhan_remote/'));
  });

  test('ملفات الصوت على القرص هي العشرة الموثقة فقط', () {
    const audioExts = {'.mp3', '.wav', '.ogg', '.m4a', '.aac', '.flac'};
    final files = <String>[
      for (final dir in ['assets/audio', 'adhan_remote'])
        ...Directory(dir)
            .listSync(recursive: true)
            .whereType<File>()
            .map((f) => f.path)
            .where((p) => audioExts.any(p.toLowerCase().endsWith)),
    ];
    expect(files, hasLength(10), reason: 'ملفات صوت جديدة بلا جرد؟ $files');
    for (final path in files) {
      expect(notice, contains(path), reason: path);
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
  });

  test('حالة عدم التوثيق مكتوبة لكل أصل على حدة لا جماعيًا فقط', () {
    // أصوات الأجواء الثلاثة ما زال مصدرها يحتاج تأكيد أحمد.
    expect(unverified.allMatches(notice).length, greaterThanOrEqualTo(3));
    // لا ادعاء رخصة غير موجودة في المستودع.
    expect(notice, isNot(contains('CC0')));
    expect(notice, contains('لا يُدّعى'));
  });

  test('تصريح أحمد عن مصدر الأذان مسجّل والرخصة غير موثّقة لكل ملف', () {
    // قال أحمد 2026-12-13: التسجيلات من مواقع إسلامية مثل إسلام ويب.
    expect(notice, contains('قال أحمد بتاريخ 2026-12-13'));
    expect(notice, contains('مواقع إسلامية مثل إسلام ويب (IslamWeb)'));
    // لكن رخصة إعادة التوزيع غير موثّقة لكل ملف، ولا إذن مدّعى:
    // سطر صريح لكل تسجيل من العشرة، لا تصريح جماعي وحده.
    const perFile = 'رخصة إعادة التوزيع غير موثّقة لهذا الملف ولا إذن مدّعى';
    expect(perFile.allMatches(notice).length, greaterThanOrEqualTo(10));
    expect(notice, contains('no permission claimed'));
  });

  test('أصوات المستخدم المستوردة مسؤوليته ولا تدخل النسخة الاحتياطية', () {
    expect(notice, contains('أصوات الأذان المستوردة من المستخدم'));
    expect(notice, contains('مسؤولية استخدامه على المستخدم'));
    expect(notice, contains('لا تدخل النسخة الاحتياطية'));
    final licenses =
        File('lib/features/more/licenses_screen.dart').readAsStringSync();
    expect(licenses, contains('IslamWeb'));
    expect(licenses, contains('2026-12-13'));
    expect(licenses, contains('غير موثّقة لكل ملف'));
    expect(licenses, contains('مسؤوليتك وحدك'));
  });

  test('شاشة التراخيص تحيل إلى NOTICE.md باسمه الحقيقي', () {
    final licenses =
        File('lib/features/more/licenses_screen.dart').readAsStringSync();
    expect('NOTICE.md'.allMatches(licenses).length, greaterThanOrEqualTo(2));
    expect(licenses, contains('الصور المضمّنة'));
  });
}
