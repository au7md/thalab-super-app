import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

/// عقد قناتي الأذان والودجات بين Dart وKotlin، على نفس نمط
/// audio_channel_contract_test.
///
/// الخطر صامت بالكامل: نداء Dart لطريقة بلا معالج Kotlin يرمي
/// MissingPluginException، وخدمة الإشعارات بتلتقطه وتسجّله بس —
/// فالأذان يقف من غير ما المستخدم يعرف. ونفس الكلام لو اسم القناة
/// أو مفتاح في خريطة الجدولة اتغيّر في طرف واحد: Kotlin بيقرأ
/// (m["whenMs"] as Number) فالمفتاح الناقص يكسر الجدولة كلها.
/// مركز الإشعارات اتقسّم لملفات part؛ القراءة بتجمع المكتبة كلها.
String hubSource() => [
  'lib/features/rafiq/notifications_hub_screen.dart',
  'lib/features/rafiq/notifications_hub_load.dart',
  'lib/features/rafiq/notifications_hub_sounds.dart',
  'lib/features/rafiq/notifications_hub_widgets.dart',
  'lib/features/rafiq/notifications_hub_status.dart',
  'lib/features/rafiq/notifications_hub_prayers.dart',
  'lib/features/rafiq/notifications_hub_prayer_sheet.dart',
  'lib/features/rafiq/notifications_hub_reminders.dart',
  'lib/features/rafiq/notifications_hub_quiet.dart',
].map((p) => File(p).readAsStringSync()).join('\n');

void main() {
  final service = libSource('lib/core/rafiq_notifications_service.dart');
  final adhanKotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
  ).readAsStringSync();
  final widgetKotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgetChannel.kt',
  ).readAsStringSync();

  /// كل ملفات Dart اللي ممكن تنادي nativeAction باسم حرفي.
  String allDartSources() =>
      Directory('lib')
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
      called,
      containsAll(<String>['schedule', 'cancelAll', 'diagnostics']),
    );
    for (final method in called) {
      expect(
        adhanKotlin,
        contains('"$method" ->'),
        reason: 'الطريقة $method تُنادى من Dart بلا معالج في AdhanSystem.kt',
      );
    }
  });

  test('كل نداءات Dart على قناة الودجات لها معالج Kotlin', () {
    final called = RegExp(
      r"_widgetChannel\s*\.\s*invoke\w*(?:<[^>]*>)?\(\s*'([A-Za-z]+)'",
    ).allMatches(service).map((m) => m.group(1)!).toSet();
    expect(called, containsAll(<String>['savePrayers']));
    expect(called, isNot(contains('saveVerse')));
    for (final method in called) {
      expect(
        widgetKotlin,
        contains('"$method" ->'),
        reason:
            'الطريقة $method تُنادى من Dart بلا معالج في ThalabWidgetChannel.kt',
      );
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
      'followRinger',
    ]) {
      expect(
        adhanKotlin,
        contains('m["$key"]'),
        reason: 'Kotlin لم يعد يقرأ المفتاح $key — حدّث العقد',
      );
      expect(
        service,
        contains("'$key':"),
        reason: 'Dart لا يرسل المفتاح $key في خريطة الجدولة',
      );
    }
    expect(service, contains("'entries':"));
    expect(
      adhanKotlin,
      contains('argument<List<Map<String, Any?>>>("entries")'),
    );
  });

  test('مفاتيح مواقيت الودجة اللي Kotlin يقرأها يرسلها Dart', () {
    for (final key in ['key', 'name', 'at', 'day']) {
      expect(
        widgetKotlin,
        contains('item["$key"]'),
        reason: 'Kotlin لم يعد يقرأ المفتاح $key — حدّث العقد',
      );
      expect(
        service,
        contains("'$key':"),
        reason: 'Dart لا يرسل المفتاح $key في مواقيت الودجة',
      );
    }
    expect(service, contains("'slots':"));
    expect(
      widgetKotlin,
      contains('argument<List<Map<String, Any?>>>("slots")'),
    );
  });

  test('اختيار «تنبيه النظام الافتراضي» له قيمة خاصة متطابقة في الطرفين', () {
    // القيمة الخاصة لازم تتطابق حرفيًا بين الطرفين، وإلا وقع
    // الافتراضي على مسار ملف غير موجود بدل نغمة النظام صراحة.
    expect(service, contains("kNativeDefaultSound = '__default__'"));
    expect(adhanKotlin, contains('DEFAULT_SOUND = "__default__"'));
    expect(adhanKotlin, contains('muezzin == DEFAULT_SOUND'));
    // والمعاينة في مركز الإشعارات تمر بنفس التحويل لا بقيمة فارغة.
    final hub = hubSource();
    expect(hub, contains('nativeMuezzinArg(muezzinId, playId)'));
  });

  test('الأذان منبّه نظام دقيق، وفشل مصدر الصوت يقع على نغمة النظام', () {
    // بطاقة الحالة في الواجهة تقول إن الأذان دقيق دائمًا بلا إذن
    // منبهات دقيقة — ده صحيح فقط لأن الجدولة setAlarmClock.
    expect(adhanKotlin, contains('setAlarmClock'));
    // ملف مستورد تالف يعيد ضبط المشغّل ثم يرجع false فيشغّل play
    // نغمة إشعار النظام عند فشل أي مصدر.
    expect(adhanKotlin, contains('resetPlayer(mp, attrs)'));
    expect(adhanKotlin, contains('RingtoneManager.TYPE_NOTIFICATION'));
    expect(adhanKotlin, contains('BUNDLED_ADHAN'));
    // 14 مؤذنًا مدمجًا: خريطة Kotlin تطابق كتالوج Dart.
    expect(
      adhanKotlin,
      contains('"catalog_abdul_basit" to "abdul_basit_abdul_samad"'),
    );
    expect(
      adhanKotlin,
      contains('"catalog_fajr_islam_sobhi" to "fajr_islam_sobhi"'),
    );
    expect(
      '"catalog_'.allMatches(adhanKotlin).length,
      greaterThanOrEqualTo(14),
    );
  });
  test('النظام الأصلي يجد الصوت المستورد بصيغته ويرفض فواصل المسار', () {
    final dart = File('lib/core/adhan_sounds.dart').readAsStringSync();
    // نفس قائمة الامتدادات في الطرفين، وإلا صوت مستورد بصيغة
    // يقبلها Dart لا يجده Kotlin فيسقط للافتراضي بصمت.
    for (final ext in ['mp3', 'm4a', 'aac', 'ogg', 'wav', 'flac']) {
      expect(dart, contains("'$ext'"), reason: 'Dart $ext');
      expect(adhanKotlin, contains('"$ext"'), reason: 'Kotlin $ext');
    }
    expect(adhanKotlin, contains('adhanFileOnDevice'));
    expect(adhanKotlin, contains("muezzin.contains('/')"));
    // منتقي الاستيراد يطلب صوتًا فقط عبر قناة SAF الموجودة.
    final hub = hubSource();
    expect(hub, contains("mimeType: 'audio/*'"));
    expect(hub, contains('Vault2Picker.pick'));
    // سقف الحجم يُفرض في الطرف الأصلي قبل النسخ للكاش وأثناءه.
    expect(hub, contains('maxBytes: UserAdhanSounds.maxBytes'));
    final pickerKotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/Vault2Picker.kt',
    ).readAsStringSync();
    expect(pickerKotlin, contains('"maxBytes"'));
    expect(pickerKotlin, contains('"too_large"'));
    expect(hub, contains("'too_large'"));
  });

  test('احترام الصامت تقديريًا وقناة الوسائط وقفل الصوت في الأصلي', () {
    // الموضع التقديري: وقت الأذان يسافر مع المنبّه، والبدء بعد
    // إلغاء الصامت يبحث لموضعه، وانتهاء المدة يمنع التشغيل.
    expect(adhanKotlin, contains('putExtra("whenMs", e.whenMs)'));
    expect(adhanKotlin, contains('AudioManager.RINGER_MODE_CHANGED_ACTION'));
    // الاستئناف واعٍ بتكرار منبّه قبل الفجر: المدة الكلية هي
    // المقطع × التكرارات الباقية، والبدء من باقي القسمة داخل
    // المقطع الحالي بعد خصم التكرارات المنقضية صامتًا.
    expect(adhanKotlin, contains('resumeAtElapsed()'));
    expect(adhanKotlin, contains('startPlayback(offset)'));
    expect(adhanKotlin, contains('mp.seekTo(offsetMs.toInt())'));
    expect(adhanKotlin, contains('elapsed >= total'));
    expect(
      adhanKotlin,
      contains('preparedDurationMs.toLong() * repeatRemaining'),
    );
    // قناة الوسائط USAGE_MEDIA (STREAM_MUSIC) خيارًا، والإشعارات
    // افتراضيًا كما هي؛ والمفتاحان يقرأهما الأصلي من تفضيلات
    // Flutter بنفس اسمي Dart ويسافران في النسخ الاحتياطي.
    expect(adhanKotlin, contains('AudioAttributes.USAGE_MEDIA'));
    expect(adhanKotlin, contains('AudioAttributes.USAGE_NOTIFICATION'));
    expect(adhanKotlin, contains('"flutter.adhan_media_channel"'));
    expect(adhanKotlin, contains('"flutter.adhan_volume_key_stop"'));
    expect(adhanKotlin, contains('AudioManager.STREAM_MUSIC'));
    final hub = hubSource();
    expect(hub, contains("'adhan_media_channel'"));
    expect(hub, contains("'adhan_volume_key_stop'"));
    final backup = File('lib/core/backup_prefs.dart').readAsStringSync();
    expect(backup, contains("'adhan_media_channel'"));
    expect(backup, contains("'adhan_volume_key_stop'"));
  });

  test('إعادة جدولة الأذان عند كل فتح بارد بلا شرط تأخر الإقلاع', () {
    // تحديث التطبيق يمسح منبّهات النظام؛ الافتتاحية كانت تطلب
    // إعادة الجدولة فقط لو تأخر الإقلاع، فإقلاع سريع بعد تحديث
    // ترك ظهر build84 بلا منبّه. الإقلاع نفسه يعيد الجدولة دائمًا،
    // والمنبّه المتكامل مستقل عنه فلا يمنع أحدهما الآخر.
    final main = File('lib/main.dart').readAsStringSync();
    expect(
      main,
      contains(
        'resyncAdhan: RafiqNotificationsService.instance.resyncFromSavedLocation',
      ),
    );
    expect(
      File('lib/core/boot_services.dart').readAsStringSync(),
      contains("'adhan-resync'"),
    );
    expect(
      File('lib/core/boot_services.dart').readAsStringSync(),
      contains("'alarm-sync'"),
    );
    final splash = File('lib/features/onboarding/splash_screen.dart')
        .readAsStringSync();
    expect(splash, isNot(contains('bootFinished')));
    expect(splash, isNot(contains('requestResyncFromSavedLocation')));
    // مزامنة تعبر موعد الصلاة أو إعادة تشغيل بعدها بدقائق لا
    // تحذف المستحق داخل مهلة المستقبِل، والمستقبِل يستثني من
    // أطلق للتو حتى لا يدور.
    expect(adhanKotlin, contains('JUST_DUE_WINDOW_MS'));
    expect(adhanKotlin, contains('val previous = load(ctx)'));
    // المطابقة باللحظة أو بوقت الحائط: بعد إعادة تفسير منطقة
    // يختلف whenMs المحفوظ عن المحسوب شمسيًا لنفس الصلاة.
    expect(
      adhanKotlin,
      contains(
        'it.prayerKey == e.prayerKey &&\n'
        '                            (it.whenMs == e.whenMs || it.wall == wallOf(e.whenMs))',
      ),
    );
    expect(
      adhanKotlin,
      contains('AdhanScheduler.rearm(context, intent.getIntExtra("id", -1))'),
    );
  });

  test('تغيير المنطقة يعيد حساب الأذان من وقت الحائط لا whenMs القديم', () {
    // ADH-02: مستقبل TIMEZONE_CHANGED/TIME_SET كان يستدعي rearm
    // فيعيد تسليح whenMs المطلقة المحسوبة لمنطقة البلد السابق،
    // فيؤذّن بتوقيتها حتى يفتح المستخدم التطبيق. الإصلاح على نمط
    // المنبّه القائم: كل مدخل يحفظ وقت حائطه، والجدولة تختم
    // المنطقة، وإعادة التسليح تعيد تفسير الحائط في المنطقة
    // الجديدة مرة واحدة عند اختلافها فقط — تغيير الساعة وحده
    // (نفس المنطقة) لا يحرّك لحظة شمسية صحيحة أصلًا.
    expect(adhanKotlin, contains('val wall: String = ""'));
    expect(adhanKotlin, contains('put("wall", wall)'));
    expect(adhanKotlin, contains('o.optString("wall")'));
    expect(adhanKotlin, contains('KEY_TZ_ID'));
    expect(adhanKotlin, contains('fun wallEpoch('));
    expect(adhanKotlin, contains('reinterpretForTimezone'));
    // إعادة التفسير قبل ترشيح المستحق والتسليح، وإلا حُذف أو
    // سُلّح بالموعد البائت نفسه.
    final rearmAt = adhanKotlin.indexOf('fun rearm(');
    final reinterpretAt = adhanKotlin.indexOf(
      'reinterpretForTimezone',
      rearmAt,
    );
    final armAt = adhanKotlin.indexOf('kept.forEach { arm(ctx, it) }', rearmAt);
    expect(rearmAt, greaterThanOrEqualTo(0));
    expect(reinterpretAt, greaterThan(rearmAt));
    expect(armAt, greaterThan(reinterpretAt));
    // مدخل سقط بعد إعادة التفسير (صلاته فاتت في المنطقة
    // الجديدة) يُلغى منبّهه القديم، وإلا أطلق بتوقيت البلد
    // السابق رغم حذفه من القائمة — ازدواج/أذان شبحي.
    expect(adhanKotlin, contains('cancelDropped'));
    // الويدجت تتقاسم نفس مواضع الصلاة البائتة وبنفس السبب:
    // مواضعها يعاد تفسير حائطها عند تغيير المنطقة قبل الرسم.
    final widgetStore = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgetStore.kt',
    ).readAsStringSync();
    final widgetRefresh = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/'
      'ThalabWidgetRefreshReceiver.kt',
    ).readAsStringSync();
    expect(widgetStore, contains('reinterpretSlotsForTimezone'));
    expect(widgetStore, contains('"wall"'));
    expect(
      widgetRefresh.indexOf('reinterpretSlotsForTimezone'),
      lessThan(widgetRefresh.indexOf('ThalabWidgetUpdater.updateAll')),
    );
    expect(
      widgetRefresh.indexOf('reinterpretSlotsForTimezone'),
      greaterThanOrEqualTo(0),
    );
  });
}
