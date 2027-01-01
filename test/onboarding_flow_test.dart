// شاشات البداية «جولة الثعلب» والافتتاحية: منطق الخطوات
// والحفظ، الأذونات الإجبارية بمفاتيح وتبويب تفعيل مرة واحدة،
// الاسم وتبويب الخطوط، التخطي بلا مسح، تقليل الحركة، وتكبير النص.

// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/features/onboarding/onboarding_screen.dart';
import 'package:thalab_app/features/onboarding/onboarding_state.dart';
import 'package:thalab_app/features/onboarding/splash_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home, {double textScale = 1.0, bool dark = false}) {
  return ValueListenableBuilder<Locale>(
    valueListenable: LocaleController.instance.locale,
    builder: (_, current, __) => MaterialApp(
      // الداكن بثيم سطوع صريح: الافتتاحية تقرأ سطوع الثيم
      // المفعّل نفسه، فهذا هو العقد المختبر.
      theme: dark
          ? ThemeData(brightness: Brightness.dark)
          : ThalabTheme.lightTheme,
      locale: current,
      supportedLocales: LocaleController.supported,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: textScale == 1.0
          ? null
          : (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child ?? const SizedBox.shrink(),
            ),
      home: home,
    ),
  );
}

Future<void> _pump(
  WidgetTester t,
  Widget home, {
  double textScale = 1.0,
  bool compact = false,
}) async {
  t.view.physicalSize = compact ? const Size(360, 800) : const Size(1080, 2340);
  t.view.devicePixelRatio = compact ? 1 : 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(home, textScale: textScale));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _next(WidgetTester t, [String label = 'التالي']) async {
  if (label == 'التالي' && find.text('يلا نبدأ').evaluate().isNotEmpty) {
    label = 'يلا نبدأ';
  }
  await t.tap(find.text(label));
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Widget _onboarding() => OnboardingScreen(
  homeBuilder: (_) => const Scaffold(body: Text('الرئيسية')),
);

void main() {
  setUpAll(loadFonts);
  setUp(() {
    seedPreferences();
    LocaleController.instance.locale.value = LocaleController.arabic;
    ThemeController.instance.mode.value = ThemeMode.light;
  });
  tearDown(() {
    LocaleController.instance.locale.value = LocaleController.arabic;
    ThemeController.instance.mode.value = ThemeMode.light;
  });

  testWidgets('مفتاحا اللغة والوضع متساويان في السطوعين', (t) async {
    final semantics = t.ensureSemantics();
    await _pump(t, _onboarding(), compact: true);
    expect(t.takeException(), isNull);
    final toggleButtons = find.byWidgetPredicate(
      (widget) =>
          widget is SizedBox && widget.width == 88 && widget.height == 40,
    );
    expect(toggleButtons, findsNWidgets(2));
    expect(t.getSize(toggleButtons.first), const Size(88, 40));
    expect(t.getSize(toggleButtons.last), const Size(88, 40));

    final ar = lookupAppLocalizations(LocaleController.arabic);
    expect(find.bySemanticsLabel(ar.settingsLanguageTitle), findsOneWidget);
    expect(find.text(ar.moreHubThemeDarkTooltip), findsOneWidget);
    expect(find.bySemanticsLabel(ar.themeDark), findsOneWidget);
    await t.tap(find.bySemanticsLabel(ar.themeDark));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(ThemeController.instance.mode.value, ThemeMode.dark);

    await t.pumpWidget(_app(_onboarding(), dark: true));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(toggleButtons, findsNWidgets(2));
    expect(t.getSize(toggleButtons.first), const Size(88, 40));
    expect(t.getSize(toggleButtons.last), const Size(88, 40));
    expect(find.text(ar.moreHubThemeLightTooltip), findsOneWidget);
    expect(find.bySemanticsLabel(ar.themeLight), findsOneWidget);

    await t.tap(find.bySemanticsLabel(ar.settingsLanguageTitle));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(LocaleController.instance.locale.value, LocaleController.english);
    expect(toggleButtons, findsNWidgets(2));
    expect(t.getSize(toggleButtons.first), const Size(88, 40));
    expect(t.getSize(toggleButtons.last), const Size(88, 40));
    semantics.dispose();
  });

  group('منطق الخطوات والحفظ', () {
    test('الخطوات محصورة والتخطي إلا في الأخيرة', () {
      expect(OnboardingState.pageCount, 4);
      expect(OnboardingState.clampPage(-2), 0);
      expect(OnboardingState.clampPage(99), 3);
      expect(OnboardingState.nextPage(3), 3);
      expect(OnboardingState.previousPage(0), 0);
      expect(OnboardingState.isLastPage(3), isTrue);
      expect(OnboardingState.canSkip(0), isTrue);
      expect(OnboardingState.canSkip(3), isFalse);
    });

    test('مدة الافتتاحية: أول مرة أطول، وتقليل الحركة يقصّرها', () {
      expect(
        OnboardingState.splashMinShow(
          isFirstLaunch: true,
          reducedMotion: false,
        ),
        const Duration(milliseconds: 1450),
      );
      expect(
        OnboardingState.splashMinShow(
          isFirstLaunch: false,
          reducedMotion: false,
        ),
        const Duration(milliseconds: 450),
      );
      expect(
        OnboardingState.splashMinShow(isFirstLaunch: true, reducedMotion: true),
        const Duration(milliseconds: 350),
      );
      expect(
        OnboardingState.splashMinShow(
          isFirstLaunch: false,
          reducedMotion: true,
        ),
        const Duration(milliseconds: 350),
      );
    });

    test('وقت شاشة الفتح من المواقيت وصيغة التحية بلا تكرار', () async {
      DateTime at(int h) => DateTime(2026, 12, 17, h);
      SplashPeriod periodAt(int h) => SplashLogic.periodFor(
        now: at(h),
        fajr: at(5),
        sunrise: at(6),
        dhuhr: at(12),
        asr: at(15),
        maghrib: at(17),
        isha: at(19),
      );
      expect(periodAt(5), SplashPeriod.fajr);
      expect(periodAt(9), SplashPeriod.morning);
      expect(periodAt(13), SplashPeriod.dhuhr);
      expect(periodAt(16), SplashPeriod.asr);
      expect(periodAt(18), SplashPeriod.maghrib);
      expect(periodAt(21), SplashPeriod.night);
      expect(periodAt(3), SplashPeriod.night);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final variants = <int>[
        for (var i = 0; i < 6; i++)
          await SplashLogic.nextGreetingVariant(prefs),
      ];
      for (var i = 1; i < variants.length; i++) {
        expect(variants[i], isNot(variants[i - 1]));
      }
      expect(variants.toSet(), {0, 1, 2});
    });

    test('الإتمام يحفظ العلَمين، والملف فقط عند طلبه', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_name': 'سارة',
        'user_gender': 'female',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(OnboardingState.isFirstLaunch(prefs), isTrue);

      // تخطٍّ مبكر بلا لمس الملف: لا مسح للاسم ولا صيغة الخطاب.
      await OnboardingState.markComplete(prefs, saveProfile: false, name: '');
      expect(prefs.getString('user_name'), 'سارة');
      expect(prefs.getString('user_gender'), 'female');
      expect(prefs.getBool('first_launch_v1.7'), isFalse);
      expect(prefs.getBool('perm_flow_done_v2'), isTrue);
      expect(OnboardingState.isFirstLaunch(prefs), isFalse);

      // إنهاء: يُحفظ ما في الحقول (مقصوصًا من المسافات).
      await OnboardingState.markComplete(
        prefs,
        saveProfile: true,
        name: '  ليلى ',
      );
      expect(prefs.getString('user_name'), 'ليلى');
    });
  });

  testWidgets('الموقع والاسم ثم أذونات إجبارية بلا إتمام دفعة واحدة', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding());
    expect(find.bySemanticsLabel('الخطوة 1 من 4'), findsOneWidget);
    expect(find.text('أهلاً بيك في الثعلب'), findsOneWidget);
    // كبسولة اللغة والوضع فوق بجانب التخطي.
    expect(find.text('English'), findsOneWidget);
    await _next(t);
    await _next(t);
    // شاشة الموقع والاسم: خياران واضحان يدوي أو موقعي الحالي.
    expect(find.text('اختيار يدوي'), findsOneWidget);
    expect(find.text('موقعي الحالي'), findsOneWidget);
    await _next(t);
    // «التالي» اعتمد اليدوي في مفاتيح المواقيت نفسها.
    final locPrefs = await SharedPreferences.getInstance();
    expect(locPrefs.getDouble('saved_lat'), closeTo(30.0444, 0.001));
    expect(locPrefs.getString('saved_loc_mode'), 'أوفلاين');
    // الأذونات: مفاتيح بلا كلمات حالة وبلا زر إتمام دفعة واحدة.
    expect(find.text('فعّلهم كلهم مرة واحدة'), findsNothing);
    expect(find.text('يلا ندخل 🐾'), findsOneWidget);
    expect(find.textContaining('اتفتح'), findsNothing);
    expect(find.text('لسه'), findsNothing);
    expect(find.bySemanticsLabel('الإشعارات'), findsOneWidget);
    expect(find.text('الميكروفون'), findsNothing);
    expect(find.text('تخطي'), findsNothing);
    await _next(t, 'يلا ندخل 🐾');
    expect(find.bySemanticsLabel('الخطوة 4 من 4'), findsOneWidget);
    expect(find.text('الرئيسية'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('first_launch_v1.7'), isNot(isFalse));
    expect(prefs.getBool('perm_flow_done_v2'), isNot(isTrue));
    expect(t.takeException(), isNull);
    handle.dispose();
    await unmountScreen(t);
  });

  testWidgets('كبسولة اللغة والوضع تبدّل فورًا من فوق', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding());
    expect(find.text('English'), findsOneWidget);
    await t.tap(find.text('English'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(LocaleController.instance.locale.value, LocaleController.english);
    expect(find.text('Welcome to Thalab'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'en');
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('التخطي المبكر لا يمسح اسمًا موجودًا', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_name': 'سارة',
      'user_gender': 'female',
    });
    await _pump(t, _onboarding());
    await t.tap(find.text('تخطي'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.bySemanticsLabel('الخطوة 4 من 4'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'سارة');
    expect(prefs.getString('user_gender'), 'female');
    // التخطي يقفز للأذونات الإجبارية ولا يُكمل البداية.
    expect(prefs.getBool('first_launch_v1.7'), isNot(isFalse));
    await unmountScreen(t);
  });

  testWidgets('التخطي بعد كتابة الاسم يحفظه ولا يمس صيغة الخطاب', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_name': 'سارة',
      'user_gender': 'female',
    });
    await _pump(t, _onboarding());
    await _next(t);
    await _next(t);
    await t.enterText(find.byType(TextField).first, 'ليلى');
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('تخطي'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.bySemanticsLabel('الخطوة 4 من 4'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'ليلى');
    expect(prefs.getString('user_gender'), 'female');
    await unmountScreen(t);
  });

  testWidgets('بطاقة الاسم تعاين الترحيب حيًا أثناء الكتابة', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding());
    await _next(t);
    await _next(t);
    expect(find.text('اسمك'), findsWidgets);
    expect(find.text('أهلًا بك في الثعلب'), findsOneWidget);
    await t.enterText(
      find.byKey(const ValueKey('onboarding-name-field')),
      'ليلى',
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('أهلًا بك يا ليلى'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الافتتاحية بالإنجليزية وتقليل الحركة يقصّر الانتظار', (t) async {
    LocaleController.instance.locale.value = LocaleController.english;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'first_launch_v1.7': false,
      'user_name': 'Ahmed',
    });
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      _app(
        SplashScreen(
          homeBuilder: (_) => const Scaffold(body: Text('Home')),
          onboardingBuilder: (_) => const Scaffold(body: Text('Welcome')),
        ),
      ),
    );
    // تقليل الحركة يقصّر الحد الأدنى إلى 350ms: عند 600ms وصلنا.
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Home'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الافتتاحية تعرض الترحيب بالعودة موطّنًا', (t) async {
    LocaleController.instance.locale.value = LocaleController.english;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'first_launch_v1.7': false,
      'user_name': 'Ahmed',
    });
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      _app(
        SplashScreen(
          homeBuilder: (_) => const Scaffold(body: Text('Home')),
          onboardingBuilder: (_) => const Scaffold(body: Text('Welcome')),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('الثعلب'), findsOneWidget);
    expect(find.textContaining('Ahmed'), findsWidgets);
    expect(find.textContaining('Next prayer'), findsOneWidget);
    expect(find.textContaining('Subhan Allah wa bihamdih'), findsOneWidget);
    expect(find.textContaining('wird'), findsNothing);
    // شاشة الفتح المعتمدة: الثعلب الشفاف والبطاقة الزجاجية حاضران.
    expect(find.byKey(const ValueKey('splashFox')), findsOneWidget);
    expect(find.byKey(const ValueKey('splashCard')), findsOneWidget);
    // البقاء 450 ثم تلاشي الخروج 340 ثم دخول الرئيسية 560:
    // عند 2100ms وصلنا والانتقال مستقر.
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Home'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  test('إيقاع الافتتاحية: بقاء ممتع وخروج مرحلتين وتقليل حركة أقصر', () {
    expect(
      SplashScreen.holdFor(isFirstLaunch: false, reducedMotion: false),
      const Duration(milliseconds: 450),
    );
    expect(
      SplashScreen.holdFor(isFirstLaunch: true, reducedMotion: false),
      const Duration(milliseconds: 1450),
    );
    expect(
      SplashScreen.holdFor(isFirstLaunch: false, reducedMotion: true),
      const Duration(milliseconds: 350),
    );
    // الخروج كله أقل من ثانية، وتقليل الحركة أقصر في مرحلتيه.
    expect(
      SplashScreen.fadeOut + SplashScreen.enterRoute,
      lessThan(const Duration(seconds: 1)),
    );
    expect(SplashScreen.fadeOutReducedMotion, lessThan(SplashScreen.fadeOut));
    expect(
      SplashScreen.enterRouteReducedMotion,
      lessThan(SplashScreen.enterRoute),
    );
    // التهيئة لا تمدّ البقاء إلا بمهلة قصيرة.
    expect(SplashScreen.bootGrace, const Duration(milliseconds: 500));
  });

  testWidgets('الافتتاحية تتبع فاتح/داكن التطبيق لا وضعًا ثابتًا', (t) async {
    for (final dark in [false, true]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'first_launch_v1.7': false,
        'user_name': 'أحمد',
      });
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        _app(
          SplashScreen(
            homeBuilder: (_) => const Scaffold(body: Text('الرئيسية')),
            onboardingBuilder: (_) => const Scaffold(body: Text('البداية')),
          ),
          dark: dark,
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      final title = t.widget<Text>(find.text('الثعلب'));
      expect(
        title.style?.color,
        dark ? const Color(0xFFF3EAD9) : const Color(0xFF2B2118),
        reason: dark ? 'داكن' : 'فاتح',
      );
      expect(find.byKey(const ValueKey('splashFox')), findsOneWidget);
      expect(find.byKey(const ValueKey('splashCard')), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    }
  });

  testWidgets('الخروج مرحلتان: تلاشي الافتتاحية ثم دخول الرئيسية', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'first_launch_v1.7': false,
      'user_name': 'أحمد',
    });
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      _app(
        SplashScreen(
          homeBuilder: (_) => const Scaffold(body: Text('الرئيسية')),
          onboardingBuilder: (_) => const Scaffold(body: Text('البداية')),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('الثعلب'), findsOneWidget);
    expect(find.text('الرئيسية'), findsNothing);
    // 1400ms: البقاء انتهى والافتتاحية تتلاشى، والرئيسية لم
    // تُدفع بعد — لا تبديل مشهد مفاجئ.
    await t.pump(const Duration(milliseconds: 1300));
    expect(find.text('الثعلب'), findsOneWidget);
    expect(find.text('الرئيسية'), findsNothing);
    // 1800ms: دُفعت الرئيسية وتدخل بتلاشي فوق الخلفية.
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('الرئيسية'), findsOneWidget);
    // 2500ms: استقر الانتقال وغادرت الافتتاحية تمامًا.
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('الثعلب'), findsNothing);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  test('عقود نافذة أندرويد الأولى وتخفيف عمل الفتح', () {
    String read(String path) => File(path).readAsStringSync();
    // قاعدتا النافذة هما قاعدتا الافتتاحية فاتحًا وداكنًا.
    expect(
      read('android/app/src/main/res/values/colors.xml'),
      contains('#FBF1E2'),
    );
    expect(
      read('android/app/src/main/res/values-night/colors.xml'),
      contains('#0E1830'),
    );
    for (final path in [
      'android/app/src/main/res/values/styles.xml',
      'android/app/src/main/res/values-v31/styles.xml',
    ]) {
      final styles = read(path);
      expect(styles, contains('windowLightStatusBar">true'), reason: path);
      expect(styles, contains('@color/splash_bg'), reason: path);
    }
    for (final path in [
      'android/app/src/main/res/values-night/styles.xml',
      'android/app/src/main/res/values-night-v31/styles.xml',
    ]) {
      final styles = read(path);
      expect(styles, contains('windowLightStatusBar">false'), reason: path);
      expect(styles, contains('@color/splash_bg'), reason: path);
    }
    final splash = read('lib/features/onboarding/splash_screen.dart');
    // السطوع من الثيم المفعّل، والخروج مسار غير معتم فوق
    // خلفية التطبيق المعتمدة، والثعلب يُفكّ بحجم عرضه.
    expect(splash, contains('ThalabPalette.isDark(context)'));
    expect(splash, contains('opaque: false'));
    expect(splash, contains('cacheWidth: cacheWidth'));
    expect(splash, isNot(contains('fadeScaleRoute')));
    final main = read('lib/main.dart');
    // التهيئة الثقيلة بعد أول إطار، ولقطة الويدجت و«الجديد»
    // بعد استقرار انتقال الفتح لا في أول إطار الرئيسية.
    expect(main, contains('addPostFrameCallback'));
    expect(main, contains('Duration(milliseconds: 450)'));
    expect(main, contains('Duration(milliseconds: 750)'));
  });

  testWidgets('الافتتاحية مضبوطة على مقاسات مختلفة بلا قص أو فيض', (t) async {
    // صغير ضيق، طويل، وعريض قصير: النافذة تتناسب والمحتوى
    // يتمركز أو يتمرر، بلا overflow في أي منها.
    for (final size in const [
      Size(320, 568),
      Size(360, 640),
      Size(412, 915),
      Size(800, 360),
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'first_launch_v1.7': false,
        'user_name': 'أحمد',
      });
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        _app(
          SplashScreen(
            homeBuilder: (_) => const Scaffold(body: Text('الرئيسية')),
            onboardingBuilder: (_) => const Scaffold(body: Text('البداية')),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('الثعلب'), findsOneWidget, reason: '$size');
      expect(find.textContaining('أحمد'), findsWidgets, reason: '$size');
      expect(t.takeException(), isNull, reason: '$size');
      await unmountScreen(t);
    }
  });

  testWidgets('لا مدخل إعادة جولة في الإعدادات', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'first_launch_v1.7': false,
      'perm_flow_done_v2': true,
    });
    await _pump(t, const AppSettingsScreen());
    // المدخل المكرر حُذف مع إعادة بناء «المزيد»؛ شاشات البداية مؤجلة
    // لنهاية الأقسام الأربعة بقرار أحمد.
    for (var i = 0; i < 12; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('إعادة جولة الترحيب'), findsNothing);
    }
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('تكبير النص ×2 بلا فيض في الترحيب', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding(), textScale: 2.0);
    expect(find.text('أهلاً بيك في الثعلب'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _next(t);
    await _next(t);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('بحث المدن في خطوة الموقع يفلتر ثم يحفظ المدينة المختارة', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding());
    await _next(t);
    await _next(t);
    // شاشة الموقع والاسم: الافتراضي «اختيار يدوي» وفيها القاهرة.
    expect(find.text('القاهرة'), findsWidgets);
    final search = find.byType(TextField);
    expect(search, findsWidgets);

    // بحث بلا نتيجة لا يعرض أي مدينة ولا يسقط الشاشة.
    await t.enterText(search.last, 'zzzz');
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('القاهرة'), findsNothing);
    expect(t.takeException(), isNull);

    // بحث بالاسم العربي يرجّع المدينة نفسها، والاختيار يُعتمد ويُحفظ
    // في مفاتيح المواقيت (saved_lat/saved_loc_mode) كما في الاختيار الافتراضي.
    await t.enterText(search.last, 'القاهرة');
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('القاهرة'), findsWidgets);
    await t.tap(find.text('القاهرة').first);
    await t.pump(const Duration(milliseconds: 250));
    await t.ensureVisible(find.text('اعتمد طريقة الموقع'));
    await t.tap(find.text('اعتمد طريقة الموقع'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('saved_lat'), closeTo(30.0444, 0.01));
    expect(prefs.getString('saved_loc_mode'), 'أوفلاين');
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  test('أول فتح بلغة الجهاز، ووضعيات الثعلب مسجلة ومضغوطة', () {
    expect(
      LocaleController.fromDevice(const Locale('en', 'US')),
      LocaleController.english,
    );
    expect(
      LocaleController.fromDevice(const Locale('ar', 'EG')),
      LocaleController.arabic,
    );
    expect(
      LocaleController.fromDevice(const Locale('fr')),
      LocaleController.arabic,
    );
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/images/onboarding/'));
    for (final pose in ['wave', 'point', 'read', 'key', 'celebrate']) {
      final f = File('assets/images/onboarding/fox_$pose.webp');
      expect(f.existsSync(), isTrue, reason: pose);
      expect(f.lengthSync(), lessThan(64 * 1024), reason: pose);
    }
  });
}
