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
    expect(called, containsAll(<String>['savePrayers']));
    expect(called, isNot(contains('saveVerse')));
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
    // القيمة الخاصة لازم تتطابق حرفيًا بين الطرفين، وإلا وقع
    // الافتراضي على مسار ملف غير موجود بدل نغمة النظام صراحة.
    expect(service, contains("kNativeDefaultSound = '__default__'"));
    expect(adhanKotlin, contains('DEFAULT_SOUND = "__default__"'));
    expect(adhanKotlin, contains('muezzin == DEFAULT_SOUND'));
    // والمعاينة في مركز الإشعارات تمر بنفس التحويل لا بقيمة فارغة.
    final hub = File('lib/features/rafiq/notifications_hub_screen.dart')
        .readAsStringSync();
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
    // 18 مؤذنًا مدمجًا: خريطة Kotlin تطابق كتالوج Dart.
    expect(adhanKotlin,
        contains('"catalog_abdul_basit" to "abdul_basit_abdul_samad"'));
    expect(adhanKotlin,
        contains('"catalog_fajr_islam_sobhi" to "fajr_islam_sobhi"'));
    expect(
        '"catalog_'.allMatches(adhanKotlin).length, greaterThanOrEqualTo(18));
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
    final hub = File('lib/features/rafiq/notifications_hub_screen.dart')
        .readAsStringSync();
    expect(hub, contains("mimeType: 'audio/*'"));
    expect(hub, contains('Vault2Picker.pick'));
    // سقف الحجم يُفرض في الطرف الأصلي قبل النسخ للكاش وأثناءه.
    expect(hub, contains('maxBytes: UserAdhanSounds.maxBytes'));
    final pickerKotlin =
        File('android/app/src/main/kotlin/com/au7md/thalab_app/Vault2Picker.kt')
            .readAsStringSync();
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
        adhanKotlin, contains('preparedDurationMs.toLong() * repeatRemaining'));
    // قناة الوسائط USAGE_MEDIA (STREAM_MUSIC) خيارًا، والإشعارات
    // افتراضيًا كما هي؛ والمفتاحان يقرأهما الأصلي من تفضيلات
    // Flutter بنفس اسمي Dart ويسافران في النسخ الاحتياطي.
    expect(adhanKotlin, contains('AudioAttributes.USAGE_MEDIA'));
    expect(adhanKotlin, contains('AudioAttributes.USAGE_NOTIFICATION'));
    expect(adhanKotlin, contains('"flutter.adhan_media_channel"'));
    expect(adhanKotlin, contains('"flutter.adhan_volume_key_stop"'));
    expect(adhanKotlin, contains('AudioManager.STREAM_MUSIC'));
    final hub = File('lib/features/rafiq/notifications_hub_screen.dart')
        .readAsStringSync();
    expect(hub, contains("'adhan_media_channel'"));
    expect(hub, contains("'adhan_volume_key_stop'"));
    final backup = File('lib/core/backup_prefs.dart').readAsStringSync();
    expect(backup, contains("'adhan_media_channel'"));
    expect(backup, contains("'adhan_volume_key_stop'"));
  });

  test('الأذان يُسلَّح قبل إشعارات قبل/بعد وبلا إلغاء مبكر', () {
    // بلاغ العصر: تنبيه «قبل» وصل والأذان لا. السبب سباق
    // مزامنة: إلغاء المنبهات أولًا ثم مئات إشعارات قبل إعادة
    // تسليحها. العقد: تسليح الأصلي يسبق إلغاء إشعارات
    // الإضافة، ولا إلغاء أصلي إلا عند إطفاء الرئيسي.
    final nativeAt = service.indexOf('await _nativeSchedule(nativeEntries);');
    final pluginCancelAt =
        service.indexOf('await _plugin.cancelAll();', nativeAt);
    expect(nativeAt, greaterThan(0));
    expect(pluginCancelAt, greaterThan(nativeAt));
    expect(service, contains('adhanEntryDue(adhanAt, DateTime.now())'));
    expect(service, contains('kAdhanRescueGrace = Duration(seconds: 90)'));
    expect(adhanKotlin, contains('RESCUE_GRACE_MS = 90_000L'));
    // فشل تسليح منبّه لا يسقط بقية الصلوات.
    expect(adhanKotlin, contains('setExactAndAllowWhileIdle'));
    expect(adhanKotlin, contains('setAndAllowWhileIdle'));
  });

  test('تسليح بلا فجوة وسلسلة إعادة تسليح واحتياطي مسموع', () {
    // الجديد يُسلَّح قبل إلغاء القديم غير الموجود فيه فقط.
    final sched = adhanKotlin.indexOf('fun schedule(ctx: Context');
    final armAt = adhanKotlin.indexOf('future.forEach { arm(ctx, it) }', sched);
    final staleAt =
        adhanKotlin.indexOf('old.filter { it.id !in newIds }', sched);
    expect(armAt, greaterThan(sched));
    expect(staleAt, greaterThan(armAt));
    expect(adhanKotlin, contains('.sortedBy { it.whenMs }'));
    expect(adhanKotlin, contains('.distinctBy { it.id }'));
    // كل إطلاق يعيد تسليح الباقي عدا نفسه: صلاة وصلاة بلا انقطاع.
    expect(
        adhanKotlin,
        contains(
            'AdhanScheduler.rearm(context, exceptId = intent.getIntExtra("id", -1))'));
    // منع خدمة الأذان لا يعني تنبيهًا صامتًا.
    expect(adhanKotlin, contains('thalab_adhan_fallback_v2'));
    expect(adhanKotlin, contains('RingtoneManager.TYPE_ALARM'));
    // Dart: التسليح قبل الودجات والهجرة والتنظيف، ومحاولة ثانية
    // مع تحقق من عدد المُسلَّح.
    final nativeAt = service.indexOf('await _nativeSchedule(nativeEntries);');
    expect(service.indexOf('await pushWidgetPrayers', nativeAt),
        greaterThan(nativeAt));
    expect(service, contains('adhanSlotId(date, key)'));
    expect(service, contains('armed == entries.length'));
  });
}
