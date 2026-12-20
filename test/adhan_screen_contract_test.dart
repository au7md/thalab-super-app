import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/adhan_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// عقود شاشة الأذان المعتمدة: تصميم لكل فرض، حمولة صارمة،
/// إشعار كامل الشاشة وقفل، إيقاف عبر القناة الحالية، آية لكل
/// فرض ودعاء بعد الأذان (بلا كتم ولا تذكير لاحق ولا إعادة أذان)،
/// صامت/مكالمة/تقليل حركة، وترجمة كاملة. سلوك المنصة الحقيقي
/// (قفل، إذن أندرويد 14) يُحكم على الهاتف؛ هنا تُثبَّت النقاط.
void main() {
  String read(String path) => File(path).readAsStringSync();
  final screen = read('lib/features/rafiq/adhan_screen.dart');
  final service = read('lib/core/rafiq_notifications_service.dart');
  final main = read('lib/main.dart');
  final native = read(
      'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt');
  final activity = read(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt');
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

    test('ألوان المحاكاة المعتمدة لكل فرض', () {
      expect(AdhanPalette.forKey('fajr').sky.first,
          const Color(0xFF141F38));
      expect(AdhanPalette.forKey('fajr').accent, const Color(0xFFEEBD8A));
      expect(AdhanPalette.forKey('fajr').starsOpacity, 0.9);
      expect(AdhanPalette.forKey('dhuhr').sky.first,
          const Color(0xFF8FC7E8));
      expect(AdhanPalette.forKey('dhuhr').starsOpacity, 0);
      expect(AdhanPalette.forKey('asr').accent2, const Color(0xFFC07C2E));
      expect(AdhanPalette.forKey('maghrib').sky.last,
          const Color(0xFFEDA35F));
      expect(AdhanPalette.forKey('isha').starsOpacity, 1);
      expect(AdhanPalette.forKey('isha').moon, isTrue);
      expect(AdhanPalette.forKey('dhuhr').moon, isFalse);
    });

    test('ساعة وعدّاد بأرقام مشرقية عربيًا وغربية إنجليزيًا', () {
      expect(adhanClock(DateTime(2026, 1, 1, 5, 13), arabic: true),
          '٥:١٣');
      expect(adhanClock(DateTime(2026, 1, 1, 18, 22), arabic: true),
          '٦:٢٢');
      expect(adhanClock(DateTime(2026, 1, 1, 12, 0), arabic: false),
          '12:00');
      expect(adhanElapsed(const Duration(seconds: 150), arabic: true),
          '٢:٣٠');
      expect(adhanElapsed(Duration.zero, arabic: true), '٠:٠٠');
    });
  });

  group('عقد المنصة', () {
    test('إشعار كامل الشاشة للفروض الخمسة لا قبل الفجر', () {
      expect(native, contains('setFullScreenIntent(open, true)'));
      expect(native, contains('ADHAN_SCREEN_PRAYERS'));
      expect(native, contains('CATEGORY_ALARM'));
      expect(manifest,
          contains('android.permission.USE_FULL_SCREEN_INTENT'));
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
      expect(
          native,
          contains(
              'if (withStop && showScreenAutomatically &&'));
      expect(
          native,
          contains(
              'if (showScreenAutomatically && prayerKey in ADHAN_SCREEN_PRAYERS)'));
      expect(native, contains('val visibility = AdhanScreenVisibility.current(this)'));
      // الصوت والإشعار لا يتوقفان على القرار: محتوى الإشعار
      // وزر الإيقاف خارج شرط fullScreen.
      expect(native, contains('.setContentIntent(open)'));
      expect(native, contains('ACTION_STOP'));
      // تركيز نافذة الثعلب نفسه يمنع الظهور داخله ويُطفأ
      // عند الإيقاف المؤقت/التدمير فلا علم قديم.
      expect(activity, contains('onWindowFocusChanged'));
      expect(activity, contains('AdhanScreenVisibility.appWindowFocused = hasFocus'));
      expect(activity, contains('AdhanScreenVisibility.appWindowFocused = false'));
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
      // آية لكل فرض ودعاء بعد الأذان وأزراره كما في المحاكاة.
      for (final k in [
        'adhanScreenVerseFajr',
        'adhanScreenVerseDhuhr',
        'adhanScreenVerseAsr',
        'adhanScreenVerseMaghrib',
        'adhanScreenVerseIsha',
        'adhanScreenAfterDua',
        'adhanScreenAdhkarAfter',
        'adhanScreenCloseShort',
        'adhanScreenCompleted',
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

    test('تقليل الحركة يوقف الموجة', () {
      expect(screen, contains('disableAnimations'));
      expect(screen, contains('_waveAnimating'));
    });

    test('بلا خطوط صفراء ولا قصّ نص في الشاشة كلها', () {
      // الشاشة تُدفع بلا Scaffold: Material شفاف وإلغاء
      // زخرفة النص صراحة، ولا ellipsis يقصّ موقعًا/مؤذنًا.
      expect(screen, contains('MaterialType.transparency'));
      expect(screen, contains('TextDecoration.none'));
      expect(screen, isNot(contains('TextOverflow.ellipsis')));
      expect(screen, contains("Key('adhan-progress-track')"));
      expect(screen, contains("Key('adhan-wave')"));
    });

    test('عبارة النداء حبة مستقلة لا لاصقة في اسم الفرض', () {
      expect(screen, contains("Key('adhan-call-phrase')"));
      expect(screen, contains('_callPhrase(p, l10n, d.prayerKey)'));
      // العبارة تُبنى مرة واحدة فقط داخل الحبة.
      expect('adhanScreenPhrase'.allMatches(screen).length, 2);
      // v4: الخطوط والمعينات خارج الحبة، ست خلايا بالشروق،
      // موجة ١٦ عمودًا، وعدّاد يتبقّى في المنتصف.
      expect(screen, contains('Expanded(child: line(true))'));
      expect(screen, contains("AdhanDayTime('sunrise', pt.sunrise)"));
      expect(screen, contains('l10n.prayerSunrise'));
      expect(screen, contains('i < 16'));
      expect(screen, contains('adhanScreenRemains'));
    });

    test('إعادة البناء: قياسات متجاوبة وبطاقات مترابطة بلا فراغ', () {
      // قياسات من الارتفاع والعرض ومقياس الخط معًا، وبطاقة
      // آية بحجم محتواها لا تتمدد، ومشهد صغير متمركز،
      // وبطاقة جارٍ الآن واحدة، وشريط مواقيت واحد.
      for (final k in [
        '_AdhanMetrics.of',
        "Key('adhan-scene')",
        "Key('adhan-now-card')",
        "Key('adhan-verse-card')",
        "Key('adhan-day-times')",
        'verseH',
        'phraseSize',
        'AnimatedSwitcher',
        '_reveal(',
        '1.15 : 1.3',
      ]) {
        expect(screen, contains(k), reason: k);
      }
      // اسم الفرض لم يعد ضخمًا ولا تمرير يخفي الفيض.
      expect(screen, isNot(contains('fontSize: 50')));
      expect(screen, isNot(contains('SingleChildScrollView')));
      expect(screen, isNot(contains('ListView')));
    });
  });

  group('ترجمة', () {
    test('مفاتيح الشاشة موجودة عربيًا وإنجليزيًا', () {
      final ar = jsonDecode(read('lib/l10n/app_ar.arb')) as Map;
      final en = jsonDecode(read('lib/l10n/app_en.arb')) as Map;
      final keys =
          ar.keys.where((k) => '$k'.startsWith('adhan')).toList();
      expect(keys.length, greaterThanOrEqualTo(40));
      for (final k in keys) {
        expect(en.containsKey(k), isTrue, reason: '$k missing in en');
      }
    });
  });

  group('واجهة', () {
    AdhanScreenData data(String key) => AdhanScreenData(
          prayerKey: key,
          prayerTime: DateTime(2026, 1, 1, 5, 13),
          muezzinName: 'إسلام صبحي',
          locationLabel: 'القاهرة، مصر',
          dayTimes: [
            AdhanDayTime('fajr', DateTime(2026, 1, 1, 5, 13)),
            AdhanDayTime('sunrise', DateTime(2026, 1, 1, 6, 42)),
            for (final k in adhanScreenPrayerKeys.skip(1))
              AdhanDayTime(k, DateTime(2026, 1, 1, 5, 13)),
          ],
          nextKey: 'dhuhr',
          nextTime: DateTime(2026, 1, 1, 11, 53),
        );

    Widget app(Widget child, Locale locale, {double textScale = 1}) =>
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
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

    testWidgets('فجر عربي: عبارة الفجر والمؤذن والأزرار', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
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
      ));
      await tester.pump();
      expect(find.text('الفجر'), findsWidgets);
      expect(find.text('الصلاة خيرٌ من النوم'), findsOneWidget);
      expect(find.text('٥:١٣'), findsWidgets);
      expect(find.text('إيقاف الأذان'), findsOneWidget);
      expect(find.text('من القرآن الكريم'), findsOneWidget);
      expect(find.textContaining('وَقُرْآنَ الْفَجْرِ'), findsOneWidget);
      expect(find.text('سورة الإسراء · الآية ٧٨'), findsOneWidget);
      expect(find.text('كتم الصوت'), findsNothing);
      expect(find.text('ذكّرني لاحقًا'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('عشاء إنجليزي صامت بلا فيض على شاشة صغيرة',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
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
      ));
      await tester.pump();
      expect(find.text('Stop adhan'), findsOneWidget);
      expect(find.textContaining('silent'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('بعد الأذان: دعاء وأزراره بلا صلاة تالية', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var adhkar = 0;
      await tester.pumpWidget(app(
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
      ));
      await tester.pump();
      expect(find.text('انتهى الأذان — تقبّل الله صلاتك'), findsOneWidget);
      expect(find.text('اكتمل الأذان'), findsOneWidget);
      expect(find.text('دعاء بعد الأذان · رواه البخاري'), findsOneWidget);
      expect(find.textContaining('اللهم ربَّ هذه الدعوةِ'), findsOneWidget);
      expect(find.text('إغلاق'), findsOneWidget);
      expect(find.text('إعادة الأذان'), findsNothing);
      expect(find.text('أذكار بعد الصلاة'), findsOneWidget);
      expect(find.textContaining('الصلاة التالية'), findsNothing);
      await tester.tap(find.text('أذكار بعد الصلاة'));
      expect(adhkar, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('بلا Scaffold: لا خطوط ولا قصّ وشريط كامل العرض',
        (tester) async {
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
          expect(t.overflow, isNot(TextOverflow.ellipsis),
              reason: t.data);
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
        expect(
          find.ancestor(
            of: find.byKey(const Key('adhan-location')),
            matching: find.byType(Material),
          ),
          findsWidgets,
        );
        // شريط التقدم والموجة بعرض المحتوى كله لا حبة صغيرة.
        final track =
            tester.getSize(find.byKey(const Key('adhan-progress-track')));
        // التقدّم والموجة بعرض بطاقة «جارٍ الآن» الداخلي كله.
        expect(track.width, greaterThan(size.width - 90));
        expect(track.height, greaterThanOrEqualTo(6));
        final wave = tester.getSize(find.byKey(const Key('adhan-wave')));
        expect(wave.width, greaterThan(size.width - 90));
        // بطاقة النداء فوق اسم الفرض وبعرض المحتوى،
        // والمشهد صغير لا يزاحم النص في أي مقاس.
        expect(find.text('حيّ على الصلاة، حيّ على الفلاح'),
            findsOneWidget);
        final phraseRect =
            tester.getRect(find.byKey(const Key('adhan-call-phrase')));
        final nameRect =
            tester.getRect(find.byKey(const Key('adhan-prayer-name')));
        expect(phraseRect.bottom, lessThanOrEqualTo(nameRect.top));
        expect(phraseRect.width, greaterThan(size.width - 50));
        final scene = tester.getSize(find.byKey(const Key('adhan-scene')));
        expect(scene.height, lessThanOrEqualTo(88));
        expect(scene.width, lessThanOrEqualTo(260));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('مصفوفة مقاسات: قصير وطويل عربي جارٍ وإنجليزي منتهٍ',
        (tester) async {
      addTearDown(tester.view.reset);
      for (final size in [
        const Size(320, 568),
        const Size(360, 640),
        const Size(375, 812),
        const Size(412, 915),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        // عربي جارٍ (فجر: عبارة الفجر) في كل مقاس.
        await tester.pumpWidget(app(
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
        ));
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text('إيقاف الأذان'), findsOneWidget, reason: '$size');
        expect(find.text('الصلاة خيرٌ من النوم'), findsOneWidget);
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
        final verse =
            tester.getSize(find.byKey(const Key('adhan-verse-card')));
        expect(verse.height, lessThanOrEqualTo(190), reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size ar');

        // إنجليزي منتهٍ (دعاء طويل وزرّان) في المقاس نفسه.
        await tester.pumpWidget(app(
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
        ));
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text('Adhkar after prayer'), findsOneWidget,
            reason: '$size');
        expect(find.text('Close'), findsWidgets);
        expect(find.textContaining('perfect call'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$size en');
      }
    });

    testWidgets('خط كبير: ١٫٣ مريح و٢٫٠ قصير بلا فيض ولا تمرير',
        (tester) async {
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
        expect(find.text('إيقاف الأذان'), findsOneWidget,
            reason: '$size x$scale');
        expect(find.textContaining('الهاتف صامت'), findsOneWidget);
        expect(find.byType(Scrollable), findsNothing);
        expect(tester.takeException(), isNull, reason: '$size x$scale');
      }
    });

    testWidgets('هرمية طويلة: العبارة تساوي الاسم والأزرار مريحة',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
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
      ));
      await tester.pump(const Duration(milliseconds: 800));
      final phrase = tester.widget<Text>(
        find.text('حيّ على الصلاة، حيّ على الفلاح'),
      );
      final name = tester.widget<Text>(
        find.byKey(const Key('adhan-prayer-name')),
      );
      expect(phrase.style!.fontSize,
          greaterThanOrEqualTo(name.style!.fontSize!));
      expect(name.style!.fontSize, lessThanOrEqualTo(38));
      // زر الإيقاف بلمس مريح وشريط المواقيت مرتفع الخلايا.
      final stop = tester.getSize(find.text('إيقاف الأذان'));
      expect(stop.height, greaterThan(0));
      final strip =
          tester.getSize(find.byKey(const Key('adhan-day-times')));
      expect(strip.height, greaterThanOrEqualTo(66));
      expect(tester.takeException(), isNull);
    });
  });
}
