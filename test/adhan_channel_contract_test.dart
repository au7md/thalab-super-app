import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد قناتي الأذان والودجات بين Dart وKotlin، على نفس نمط
/// audio_channel_contract_test.
///
/// الخطر صامت بالكامل: نداء Dart لطريقة بلا معالج Kotlin يرمي
/// MissingPluginException، وخدمة الإشعارات بتلتقطه وتسجّله بس —
/// فالأذان يقف من غير ما المستخدم يعرف. ونفس الكلام لو اسم القناة
/// أو مفتاح في خريطة الجدولة اتغيّر في طرف واحد: Kotlin بيقرأ
/// (m["whenMs"] as Number) فالمفتاح الناقص يكسر الجدولة كلها.
void main() {
  final service =
      File('lib/core/rafiq_notifications_service.dart').readAsStringSync();
  final adhanKotlin =
      File('android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt')
          .readAsStringSync();
  final widgetKotlin = File(
          'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgetChannel.kt')
      .readAsStringSync();

  /// كل ملفات Dart اللي ممكن تنادي nativeAction باسم حرفي.
  String allDartSources() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.readAsStringSync())
      .join('\n');

  test('اسما القناتين متطابقان بين Dart وKotlin', () {
    expect(service, contains("'com.au7md.thalab_app/adhan'"));
    expect(adhanKotlin, contains('"com.au7md.thalab_app/adhan"'));
    expect(service, contains("'com.au7md.thalab_app/widgets'"));
    expect(widgetKotlin, contains('"com.au7md.thalab_app/widgets"'));
  });

  test('كل نداءات Dart الحرفية على قناة الأذان لها معالج Kotlin', () {
    final called = <String>{
      // invokeMethod('x') وinvokeMapMethod<...>( 'x' ) على _adhanChannel
      ...RegExp(r"_adhanChannel\s*\.\s*invoke\w*(?:<[^>]*>)?\(\s*'([A-Za-z]+)'")
          .allMatches(service)
          .map((m) => m.group(1)!),
      // nativeAction('x') من أي شاشة (الطريقة تمرّ كما هي للقناة)
      ...RegExp(r"nativeAction\(\s*'([A-Za-z]+)'")
          .allMatches(allDartSources())
          .map((m) => m.group(1)!),
    };
    // الجدولة والإلغاء والتشخيص لازم يكونوا ضمن المجموعة أصلاً،
    // وإلا الاختبار بيعدّي على مجموعة فاضية بعد إعادة تسمية.
    expect(
        called, containsAll(<String>['schedule', 'cancelAll', 'diagnostics']));
    for (final method in called) {
      expect(adhanKotlin, contains('"$method" ->'),
          reason: 'الطريقة $method تُنادى من Dart بلا معالج في AdhanSystem.kt');
    }
  });

  test('كل نداءات Dart على قناة الودجات لها معالج Kotlin', () {
    final called =
        RegExp(r"_widgetChannel\s*\.\s*invoke\w*(?:<[^>]*>)?\(\s*'([A-Za-z]+)'")
            .allMatches(service)
            .map((m) => m.group(1)!)
            .toSet();
    expect(called, containsAll(<String>['savePrayers', 'saveVerse']));
    for (final method in called) {
      expect(widgetKotlin, contains('"$method" ->'),
          reason:
              'الطريقة $method تُنادى من Dart بلا معالج في ThalabWidgetChannel.kt');
    }
  });

  test('مفاتيح خريطة جدولة الأذان اللي Kotlin يقرأها يرسلها Dart', () {
    // Kotlin: (m["id"] as Number) و(m["whenMs"] as Number) بلا بديل —
    // غياب أي مفتاح يرمي ويكسر جدولة الـ30 يوم كلها.
    for (final key in [
      'id',
      'whenMs',
      'title',
      'body',
      'muezzin',
      'followRinger'
    ]) {
      expect(adhanKotlin, contains('m["$key"]'),
          reason: 'Kotlin لم يعد يقرأ المفتاح $key — حدّث العقد');
      expect(service, contains("'$key':"),
          reason: 'Dart لا يرسل المفتاح $key في خريطة الجدولة');
    }
    expect(service, contains("'entries':"));
    expect(
        adhanKotlin, contains('argument<List<Map<String, Any?>>>("entries")'));
  });

  test('مفاتيح مواقيت الودجة اللي Kotlin يقرأها يرسلها Dart', () {
    for (final key in ['key', 'name', 'at', 'day']) {
      expect(widgetKotlin, contains('item["$key"]'),
          reason: 'Kotlin لم يعد يقرأ المفتاح $key — حدّث العقد');
      expect(service, contains("'$key':"),
          reason: 'Dart لا يرسل المفتاح $key في مواقيت الودجة');
    }
    expect(service, contains("'slots':"));
    expect(
        widgetKotlin, contains('argument<List<Map<String, Any?>>>("slots")'));
  });

  test('اختيار «تنبيه النظام الافتراضي» له قيمة خاصة متطابقة في الطرفين', () {
    // قبل كده كان يُرسَل فارغًا فيشغّل النظام الأذان المدمج كاملًا،
    // عكس ما تقوله الواجهة. القيمة الخاصة لازم تتطابق حرفيًا.
    expect(service, contains("kNativeDefaultSound = '__default__'"));
    expect(adhanKotlin, contains('DEFAULT_SOUND = "__default__"'));
    expect(adhanKotlin, contains('muezzin == DEFAULT_SOUND'));
    // والمعاينة في مركز الإشعارات تمر بنفس التحويل لا بقيمة فارغة.
    final hub = File('lib/features/rafiq/notifications_hub_screen.dart')
        .readAsStringSync();
    expect(hub, contains('nativeMuezzinArg(muezzinId, playId)'));
  });

  test('الأذان منبّه نظام دقيق يتجاوز السكون، وفشل مصدر الصوت يكمل للمدمج', () {
    // بطاقة الحالة في الواجهة تقول إن الأذان دقيق دائمًا بلا إذن
    // منبهات دقيقة — ده صحيح فقط لأن الجدولة setAlarmClock.
    expect(adhanKotlin, contains('setAlarmClock'));
    // ملف منزَّل تالف لا يقفز لنغمة النظام: يعيد ضبط المشغّل ويكمل
    // للصوت المدمج كما يَعِد تعليق setAdhanSource.
    expect(adhanKotlin, contains('resetPlayer(mp, attrs)'));
  });
}
