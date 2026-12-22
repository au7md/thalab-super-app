import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';

/// عقد قائمة سماح الروابط الخارجية بين Dart وKotlin.
///
/// الخطر: بوابة Dart وحدها لا تكفي لو وصلت قناة `openExternalUrl`
/// قيمة من مسار آخر — الناحية الأصلية كانت تفتح أي Uri بـACTION_VIEW
/// (مخططات intent/file/tel… أو رابط شايل توكن). الحارس الأصلي
/// (`ExternalLinkPolicy.kt`) لازم يطابق قائمة Dart حرفيًا: رابط
/// زيادة في طرف واحد يعني باب مفتوح أو زر مكسور بصمت.
void main() {
  const expected = <String>{
    'https://wa.me/201124539443',
    'https://www.facebook.com/au7md',
    'https://www.instagram.com/au7md',
    'https://t.me/au7md',
  };

  final kotlinPolicy = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/ExternalLinkPolicy.kt',
  ).readAsStringSync();
  final mainActivity = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  Set<String> urlsIn(String source) =>
      RegExp(r'''["'](https?://[^"'\s]+)["']''')
          .allMatches(source)
          .map((m) => m.group(1)!)
          .toSet();

  test('قائمة Kotlin هي الروابط الأربعة المعلنة حرفيًا ولا شيء غيرها', () {
    expect(urlsIn(kotlinPolicy), expected);
    // المطابقة حرفية بعضوية مجموعة، لا فحص نطاق أو بادئة يقبل زيادة.
    expect(kotlinPolicy, contains('url in allowedUrls'));
  });

  test('قائمة Dart تطابق قائمة Kotlin حرفيًا', () {
    // قبل دمج وحدة «عن المطور» الروابط حرفية في الشاشة، وبعدها في
    // ملف السياسة — في الحالتين لازم تساوي قائمة Kotlin بالضبط.
    final policyFile = File('lib/features/more/developer_link_policy.dart');
    final dartSource = policyFile.existsSync()
        ? policyFile.readAsStringSync()
        : libSource('lib/features/more/developer_sheet.dart');
    expect(urlsIn(dartSource), expected);
  });

  test('openExternalUrl يفحص القائمة قبل ACTION_VIEW ويرفض غيرها', () {
    final start = mainActivity.indexOf('"openExternalUrl"');
    expect(start, isNonNegative);
    final block = mainActivity.substring(start, start + 900);
    final guard = block.indexOf('ExternalLinkPolicy.isAllowed');
    final view = block.indexOf('Intent.ACTION_VIEW');
    expect(guard, isNonNegative, reason: 'لا حارس قائمة سماح في القناة');
    expect(
      view,
      greaterThan(guard),
      reason: 'ACTION_VIEW قبل فحص القائمة أو بلا فحص',
    );
    expect(block, contains('result.success(false)'));
  });

  test('openUserConfirmedUrl مخططات آمنة فقط وبلّغ عن مشكلة يستعمله', () {
    final start = mainActivity.indexOf('"openUserConfirmedUrl"');
    expect(start, isNonNegative);
    final block = mainActivity.substring(start, start + 900);
    final guard = block.indexOf('ExternalLinkPolicy.isUserConfirmedAllowed');
    final view = block.indexOf('Intent.ACTION_VIEW');
    expect(guard, isNonNegative);
    expect(view, greaterThan(guard));
    final policy = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/ExternalLinkPolicy.kt',
    ).readAsStringSync();
    for (final scheme in ['https', 'http', 'mailto', 'tel', 'sms', 'geo']) {
      expect(policy, contains('"$scheme"'));
    }
    for (final scheme in ['intent', 'file', 'content', 'javascript']) {
      expect(policy, isNot(contains('"$scheme"')));
    }
    // ركن QR إنشاء فقط (حُذف التحليل نهائيًا) فلا يفتح روابط
    // أصلًا؛ المستعمل الوحيد للقناة «بلّغ عن مشكلة» (mailto).
    final qr = File('lib/features/more/utilities/qr_corner_screen.dart')
        .readAsStringSync();
    expect(qr, isNot(contains('openUserConfirmedUrl')));
    expect(qr, isNot(contains('openExternalUrl')));
    final report = File('lib/features/more/system/report_problem.dart')
        .readAsStringSync();
    expect(report, contains('openUserConfirmedUrl'));
  });

  test('NOTICE يوثّق الأذان المدمج ولا أجواء محذوفة', () {
    final notice = File('NOTICE.md').readAsStringSync();
    expect(notice, contains('17 ملف صوت مدمجًا (14 أذان + 3 منبّه قبل الفجر)'));
    expect(notice.toLowerCase(), isNot(contains('pixabay')));
    expect(notice, contains('تنبيه النظام القياسي'));
    final pomodoro = File('lib/features/more/focus/pomodoro_screen.dart')
        .readAsStringSync();
    for (final url in urlsIn(pomodoro)) {
      expect(notice, contains(url), reason: url);
    }
  });
}
