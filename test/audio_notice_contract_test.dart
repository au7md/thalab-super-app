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
    // AdhanSound('id', 'الاسم', 'ملاحظة', bytes, 'sha256')
    final sounds = RegExp(
      r"AdhanSound\('([a-z_]+)',\s*'[^']*',\s*'[^']*',\s*(\d+),\s*'([0-9a-f]{64})'\)",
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
    // 10 أذان + 3 أجواء، وكل واحد بسطره الصريح.
    expect(unverified.allMatches(notice).length, greaterThanOrEqualTo(13));
    // لا ادعاء رخصة غير موجودة في المستودع.
    expect(notice, isNot(contains('CC0')));
    expect(notice, contains('لا يُدّعى'));
  });

  test('شاشة التراخيص تحيل إلى NOTICE.md باسمه الحقيقي', () {
    final licenses =
        File('lib/features/more/licenses_screen.dart').readAsStringSync();
    expect('NOTICE.md'.allMatches(licenses).length, greaterThanOrEqualTo(2));
    expect(licenses, contains('الصور المضمّنة'));
  });
}
