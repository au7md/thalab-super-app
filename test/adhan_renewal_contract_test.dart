import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد تجديد جدولة الأذان ذاتيًا (ADH-01 من تدقيق 2026-12-27).
///
/// الخلل: الأذان الأصلي يُجدوَل 30 يومًا وتنبيهات قبل/بعد 14
/// يومًا، ولا شيء يعيد الجدولة بلا فتح التطبيق، فالغياب الطويل
/// يقطع الوظيفة الأساسية بصمت. الإصلاح سلسلة تجديد أصلية:
/// منبّه دقيق أسبوعي يوقظ مستقبلًا يشغّل محرك Flutter بلا واجهة
/// يعيد المزامنة الكاملة من الموقع المحفوظ، ويعيد تسليح نفسه
/// قبل التشغيل حتى لا يقطع فشلُ محركٍ السلسلة. بلا dependency
/// ولا permission جديد: البنية القائمة (AlarmManager + مستقبلات
/// الإقلاع + قناة الأذان) فقط.
///
/// العقد هنا مصدري لأن السلوك الحقيقي (غياب أسابيع، إعادة
/// تشغيل، Doze) لا يثبت إلا بهاتف وزمن؛ ما يثبته الاختبار أن
/// كل حلقة في السلسلة موجودة ومتصلة بالتي بعدها.
void main() {
  final mainDart = File('lib/main.dart').readAsStringSync();
  final service = File('lib/core/rafiq_notifications_service.dart')
      .readAsStringSync();
  final adhanKotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
  ).readAsStringSync();
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('الأفق كما هو: التجديد إصلاح جذري لا تمديد أفق', () {
    expect(service, contains('static const int _daysAhead = 14;'));
    expect(service, contains('static const int _nativeDaysAhead = 30;'));
  });

  test('نقطة دخول Dart بلا واجهة تعيد المزامنة من الموقع المحفوظ', () {
    expect(mainDart, contains("@pragma('vm:entry-point')"));
    expect(mainDart, contains('adhanRenewalEntrypoint'));
    // نفس مسار إعادة جدولة الإقلاع: إعدادات مواقيت ولغة محمّلة
    // قبل المزامنة وإلا جُدولت بافتراضيات لا باختيارات المستخدم.
    final entry = mainDart.substring(
      mainDart.indexOf('adhanRenewalEntrypoint'),
    );
    expect(entry, contains('PrayerSettings.load()'));
    expect(entry, contains('LocaleController.instance.load()'));
    expect(entry, contains('resyncFromSavedLocation()'));
    // إشارة إتمام للقناة الأصلية حتى يُدمَّر المحرك فورًا لا
    // يبقى حيًا حتى مهلة الحارس.
    expect(entry, contains("'com.au7md.thalab_app/adhan_renewal'"));
    expect(entry, contains("invokeMethod('done')"));
  });

  test('منبّه تجديد أسبوعي دقيق بلا أيقونة منبّه وبلا إزعاج', () {
    expect(adhanKotlin, contains('object AdhanRenewal'));
    expect(adhanKotlin, contains('class AdhanRenewalReceiver'));
    // 7 أيام: داخل أفق التنبيهات (14) بهامش فشل مرة كاملة،
    // وداخل أفق الأذان (30) بهامش ثلاث مرات.
    expect(adhanKotlin, contains('RENEWAL_INTERVAL_MS'));
    expect(
      adhanKotlin,
      contains('7L * 24L * 60L * 60L * 1000L'),
      reason: 'فاصل التجديد لازم يبقى 7 أيام صراحة',
    );
    final renewal = adhanKotlin.substring(
      adhanKotlin.indexOf('object AdhanRenewal'),
      adhanKotlin.indexOf('class AdhanService'),
    );
    expect(renewal, contains('setExactAndAllowWhileIdle'));
    expect(renewal, contains('setAndAllowWhileIdle'));
    // setAlarmClock يعرض أيقونة منبّه في شريط الحالة: إزعاج
    // دائم لتجديد صامت، فممنوع في مسار التجديد.
    expect(renewal, isNot(contains('.setAlarmClock(')));
    // اسم قناة الإتمام يطابق Dart حرفيًا.
    expect(renewal, contains('"com.au7md.thalab_app/adhan_renewal"'));
    // المحرك ينفّذ نقطة الدخول نفسها المعلنة في Dart.
    expect(renewal, contains('"adhanRenewalEntrypoint"'));
  });

  test('السلسلة لا تنقطع: إعادة تسليح قبل تشغيل المحرك', () {
    final receiver = adhanKotlin.substring(
      adhanKotlin.indexOf('class AdhanRenewalReceiver'),
      adhanKotlin.indexOf('class AdhanService'),
    );
    final rearmAt = receiver.indexOf('AdhanRenewal.arm(');
    final runAt = receiver.indexOf('AdhanRenewalRunner.run(');
    expect(rearmAt, greaterThanOrEqualTo(0));
    expect(
      runAt,
      greaterThan(rearmAt),
      reason: 'التسليح التالي قبل المحرك: فشل المحرك لا يقطع السلسلة',
    );
  });

  test('التسليح يتجدد مع كل مزامنة ويتحمل إعادة التشغيل والتحديث', () {
    // كل مزامنة كاملة تنتهي بجدولة أصلية أو إلغاء كلي (ماستر
    // مقفول): التسليح في الاثنين يعني أي فتح/تغيير إعداد
    // يعيد ضبط أسبوع التجديد من لحظة بناء الأفق فعلًا.
    final schedule = adhanKotlin.substring(
      adhanKotlin.indexOf('fun schedule(ctx: Context'),
      adhanKotlin.indexOf('fun rearm('),
    );
    expect(schedule, contains('AdhanRenewal.arm(ctx)'));
    final cancelAll = adhanKotlin.substring(
      adhanKotlin.indexOf('fun cancelAll(ctx: Context)'),
      adhanKotlin.indexOf('const val TEST_ID'),
    );
    expect(cancelAll, contains('AdhanRenewal.arm(ctx)'));
    // إعادة التسليح اليومية عند كل أذان لا تصفّر أسبوع التجديد
    // وإلا تأجل التجديد للأبد ما دام الأذان يرن.
    final rearm = adhanKotlin.substring(
      adhanKotlin.indexOf('fun rearm('),
      adhanKotlin.indexOf('fun cancelAll(ctx: Context)'),
    );
    expect(rearm, isNot(contains('AdhanRenewal.arm')));
    // مستقبل الإقلاع/التحديث/الوقت يعيد تسليح التجديد من
    // موعده المحفوظ: غياب فات موعده والجهاز مطفأ يُجدَّد بعد
    // الإقلاع بدقائق لا بعد أسبوع آخر.
    final boot = adhanKotlin.substring(
      adhanKotlin.indexOf('class AdhanBootReceiver'),
      adhanKotlin.indexOf('class AdhanService'),
    );
    expect(boot, contains('AdhanRenewal.armFromStored(context)'));
  });

  test('المستقبل معلن غير مصرّح وبلا dependency أو permission جديد', () {
    expect(
      manifest,
      contains('android:name="com.au7md.thalab_app.AdhanRenewalReceiver"'),
    );
    final receiverDecl = manifest.substring(
      manifest.indexOf('AdhanRenewalReceiver'),
    );
    expect(
      receiverDecl.substring(0, 200),
      contains('android:exported="false"'),
    );
    // لا WorkManager ولا أي حزمة جدولة جديدة بقرار أحمد.
    expect(pubspec.toLowerCase(), isNot(contains('workmanager')));
    // الأذونات التي يعتمد عليها التجديد موجودة أصلًا.
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    expect(manifest, contains('android.permission.USE_EXACT_ALARM'));
    expect(manifest, contains('android.permission.WAKE_LOCK'));
  });
}
