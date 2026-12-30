import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد الإقلاع المباشر GEN-06: بقرار أحمد 2026-12-29 نُفّذ
/// دعم الأذان قبل أول فك قفل بتخزين جهاز DE منفصل آمن:
/// نسخة حد أدنى (وقت ونوع ومؤذن وإعدادات رنين، بلا موقع
/// ولا أسماء ولا نصوص حرة) تُكتب وتُمسح مع كل حفظ/إلغاء،
/// ومستقبل LOCKED_BOOT_COMPLETED وخدمة/مستقبل رنين
/// directBootAware للأذان وحده. قبل الفك التسليح من DE
/// فقط وبلا أي حفظ حتى لا تُمسح قائمة CE الحقيقية،
/// والتجديد الأسبوعي بعد الفك فقط. المنبّه والويدجت
/// يبقيان بعد الفك كما هما. سلوك الهاتف MANUAL حتى
/// اختبار أحمد المقفل بعد إعادة تشغيل (docs/DIRECT_BOOT.md).
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  String kotlin(String name) =>
      File('android/app/src/main/kotlin/com/au7md/thalab_app/$name')
          .readAsStringSync();
  final adhan = kotlin('AdhanSystem.kt');
  final alarm = kotlin('AlarmSystem.kt');
  final widgetRefresh = kotlin('ThalabWidgetRefreshReceiver.kt');
  final widgetStore = kotlin('ThalabWidgetStore.kt');

  /// كتلة إعلان مستقبل واحد في المانيفست حتى المستقبل
  /// التالي أو نهاية application.
  String receiverBlock(String name) {
    final start = manifest.indexOf('android:name="$name"');
    expect(start, greaterThanOrEqualTo(0), reason: '$name غير معلن');
    final rest = manifest.substring(start);
    final next = rest.indexOf('<receiver', 1);
    final end = rest.indexOf('</application>');
    final cut = [next, end].where((i) => i > 0).reduce((a, b) => a < b ? a : b);
    return rest.substring(0, cut);
  }

  const bootReceivers = [
    'com.dexterous.flutterlocalnotifications.'
        'ScheduledNotificationBootReceiver',
    'com.au7md.thalab_app.AlarmBootReceiver',
    'com.au7md.thalab_app.AdhanBootReceiver',
    'com.au7md.thalab_app.ThalabWidgetRefreshReceiver',
  ];

  test('مستقبلات الإقلاع الأربعة معلنة وتعيد التسليح بعد الفك', () {
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    for (final name in bootReceivers) {
      final block = receiverBlock(name);
      expect(block, contains('android:exported="false"'), reason: name);
      expect(
        block,
        contains('android.intent.action.BOOT_COMPLETED'),
        reason: name,
      );
      expect(
        block,
        contains('android.intent.action.MY_PACKAGE_REPLACED'),
        reason: name,
      );
    }
    // تغيير الوقت/المنطقة يعيد التسليح أيضًا في مستقبلاتنا
    // الثلاثة (إشعارات الحزمة لا تعلنهما).
    for (final name in bootReceivers.skip(1)) {
      final block = receiverBlock(name);
      expect(block, contains('android.intent.action.TIME_SET'), reason: name);
      expect(
        block,
        contains('android.intent.action.TIMEZONE_CHANGED'),
        reason: name,
      );
    }
  });

  test('directBootAware للأذان وحده مع نسخة DE حد أدنى', () {
    // ثلاثة مكوّنات فقط: مستقبل الرنين وخدمته ومستقبل
    // الإقلاع؛ أي إضافة أخرى سهوًا تفشل هنا.
    expect('directBootAware'.allMatches(manifest).length, 3);
    expect(manifest, contains('LOCKED_BOOT_COMPLETED'));
    expect(adhan, contains('createDeviceProtectedStorageContext'));
    expect(adhan, contains('"thalab_adhan_de"'));
    // الحد الأدنى: لا عنوان ولا جسم ولا أسماء في DE.
    expect(adhan, contains('title = "", body = "", stopLabel = ""'));
    expect(adhan, contains('prayerName = "", muezzinName = ""'));
    // قبل الفك: تسليح من DE بلا حفظ، والتجديد بعد الفك.
    expect(adhan, contains('if (!isUserUnlocked(ctx))'));
    expect(adhan, contains('loadDe(ctx)'));
    expect(adhan, contains('if (AdhanScheduler.isUserUnlocked(context))'));
    // المنبّه والويدجت بلا DE: وضعهما بعد الفك لم يتغير.
    for (final source in [alarm, widgetRefresh, widgetStore]) {
      expect(source, isNot(contains('createDeviceProtectedStorageContext')));
    }
  });

  test('سبب الحارس: الجدولة في CE وإعادة التسليح تحفظ ما تقرأ', () {
    // مخازن عادية بلا سياق DE: غير متاحة قبل أول فك قفل.
    expect(adhan, contains('getSharedPreferences(PREFS'));
    expect(adhan, contains('"thalab_adhan"'));
    expect(alarm, contains('getSharedPreferences(ALARM_PREFS'));
    expect(alarm, contains('"thalab_alarm"'));
    expect(widgetStore, contains('getSharedPreferences(PREFS'));
    expect(widgetStore, contains('"thalab_widgets"'));
    // rearm يقرأ القائمة ثم يعيد حفظ الباقي: قراءة فارغة
    // قبل الفك ليست بريئة لو وصلت للحفظ.
    expect(adhan, contains('save(ctx, kept)'));
    expect(alarm, contains('save(ctx, kept)'));
  });

  test('أذان رن قبل الفك لا يتكرر بعد الفك داخل المهلة', () {
    // الختم في DE (يُكتب قبل الفك ويُقرأ بعده) بمعرّف وموعد.
    expect(adhan, contains('KEY_LAST_FIRED = "last_fired"'));
    expect(adhan, contains('fun markFired(ctx: Context'));
    expect(adhan, contains('AdhanScheduler.markFired('));
    // التسليح في المسارين والجدولة يستثني المختوم، فلا يعيد
    // BOOT_COMPLETED بعد الفك أذانًا رن مقفلًا داخل المهلة.
    expect(
      '!isLastFired(ctx,'.allMatches(adhan).length,
      greaterThanOrEqualTo(3),
    );
    // نسخة DE تُنقّى وتُحفظ قبل الفك؛ CE وحدها لا تُحفظ.
    expect(adhan, contains('saveDe(ctx, deKept)'));
  });

  test('عنوان نسخة DE الفارغ له بديل لا إشعار بلا عنوان', () {
    // minimal يفرّغ العنوان نصًا لا غيابًا، فالبديل عند الفراغ
    // في مستقبل الرنين وخدمته معًا.
    expect(
      '?.takeIf { it.isNotEmpty() }'.allMatches(adhan).length,
      greaterThanOrEqualTo(2),
    );
  });

  test('مستقبلات الإقلاع متصلة بعملها فعلًا لا معلنة فقط', () {
    final adhanBoot = adhan.substring(adhan.indexOf('class AdhanBootReceiver'));
    expect(adhanBoot, contains('AdhanScheduler.rearm(context)'));
    expect(adhanBoot, contains('AdhanRenewal.armFromStored(context)'));
    final alarmBoot = alarm.substring(alarm.indexOf('class AlarmBootReceiver'));
    expect(alarmBoot, contains('AlarmScheduler.rearm(context)'));
    expect(
      widgetRefresh,
      contains('ThalabWidgetStore.reinterpretSlotsForTimezone'),
    );
    expect(widgetRefresh, contains('ThalabWidgetUpdater.updateAll'));
  });
}
