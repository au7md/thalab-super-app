import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/adhan_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/lib_source.dart';

/// عقود شاشة الأذان المعتمدة: تصميم لكل فرض، حمولة صارمة،
/// إشعار كامل الشاشة وقفل، إيقاف عبر القناة الحالية، محتوى
/// موثّق ثلاثي بمصادره عربيًا وإنجليزيًا يثبت بعد الأذان على
/// الدعاء (بلا كتم ولا تذكير لاحق ولا إعادة أذان)،
/// صامت/مكالمة/تقليل حركة، وترجمة كاملة. سلوك المنصة الحقيقي
/// (قفل، إذن أندرويد 14) يُحكم على الهاتف؛ هنا تُثبَّت النقاط.
void main() {
  String read(String path) => libSource(path);
  final screen = read('lib/features/rafiq/adhan_screen.dart');
  final service = read('lib/core/rafiq_notifications_service.dart');
  final main = read('lib/main.dart');
  final native = read(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
  );
  final activity = read(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  );
  final manifest = read('android/app/src/main/AndroidManifest.xml');

  group('حمولة ولوحات', () {
    test('تحليل صارم: خمسة فروض ووقت موجب فقط', () {
      expect(parseAdhanPayload('adhan:fajr:123')?.prayerKey, 'fajr');
      expect(parseAdhanPayload('adhan:isha:999')?.startedMs, 999);
      expect(parseAdhanPayload('adhan:fajr_pre:123'), isNull);
      expect(parseAdhanPayload('adhan:sunrise:123'), isNull);
      expect(parseAdhanPayload('adhan:fajr:0'), isNull);
      expect(parseAdhanPayload('adhan:fajr:abc'), isNull);
      expect(parseAdhanPayload('prayer'), isNull);
      expect(parseAdhanPayload('adhan:fajr:1:2'), isNull);
    });

    test('ألوان v2 الدقيقة لكل فرض بلا حقول التصميم القديم', () {
      // الحقول القديمة محذوفة من اللوحة نهائيًا.
      for (final dead in ['starsOpacity', 'accent2', 'moon']) {
        expect(screen, isNot(contains(dead)), reason: dead);
      }
      // (سماء، قرص، توهّج وجهته، تمييز وفاتحه، حبر القرص وناعمه)
      // لكل فرض كما في محاكاة widgets-adhan-v2 بالضبط.
      final expected = <String, List<Object>>{
        'fajr': [
          [0xFF26343A, 0xFF1B272C, 0xFF12181B],
          [0xFFA8DCC9, 0xFF5CA896, 0xFF35705F],
          0x478FD0BD,
          const Alignment(1, -1),
          0xFF5CA896,
          0xFF8FD0BD,
          0xFFF4FFFB,
          0xFFD7F3E8,
        ],
        'dhuhr': [
          [0xFF34302A, 0xFF26231F, 0xFF171512],
          [0xFFF7E3A1, 0xFFD9A84E, 0xFFA9762E],
          0x47ECC987,
          const Alignment(1, -1),
          0xFFB9852F,
          0xFFECC987,
          0xFFFFFBEC,
          0xFFFFF0C4,
        ],
        'asr': [
          [0xFF382E2C, 0xFF2A2220, 0xFF191414],
          [0xFFF2C9AE, 0xFFD18A6B, 0xFF9C5F47],
          0x42EEBD9F,
          const Alignment(-1, -1),
          0xFFB96F4E,
          0xFFEEBD9F,
          0xFFFFF8F0,
          0xFFFFE7D2,
        ],
        'maghrib': [
          [0xFF2C3833, 0xFF1D2823, 0xFF141A17],
          [0xFFF7C98A, 0xFFE08A3C, 0xFFB85F22],
          0x52F0B27A,
          const Alignment(-1, -1),
          0xFFE08A3C,
          0xFFF0B27A,
          0xFFFFFAF0,
          0xFFFFE9C9,
        ],
        'isha': [
          [0xFF2E2A3D, 0xFF211E2E, 0xFF15131E],
          [0xFFCFC0EE, 0xFF9682C8, 0xFF66549C],
          0x42C3B2E8,
          const Alignment(-1, -1),
          0xFF9682C8,
          0xFFC3B2E8,
          0xFFFBF9FF,
          0xFFE6DDFB,
        ],
      };
      List<Color> colors(Object v) => [
        for (final c in v as List<int>) Color(c),
      ];
      for (final e in expected.entries) {
        final p = AdhanPalette.forKey(e.key);
        final v = e.value;
        expect(p.sky, colors(v[0]), reason: '${e.key} sky');
        expect(p.skyStops, [0, 0.52, 1], reason: '${e.key} stops');
        expect(p.disc, colors(v[1]), reason: '${e.key} disc');
        expect(p.glow, Color(v[2] as int), reason: '${e.key} glow');
        expect(p.glowAlignment, v[3], reason: '${e.key} glowAlign');
        expect(p.accent, Color(v[4] as int), reason: '${e.key} accent');
        expect(
          p.accentLight,
          Color(v[5] as int),
          reason: '${e.key} accentLight',
        );
        expect(p.discInk, Color(v[6] as int), reason: '${e.key} discInk');
        expect(p.discSoft, Color(v[7] as int), reason: '${e.key} discSoft');
        // الحبر والبطاقة والخط مشتركة بين الفروض الخمسة.
        expect(p.ink, const Color(0xFFF6ECDB), reason: '${e.key} ink');
        expect(p.muted, const Color(0xFFB9AC97), reason: '${e.key} muted');
        expect(p.card, const Color(0x12F6ECDB), reason: '${e.key} card');
        expect(p.line, const Color(0x21F6ECDB), reason: '${e.key} line');
      }
    });

    test('ساعة وعدّاد بأرقام مشرقية عربيًا وغربية إنجليزيًا', () {
      expect(adhanClock(DateTime(2026, 1, 1, 5, 13), arabic: true), '٥:١٣');
      expect(adhanClock(DateTime(2026, 1, 1, 18, 22), arabic: true), '٦:٢٢');
      expect(adhanClock(DateTime(2026, 1, 1, 12, 0), arabic: false), '12:00');
      expect(adhanElapsed(const Duration(seconds: 150), arabic: true), '٢:٣٠');
      expect(adhanElapsed(Duration.zero, arabic: true), '٠:٠٠');
    });
  });

  group('عقد المنصة', () {
    test('إشعار كامل الشاشة للفروض الخمسة لا قبل الفجر', () {
      expect(native, contains('setFullScreenIntent(open, true)'));
      expect(native, contains('ADHAN_SCREEN_PRAYERS'));
      expect(native, contains('CATEGORY_ALARM'));
      expect(manifest, contains('android.permission.USE_FULL_SCREEN_INTENT'));
      // حارس أندرويد 14 وتشخيصه وفتح إعداداته.
      expect(native, contains('canUseFullScreenIntent'));
      expect(native, contains('MANAGE_APP_USE_FULL_SCREEN_INTENT'));
    });

    test('الظهور التلقائي: قفل/إطفاء/رئيسية فقط لا داخل تطبيق', () {
      // القرار الأصلي وسبب كل حالة، والحالة المجهولة آمنة.
      expect(native, contains('object AdhanScreenVisibility'));
      for (final reason in [
        '"screen_off"',
        '"locked"',
        '"home"',
        '"inside_thalab"',
        '"other_app"',
        '"foreground_unknown"',
      ]) {
        expect(native, contains(reason), reason: reason);
      }
      // الإشعار الرئيسي والاحتياطي معًا خلف القرار المثبّت،
      // فلا مسار يفلت ويقتحم تطبيقًا آخر.
      expect(native, contains('if (withStop && showScreenAutomatically &&'));
      expect(
        native,
        contains(
          'if (showScreenAutomatically && prayerKey in ADHAN_SCREEN_PRAYERS)',
        ),
      );
      expect(
        native,
        contains('val visibility = AdhanScreenVisibility.current(this)'),
      );
      // الصوت والإشعار لا يتوقفان على القرار: محتوى الإشعار
      // وزر الإيقاف خارج شرط fullScreen.
      expect(native, contains('.setContentIntent(open)'));
      expect(native, contains('ACTION_STOP'));
      // تركيز نافذة الثعلب نفسه يمنع الظهور داخله ويُطفأ
      // عند الإيقاف المؤقت/التدمير فلا علم قديم.
      expect(activity, contains('onWindowFocusChanged'));
      expect(
        activity,
        contains('AdhanScreenVisibility.appWindowFocused = hasFocus'),
      );
      expect(
        activity,
        contains('AdhanScreenVisibility.appWindowFocused = false'),
      );
      expect(activity, contains('appActivityResumed = true'));
      expect(activity, contains('onPictureInPictureModeChanged'));
      // كشف اللانشر بوصول استخدام ممنوح يدويًا فقط، بلا
      // حفظ/تسجيل اسم حزمة، واستعلام لانشر معلن في queries.
      expect(manifest, contains('android.permission.PACKAGE_USAGE_STATS'));
      expect(manifest, contains('android.intent.category.HOME'));
      expect(native, contains('hasUsageAccess'));
      expect(native, contains('queryEvents'));
      expect(native, isNot(contains('foregroundPackage +')));
    });

    test('فوق القفل لشاشة الأذان فقط ويُطفأ عند إغلاقها', () {
      expect(activity, contains('setShowWhenLocked(on)'));
      expect(activity, contains('setTurnScreenOn(on)'));
      expect(activity, contains('FLAG_SHOW_WHEN_LOCKED'));
      expect(activity, contains('"clearAdhanLock"'));
      expect(main, contains("invokeMethod('clearAdhanLock')"));
      expect(main, contains('_adhanScreenOpen'));
    });

    test('إغلاق X يرجع لما قبل الأذان بلا كشف التطبيق ولا إيقاف صوت', () {
      // مصدر القرار أصلي لحظة وصول الحمولة: بارد، أو دافئ غير
      // مستأنف (رئيسية/تطبيق آخر/قفل)؛ داخل الثعلب يبقى داخله،
      // والدخول المقصود بلا حمولة يلغي علم الرجوع.
      expect(native, contains('var adhanBroughtTaskForward'));
      expect(native, contains('var adhanColdStart'));
      expect(
        activity,
        contains('captureOpenPayload(intent, coldStart = true)'),
      );
      expect(
        activity,
        contains('AdhanScreenVisibility.adhanColdStart = coldStart'),
      );
      expect(activity, contains('appActivityResumed ||'));
      expect(activity, contains('appInPictureInPicture'));
      // الإغلاق الأصلي: فوق القفل يُطفأ، البارد ينهي نشاطه،
      // والدافئ يرجع للخلفية حفاظًا على حالة التطبيق؛ ولا
      // يمس خدمة الأذان/إيقافها فالصوت والإشعار باقيان.
      expect(activity, contains('"closeAdhanScreen"'));
      expect(activity, contains('moveTaskToBack(true)'));
      expect(activity, contains('finish()'));
      final closeBlock = activity.substring(
        activity.indexOf('"closeAdhanScreen"'),
        activity.indexOf('else -> result.notImplemented()'),
      );
      expect(closeBlock, contains('setAdhanLockScreen(false)'));
      expect(closeBlock, isNot(contains('ACTION_STOP')));
      expect(closeBlock, isNot(contains('stopService')));
      expect(closeBlock, isNot(contains('AdhanService')));
      // Dart: الجذر والمسار فوق القشرة معًا عبر القناة نفسها،
      // والمسار يُزال بلا حركة بعد الرجوع للخلفية فلا وميض
      // رئيسية ولا شاشة أذان قديمة عند فتح مقصود لاحق.
      expect(
        "invokeMethod<bool>('closeAdhanScreen')".allMatches(main).length,
        2,
      );
      expect(main, contains('onClose: () => _closeAdhanRoute(route)'));
      expect(main, contains('navigator.removeRoute(route)'));
      // X والرجوع معالج واحد مرة واحدة، والإيقاف زرّه وحده.
      expect(screen, contains('onClose: _handleClose'));
      // الرجوع محبوس حتى طلب الإغلاق نفسه، ثم يمر رجوع
      // المالك المتحرك عند البقاء داخل التطبيق.
      expect(screen, contains('canPop: _closeRequested'));
      expect('stopAdhan()'.allMatches(screen).length, 1);
      final handleClose = screen.substring(
        screen.indexOf('void _handleClose()'),
        screen.indexOf('void _onAdhkar()'),
      );
      expect(handleClose, isNot(contains('stopAdhan')));
    });

    testWidgets('X والرجوع خروج واحد، وبلا معالج رجوع مسار عادي', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget wrap(Widget home) => MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          // ignore: deprecated_member_use
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          // ignore: deprecated_member_use
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      );
      // بمعالج إغلاق: لمس مزدوج ثم رجوع = طلب واحد فقط.
      var closes = 0;
      await tester.pumpWidget(
        wrap(
          AdhanScreen(
            prayerKey: 'fajr',
            startedAt: DateTime.now(),
            onClose: () => closes++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('adhan-close')), findsOneWidget);
      await tester.tap(find.byKey(const Key('adhan-close')));
      await tester.tap(find.byKey(const Key('adhan-close')));
      expect(closes, 1);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(closes, 1);
      // بلا معالج: X يرجع للشاشة تحتها، والرجوع النظامي كذلك
      // رغم PopScope (لا مسار محبوس).
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AdhanScreen(
                      prayerKey: 'fajr',
                      startedAt: DateTime.now(),
                    ),
                  ),
                ),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      );
      for (final useBack in [false, true]) {
        await tester.tap(find.text('افتح'));
        // تحميل المواقيت/التفضيلات غير متزامن: انتظر ظهور X
        // بمهلة محدودة بدل إطار واحد قد يسبق اكتماله.
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (find.byKey(const Key('adhan-close')).evaluate().isNotEmpty) {
            break;
          }
        }
        expect(
          find.byKey(const Key('adhan-close')),
          findsOneWidget,
          reason: 'back=$useBack',
        );
        if (useBack) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byKey(const Key('adhan-close')));
        }
        // إطارات متتابعة لحركة الرجوع (مدار الشاشة يمنع
        // pumpAndSettle): كل pump إطار واحد.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('افتح'), findsOneWidget, reason: 'back=$useBack');
        expect(find.byKey(const Key('adhan-close')), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('أذكار بمعالج مالك: طلب واحد بلا استبدال جذر', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var adhkar = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AdhanScreen(
            prayerKey: 'maghrib',
            startedAt: DateTime.now(),
            onAdhkar: () => adhkar++,
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byKey(const Key('adhan-adhkar')).evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const Key('adhan-adhkar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('adhan-adhkar')));
      await tester.tap(find.byKey(const Key('adhan-adhkar')));
      await tester.pump();
      // المالك وحده يبني القشرة والأذكار فوقها؛ الشاشة نفسها
      // لا تستبدل الجذر ولا تكرر الطلب بلمس مزدوج.
      expect(adhkar, 1);
      expect(find.byKey(const Key('adhan-adhkar')), findsOneWidget);
      expect(tester.takeException(), isNull);
      // عقد الجذر: دخول صريح يطفئ فوق القفل ولا يرجع بالمهمة
      // لما قبل الأذان (ذاك مسار X وحده)، والحمولة تفتح
      // أذكار الصلاة فوق القشرة.
      final root = main.substring(
        main.indexOf('Future<void> _openRootAdhkar'),
        main.indexOf('@override', main.indexOf('Future<void> _openRootAdhkar')),
      );
      expect(root, contains("'clearAdhanLock'"));
      expect(root, isNot(contains("'closeAdhanScreen'")));
      expect(root, contains("'adhkar:salah:\$prayerKey'"));
      expect(root, contains('_enterShellDirectly = !firstLaunch'));
    });

    test('أذان الفتح البارد مباشر بلا افتتاحية وفتح التطبيق سليم', () {
      expect(main, contains('initialAdhanPayload'));
      expect(main, contains('parseAdhanPayload(payload) != null'));
      // المنبّه الرنّان يسبق الأذان في الفتح البارد، وكلاهما
      // مباشر بلا افتتاحية.
      expect(main, contains('home: _alarmPayload != null'));
      expect(main, contains(': _adhanPayload != null'));
      expect(main, contains('onClose: _closeRootAdhan'));
      // غير الأذان يبقى لقشرة التطبيق؛ وإغلاق الجذر عند
      // البقاء داخل التطبيق يرجع لمسار الافتتاحية الطبيعي،
      // وعند تقديم الأذان للمهمة يرجع لما قبلها (العقد أعلاه).
      expect(
        main,
        contains('RafiqNotificationsService.pendingPayload = payload'),
      );
      expect(main, contains('SplashScreen('));
    });

    test('أول إيقاف من الإشعار يجعله قابلًا للمسح فورًا', () {
      expect(
        native,
        contains('finish(keepNotification = true, forceNotification = true)'),
      );
      expect(native, contains('STOP_FOREGROUND_REMOVE'));
      expect(native, contains('.setOngoing(withStop)'));
      expect(native, contains('.setAutoCancel(!withStop)'));
      expect(native, contains('.setOnlyAlertOnce(true)'));
      expect(native, contains('buildNotification(withStop = false)'));
    });

    test('حالة/إيقاف عبر قناة الأذان الحالية', () {
      expect(native, contains('"state"'));
      expect(service, contains('adhanState'));
      expect(service, contains("nativeAction('stop')"));
      expect(service, contains("nativeAction('playNow'"));
    });

    test('لا كتم ولا تذكير لاحق في الشاشة المعدلة', () {
      expect(screen, isNot(contains('onMute')));
      expect(screen, isNot(contains('onLater')));
      expect(screen, isNot(contains('adhanScreenMute')));
      expect(screen, isNot(contains('adhanScreenLater')));
      // مفاتيح آية لكل فرض القديمة محذوفة، وأزرار ما بعد
      // الأذان كما في المحاكاة.
      for (final dead in [
        'adhanScreenVerseFajr',
        'adhanScreenVerseDhuhr',
        'adhanScreenVerseAsr',
        'adhanScreenVerseMaghrib',
        'adhanScreenVerseIsha',
        'adhanScreenAfterDua',
      ]) {
        expect(screen, isNot(contains(dead)), reason: dead);
      }
      for (final k in ['adhanScreenAdhkarAfter', 'adhanScreenCompleted']) {
        expect(screen, contains(k), reason: k);
      }
      // المحتوى الموثّق ثلاثي فقط وبمصادره، عربيًا وإنجليزيًا:
      // العنكبوت ٤٥، دعاء البخاري ٦١٤، حديث متفق عليه.
      for (final k in [
        'آية تتغير كل أذان',
        'إِنَّ الصَّلَاةَ تَنْهَىٰ عَنِ الْفَحْشَاءِ وَالْمُنكَرِ',
        'سورة العنكبوت · الآية ٤٥',
        'دعاء بعد الأذان',
        'اللهم ربَّ هذه الدعوة التامة، والصلاة القائمة',
        'رواه البخاري · ٦١٤',
        'حديث يتغير كل أذان',
        'أحبُّ الأعمال إلى الله: الصلاةُ على وقتِها',
        'متفق عليه · البخاري ٥٢٧ ومسلم ٨٥',
        'A verse that changes with each adhan',
        'prayer prohibits immorality and wrongdoing',
        'Surah Al-Ankabut · Verse 45',
        'Dua after the adhan',
        'Lord of this perfect call and established',
        'Narrated by Al-Bukhari · 614',
        'A hadith that changes with each adhan',
        'most beloved deeds to Allah',
        'Agreed upon · Al-Bukhari 527 and Muslim 85',
      ]) {
        expect(screen, contains(k), reason: k);
      }
      // أذكار بعد الصلاة هي قسم salah نفسه (adhkar:salah).
      expect(screen, contains("initialCategoryKey: 'salah'"));
    });

    test('صامت ومكالمة وتركيز صوت لا يكسرون الأذان', () {
      expect(native, contains('waitingSilent'));
      expect(native, contains('MODE_IN_CALL'));
      expect(native, contains('focusMuted'));
      expect(native, contains('applyEffectiveVolume'));
      expect(screen, contains('adhanScreenSilent'));
      expect(screen, contains('adhanScreenCallMuted'));
    });

    test('إعادة تشغيل/تحديث/منبّه قديم', () {
      // قائمة المنبهات تُحفظ commit ومداخل قديمة بلا حقول الشاشة
      // تُقرأ optString، ومنبّه فات بأكثر من 10 دقائق لا يُشغَّل.
      expect(native, contains('.commit()'));
      expect(native, contains('o.optString("prayerName")'));
      expect(native, contains('stale adhan alarm ignored'));
      expect(manifest, contains('AdhanBootReceiver'));
    });

    test('لا مؤذنين محذوفين عادوا مع نسخ AdhanSystem', () {
      for (final dead in [
        'catalog_minshawi',
        'catalog_ibrahim_jabr',
        'catalog_naji_qazzaz',
        'catalog_yasser_dosari',
      ]) {
        expect(native, isNot(contains(dead)), reason: dead);
      }
      expect(native, contains('units/final-audit'));
    });

    test('تقليل الحركة يوقف الدخول المتدرج', () {
      expect(screen, contains('disableAnimations'));
      expect(screen, contains('_reduceMotion'));
    });

    test('بلا خطوط صفراء ولا قصّ نص في الشاشة كلها', () {
      // الشاشة تُدفع بلا Scaffold: Material شفاف وإلغاء
      // زخرفة النص صراحة، ولا ellipsis يقصّ موقعًا/مؤذنًا.
      expect(screen, contains('MaterialType.transparency'));
      expect(screen, contains('TextDecoration.none'));
      expect(screen, isNot(contains('TextOverflow.ellipsis')));
      expect(screen, isNot(contains("Key('adhan-progress-track')")));
      expect(screen, isNot(contains("Key('adhan-wave')")));
    });

    test('مدار الشمس: بلا نداء ولا موجة ولا عدّاد وقبلة أسطوانية', () {
      expect(screen, contains("Key('adhan-orbit')"));
      expect(screen, contains("Key('adhan-qibla')"));
      expect(screen, contains('QiblaScreen'));
      expect(screen, contains('qiblaDegrees'));
      expect(screen, isNot(contains('adhanScreenPhrase')));
      expect(screen, isNot(contains('adhanScreenRemains')));
      expect(screen, contains("AdhanDayTime('sunrise', pt.sunrise)"));
      expect(screen, contains('l10n.prayerSunrise'));
      // Cairo رسمي وReadex Pro في الإعدادات، والإسكندرية محذوف.
      final pubspec = read('pubspec.yaml');
      expect(pubspec, contains('family: Cairo'));
      expect(pubspec, isNot(contains('family: Alexandria')));
      expect(pubspec, contains('family: Readex Pro'));
      expect(main, contains('_withAppFont'));
    });

    test('مدار الشمس: قياسات متجاوبة بلا فراغ ولا تمرير', () {
      for (final k in [
        '_AdhanMetrics.of',
        "Key('adhan-orbit')",
        "Key('adhan-verse-card')",
        "Key('adhan-qibla')",
        'contentH',
        'orbit',
        'AnimatedSwitcher',
        '_reveal(',
        '1.15 : 1.3',
      ]) {
        expect(screen, contains(k), reason: k);
      }
      // سقف بطاقة المحتوى ١٩٠ وخلايا القصير جدًا ٤٨ بالضبط.
      expect(screen, contains('math.min(190.0, remaining - orbit)'));
      expect(screen, matches(RegExp(r'veryCompact\s*\?\s*48\.0')));
      expect(screen, isNot(contains('verseH')));
      expect(screen, isNot(contains('SingleChildScrollView')));
      expect(screen, isNot(contains('ListView')));
    });
  });

  group('ترجمة', () {
    test('مفاتيح الشاشة موجودة عربيًا وإنجليزيًا', () {
      final ar = jsonDecode(read('lib/l10n/app_ar.arb')) as Map;
      final en = jsonDecode(read('lib/l10n/app_en.arb')) as Map;
      final keys = ar.keys.where((k) => '$k'.startsWith('adhan')).toList();
      // العدد الدقيق بعد حذف مفاتيح adhanScreen الميتة الثمانية
      // في تنظيف المهملات (كان 28 قبل الحذف).
      expect(keys.length, 20);
      for (final k in keys) {
        expect(en.containsKey(k), isTrue, reason: '$k missing in en');
      }
    });
  });

  group('واجهة', () {
    // التاريخ مقصود: ٢٠٢٦-٠١-٠٢ يبعد ٧٣٢ يومًا عن ٢٠٢٤،
    // ففهرس المحتوى (٧٣٢×٥+ترتيب الفرض)%٣ يجعل الفجر على
    // آية العنكبوت (٠) والظهر على الدعاء (١) والعصر على
    // الحديث (٢)، فيُختبر الثلاثي كله بلا تخمين.
    AdhanScreenData data(String key) => AdhanScreenData(
      prayerKey: key,
      prayerTime: DateTime(2026, 1, 2, 5, 13),
      muezzinName: 'إسلام صبحي',
      locationLabel: 'القاهرة، مصر',
      dayTimes: [
        AdhanDayTime('fajr', DateTime(2026, 1, 2, 5, 13)),
        AdhanDayTime('sunrise', DateTime(2026, 1, 2, 6, 42)),
        for (final k in adhanScreenPrayerKeys.skip(1))
          AdhanDayTime(k, DateTime(2026, 1, 2, 5, 13)),
      ],
      nextKey: 'dhuhr',
      nextTime: DateTime(2026, 1, 2, 11, 53),
    );

    Widget app(Widget child, Locale locale, {double textScale = 1}) =>
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          locale: locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: child),
        );

    testWidgets('فجر عربي: مدار الشمس والمؤذن والأزرار', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          AdhanScreenView(
            data: data('fajr'),
            elapsed: const Duration(seconds: 30),
            total: const Duration(seconds: 150),
            running: true,
            finished: false,
            muted: false,
            silent: false,
            callMuted: false,
            onStopReplay: () {},
            onAdhkar: () {},
            onClose: () {},
          ),
          const Locale('ar'),
        ),
      );
      await tester.pump();
      expect(find.text('الفجر'), findsWidgets);
      // فترة الفجر تحمل العبارة داخل نصّها الكامل.
      expect(find.textContaining('الصلاة خير من النوم'), findsOneWidget);
      expect(find.text('٥:١٣'), findsWidgets);
      expect(find.text('إيقاف الأذان'), findsOneWidget);
      // محتوى هذا التاريخ للفجر: آية العنكبوت ٤٥ بمصدرها.
      expect(find.text('آية تتغير كل أذان'), findsOneWidget);
      expect(
        find.textContaining(
          'إِنَّ الصَّلَاةَ تَنْهَىٰ عَنِ الْفَحْشَاءِ وَالْمُنكَرِ',
        ),
        findsOneWidget,
      );
      expect(find.text('سورة العنكبوت · الآية ٤٥'), findsOneWidget);
      expect(find.text('كتم الصوت'), findsNothing);
      expect(find.text('ذكّرني لاحقًا'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('عشاء إنجليزي صامت بلا فيض على شاشة صغيرة', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          AdhanScreenView(
            data: data('isha'),
            elapsed: const Duration(seconds: 10),
            total: const Duration(seconds: 150),
            running: true,
            finished: false,
            muted: false,
            silent: true,
            callMuted: false,
            onStopReplay: () {},
            onAdhkar: () {},
            onClose: () {},
          ),
          const Locale('en'),
        ),
      );
      await tester.pump();
      expect(find.text('Stop adhan'), findsOneWidget);
      expect(find.textContaining('silent'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('إنجليزي: المحتوى الثلاثي كله بشاراته ومصادره', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // تاريخ البيانات يجعل فجر/ظهر/عصر على الآية/الدعاء/
      // الحديث بالترتيب، فتُرى الإنجليزية للثلاثة فعلًا.
      for (final (key, badge, snippet, source) in [
        (
          'fajr',
          'A verse that changes with each adhan',
          'prayer prohibits immorality and wrongdoing',
          'Surah Al-Ankabut · Verse 45',
        ),
        (
          'dhuhr',
          'Dua after the adhan',
          'perfect call',
          'Narrated by Al-Bukhari · 614',
        ),
        (
          'asr',
          'A hadith that changes with each adhan',
          'most beloved deeds to Allah',
          'Agreed upon · Al-Bukhari 527 and Muslim 85',
        ),
      ]) {
        await tester.pumpWidget(
          app(
            AdhanScreenView(
              data: data(key),
              elapsed: const Duration(seconds: 30),
              total: const Duration(seconds: 150),
              running: true,
              finished: false,
              muted: false,
              silent: false,
              callMuted: false,
              onStopReplay: () {},
              onAdhkar: () {},
              onClose: () {},
            ),
            const Locale('en'),
          ),
        );
        // إتمام تبديل البطاقة (٣٥٠ms) حتى لا يبقى المحتوى السابق.
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text(badge), findsOneWidget, reason: key);
        expect(find.textContaining(snippet), findsOneWidget, reason: key);
        expect(find.text(source), findsOneWidget, reason: key);
        // لا شارة ولا مصدر عربي يتسرّب للواجهة الإنجليزية.
        expect(find.text('آية تتغير كل أذان'), findsNothing, reason: key);
        expect(
          find.text('سورة العنكبوت · الآية ٤٥'),
          findsNothing,
          reason: key,
        );
        expect(tester.takeException(), isNull, reason: key);
      }
    });

    testWidgets('بعد الأذان: دعاء وأزراره بلا صلاة تالية', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var adhkar = 0;
      await tester.pumpWidget(
        app(
          AdhanScreenView(
            data: data('maghrib'),
            elapsed: const Duration(seconds: 150),
            total: const Duration(seconds: 150),
            running: false,
            finished: true,
            muted: false,
            silent: false,
            callMuted: false,
            onStopReplay: () {},
            onAdhkar: () => adhkar++,
            onClose: () {},
          ),
          const Locale('ar'),
        ),
      );
      await tester.pump();
      // النص الفعلي بعد الانتهاء: حالة الاكتمال بجانب المؤذن،
      // والبطاقة ثابتة على دعاء بعد الأذان بشارته ومصدره.
      expect(find.text('اكتمل الأذان'), findsOneWidget);
      expect(find.text('دعاء بعد الأذان'), findsOneWidget);
      expect(
        find.textContaining('اللهم ربَّ هذه الدعوة التامة'),
        findsOneWidget,
      );
      expect(find.text('رواه البخاري · ٦١٤'), findsOneWidget);
      expect(find.text('إيقاف الأذان'), findsNothing);
      // الإغلاق إكس علوي فقط بتسمية دلالية، بلا نص سفلي.
      expect(find.bySemanticsLabel('إغلاق شاشة الأذان'), findsOneWidget);
      expect(find.text('إغلاق'), findsNothing);
      expect(find.text('إعادة الأذان'), findsNothing);
      expect(find.text('أذكار بعد الصلاة'), findsOneWidget);
      expect(find.textContaining('الصلاة التالية'), findsNothing);
      await tester.tap(find.text('أذكار بعد الصلاة'));
      expect(adhkar, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('بلا Scaffold: لا خطوط ولا قصّ وشريط كامل العرض', (
      tester,
    ) async {
      // كما على الهاتف فعلًا: الشاشة مدفوعة فوق غيرها بلا
      // Scaffold حولها، وبأسماء طويلة كانت تُقصّ بنقاط.
      final longData = AdhanScreenData(
        prayerKey: 'dhuhr',
        prayerTime: DateTime(2026, 1, 1, 11, 53),
        muezzinName: 'عبد الباسط عبد الصمد',
        locationLabel: 'القاهرة، مصر',
        dayTimes: [
          AdhanDayTime('fajr', DateTime(2026, 1, 1, 5, 13)),
          AdhanDayTime('sunrise', DateTime(2026, 1, 1, 6, 42)),
          for (final k in adhanScreenPrayerKeys.skip(1))
            AdhanDayTime(k, DateTime(2026, 1, 1, 11, 53)),
        ],
        nextKey: 'asr',
        nextTime: DateTime(2026, 1, 1, 14, 40),
      );
      Widget bare() => MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          // ignore: deprecated_member_use
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          // ignore: deprecated_member_use
          GlobalCupertinoLocalizations.delegate,
        ],
        home: AdhanScreenView(
          data: longData,
          elapsed: const Duration(seconds: 11),
          total: const Duration(seconds: 244),
          running: true,
          finished: false,
          muted: false,
          silent: true,
          callMuted: false,
          onStopReplay: () {},
          onAdhkar: () {},
          onClose: () {},
        ),
      );
      for (final size in [const Size(375, 812), const Size(320, 568)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(bare());
        await tester.pump();
        expect(find.text('القاهرة، مصر'), findsOneWidget);
        expect(find.text('عبد الباسط عبد الصمد'), findsOneWidget);
        expect(find.text('الظهر'), findsWidgets);
        expect(find.text('الشروق'), findsOneWidget);
        // لا نص مقصوص بنقاط في أي مكان بالشاشة.
        for (final t in tester.widgetList<Text>(find.byType(Text))) {
          expect(t.overflow, isNot(TextOverflow.ellipsis), reason: t.data);
        }
        // زخرفة النص ملغاة فوق الشاشة كلها (لا خط أصفر).
        final styles = tester.widgetList<DefaultTextStyle>(
          find.ancestor(
            of: find.byKey(const Key('adhan-location')),
            matching: find.byType(DefaultTextStyle),
          ),
        );
        expect(
          styles.any((w) => w.style.decoration == TextDecoration.none),
          isTrue,
        );
        // الشاشة ترث خط التطبيق المختار من الثيم.
        expect(styles, isNotEmpty);
        expect(
          find.ancestor(
            of: find.byKey(const Key('adhan-location')),
            matching: find.byType(Material),
          ),
          findsWidgets,
        );
        // مدار الشمس حاضر، وبلا عبارة نداء ولا موجة. حجمه
        // بمقياسه: أكبر من ١٨٠ عند ٣٧٥، و١٦٠ فأكثر عند ٣٢٠
        // القصير (١٦١٫٢٤ بالقياسات الحالية) بلا قصّ.
        expect(find.text('حيّ على الصلاة، حيّ على الفلاح'), findsNothing);
        final orbit = tester.getSize(find.byKey(const Key('adhan-orbit')));
        if (size.width > 340) {
          expect(orbit.width, greaterThan(180), reason: '$size');
        } else {
          expect(orbit.width, greaterThanOrEqualTo(160), reason: '$size');
        }
        expect(orbit.height, orbit.width, reason: '$size');
        expect(find.byKey(const Key('adhan-qibla')), findsOneWidget);
        // القبلة أسطوانية بارزة كما في فكرة ٥ (١١٨ عرضًا)
        // وباسمها ودرجتها، بجانب إيقاف أحمر خفيف وفوق
        // أذكار عريضة، وبلا إغلاق سفلي.
        final qibla = tester.getSize(find.byKey(const Key('adhan-qibla')));
        expect(qibla.width, 118);
        expect(qibla.height, greaterThanOrEqualTo(48));
        expect(find.text('القبلة · ١٣٦°'), findsOneWidget);
        final stop = tester.getRect(find.byKey(const Key('adhan-stop')));
        final adhkar = tester.getRect(find.byKey(const Key('adhan-adhkar')));
        expect(
          stop.top,
          tester.getRect(find.byKey(const Key('adhan-qibla'))).top,
        );
        expect(adhkar.top, greaterThan(stop.bottom));
        expect(adhkar.width, greaterThan(stop.width));
        // الموقع وX متطرفان لنهاية الشريط ومحاذيان لحافة
        // المحتوى نفسها، بلا فراغ متجمع بعدهما، ومركزاهما
        // على خط واحد.
        final close = tester.getRect(find.byKey(const Key('adhan-close')));
        final closeCircle = tester.getRect(
          find.byKey(const Key('adhan-close-circle')),
        );
        final locationCapsule = tester.getRect(
          find.byKey(const Key('adhan-location-capsule')),
        );
        expect(close.left, adhkar.left, reason: '$size');
        expect(closeCircle.left, close.left + 4, reason: '$size');
        expect(locationCapsule.left - close.right, 10, reason: '$size');
        expect(locationCapsule.center.dy, closeCircle.center.dy);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('مصفوفة مقاسات: قصير وطويل عربي جارٍ وإنجليزي منتهٍ', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      for (final size in [
        const Size(320, 568),
        const Size(360, 640),
        const Size(375, 812),
        const Size(412, 915),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        // عربي جارٍ (فجر) في كل مقاس.
        await tester.pumpWidget(
          app(
            AdhanScreenView(
              data: data('fajr'),
              elapsed: const Duration(seconds: 30),
              total: const Duration(seconds: 150),
              running: true,
              finished: false,
              muted: false,
              silent: false,
              callMuted: false,
              onStopReplay: () {},
              onAdhkar: () {},
              onClose: () {},
            ),
            const Locale('ar'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text('إيقاف الأذان'), findsOneWidget, reason: '$size');
        expect(
          find.textContaining('الصلاة خير من النوم'),
          findsOneWidget,
          reason: '$size',
        );
        // المواقيت الستة كلها حاضرة بخلايا مريحة الارتفاع.
        for (final k in [
          'fajr',
          'sunrise',
          'dhuhr',
          'asr',
          'maghrib',
          'isha',
        ]) {
          final cell = find.byKey(ValueKey<String>('adhan-day-$k'));
          expect(cell, findsOneWidget, reason: '$size $k');
          expect(tester.getSize(cell).height, greaterThanOrEqualTo(48));
        }
        // بطاقة الآية بحجم محتواها حتى على أطول شاشة.
        final verse = tester.getSize(find.byKey(const Key('adhan-verse-card')));
        expect(verse.height, lessThanOrEqualTo(190), reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size ar');

        // إنجليزي منتهٍ (دعاء طويل وزرّان) في المقاس نفسه.
        await tester.pumpWidget(
          app(
            AdhanScreenView(
              data: data('isha'),
              elapsed: const Duration(seconds: 150),
              total: const Duration(seconds: 150),
              running: false,
              finished: true,
              muted: false,
              silent: false,
              callMuted: false,
              onStopReplay: () {},
              onAdhkar: () {},
              onClose: () {},
            ),
            const Locale('en'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(
          find.text('Adhkar after prayer'),
          findsOneWidget,
          reason: '$size',
        );
        expect(find.text('Adhan complete'), findsWidgets);
        expect(find.textContaining('perfect call'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$size en');
      }
    });

    testWidgets('خط كبير: ١٫٣ مريح و٢٫٠ قصير بلا فيض ولا تمرير', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      for (final (size, scale) in [
        (const Size(375, 812), 1.3),
        (const Size(412, 915), 1.3),
        (const Size(320, 568), 2.0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          app(
            AdhanScreenView(
              data: data('maghrib'),
              elapsed: const Duration(seconds: 45),
              total: const Duration(seconds: 180),
              running: true,
              finished: false,
              muted: false,
              silent: true,
              callMuted: false,
              onStopReplay: () {},
              onAdhkar: () {},
              onClose: () {},
            ),
            const Locale('ar'),
            textScale: scale,
          ),
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(
          find.text('إيقاف الأذان'),
          findsOneWidget,
          reason: '$size x$scale',
        );
        expect(find.textContaining('الهاتف صامت'), findsOneWidget);
        expect(find.byType(Scrollable), findsNothing);
        expect(tester.takeException(), isNull, reason: '$size x$scale');
      }
    });

    testWidgets('هرمية طويلة: الوقت ٤٨ فأكثر والاسم ١٦ في قلب المدار', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          AdhanScreenView(
            data: data('dhuhr'),
            elapsed: const Duration(seconds: 20),
            total: const Duration(seconds: 150),
            running: true,
            finished: false,
            muted: false,
            silent: false,
            callMuted: false,
            onStopReplay: () {},
            onAdhkar: () {},
            onClose: () {},
          ),
          const Locale('ar'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      // الهرمية المعتمدة: الوقت هو البطل (٤٨ فأكثر) واسم
      // الفرض فوقه هادئ بحجم ١٦ بالضبط.
      final name = tester.widget<Text>(
        find.byKey(const Key('adhan-prayer-name')),
      );
      expect(name.style!.fontSize, 16);
      final time = tester.widget<Text>(
        find.byKey(const Key('adhan-prayer-time')),
      );
      expect(time.style!.fontSize, greaterThanOrEqualTo(48));
      expect(time.style!.fontSize, greaterThan(name.style!.fontSize!));
      expect(find.text('حيّ على الصلاة، حيّ على الفلاح'), findsNothing);
      expect(find.byKey(const Key('adhan-orbit')), findsOneWidget);
      expect(find.byKey(const Key('adhan-qibla')), findsOneWidget);
      expect(find.text('أذكار بعد الصلاة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
