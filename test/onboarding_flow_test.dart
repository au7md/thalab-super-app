// شاشات البداية «مفاتيح بيت الثعلب» والافتتاحية: منطق الخطوات
// والحفظ، الأذونات دفعة واحدة ومنفردة، اللغة/المظهر، التخطي بلا مسح،
// تقليل الحركة، وتكبير النص.

import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/features/onboarding/onboarding_screen.dart';
import 'package:thalab_app/features/onboarding/onboarding_state.dart';
import 'package:thalab_app/features/onboarding/splash_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home, {double textScale = 1.0}) {
  return ValueListenableBuilder<Locale>(
    valueListenable: LocaleController.instance.locale,
    builder: (_, current, __) => MaterialApp(
      theme: ThalabTheme.lightTheme,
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

Future<void> _pump(WidgetTester t, Widget home,
    {double textScale = 1.0}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(home, textScale: textScale));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _next(WidgetTester t, [String label = 'التالي']) async {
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

  group('منطق الخطوات والحفظ', () {
    test('الخطوات محصورة والتخطي إلا في الأخيرة', () {
      expect(OnboardingState.pageCount, 5);
      expect(OnboardingState.clampPage(-2), 0);
      expect(OnboardingState.clampPage(99), 4);
      expect(OnboardingState.nextPage(4), 4);
      expect(OnboardingState.previousPage(0), 0);
      expect(OnboardingState.isLastPage(4), isTrue);
      expect(OnboardingState.canSkip(0), isTrue);
      expect(OnboardingState.canSkip(4), isFalse);
    });

    test('مدة الافتتاحية: أول مرة أطول، وتقليل الحركة يقصّرها', () {
      expect(
        OnboardingState.splashMinShow(
            isFirstLaunch: true, reducedMotion: false),
        const Duration(milliseconds: 1100),
      );
      expect(
        OnboardingState.splashMinShow(
            isFirstLaunch: false, reducedMotion: false),
        const Duration(milliseconds: 900),
      );
      expect(
        OnboardingState.splashMinShow(isFirstLaunch: true, reducedMotion: true),
        const Duration(milliseconds: 350),
      );
      expect(
        OnboardingState.splashMinShow(
            isFirstLaunch: false, reducedMotion: true),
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
      await OnboardingState.markComplete(prefs,
          saveProfile: true, name: '  ليلى ');
      expect(prefs.getString('user_name'), 'ليلى');
    });
  });

  testWidgets('الأذونات دفعة واحدة أو منفردة وموقع يدوي ينعكس في المواقيت',
      (t) async {
    final handle = t.ensureSemantics();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding());
    expect(find.bySemanticsLabel('الخطوة 1 من 5'), findsOneWidget);
    await _next(t);
    await _next(t);
    await _next(t);
    // خطوة الأذونات
    expect(find.text('تفعيل كل الأذونات دفعة واحدة'), findsOneWidget);
    expect(find.text('أو فعّل كل إذن لوحده'), findsOneWidget);
    expect(find.bySemanticsLabel('تفعيل: الإشعارات'), findsOneWidget);
    expect(find.text('تحديد يدوي'), findsOneWidget);
    expect(find.text('تحديد فعلي'), findsOneWidget);
    expect(find.textContaining('المايكروفون يُطلب فقط'), findsOneWidget);
    // اعتماد مدينة يدويًا يحفظ في مفاتيح المواقيت نفسها.
    await t.ensureVisible(find.text('اعتمد طريقة الموقع'));
    await t.tap(find.text('اعتمد طريقة الموقع'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final locPrefs = await SharedPreferences.getInstance();
    expect(locPrefs.getDouble('saved_lat'), closeTo(30.0444, 0.001));
    expect(locPrefs.getString('saved_loc_mode'), 'أوفلاين');
    expect(find.textContaining('الموقع معتمد'), findsOneWidget);
    // المتابعة دون منح أي إذن تصل للجاهزية، ولا تخطي في الأخيرة.
    await _next(t);
    expect(find.bySemanticsLabel('الخطوة 5 من 5'), findsOneWidget);
    expect(find.text('تخطي'), findsNothing);
    expect(find.text('طريقة الموقع'), findsOneWidget);
    await t.tap(find.text('افتح الباب'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('الرئيسية'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('first_launch_v1.7'), isFalse);
    expect(prefs.getBool('perm_flow_done_v2'), isTrue);
    expect(t.takeException(), isNull);
    handle.dispose();
    await unmountScreen(t);
  });

  testWidgets('اختيار اللغة والمظهر من خطوة «عنك» يُطبق ويُحفظ', (t) async {
    final handle = t.ensureSemantics();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, _onboarding());
    await _next(t);
    await _next(t);
    expect(find.text('لغة التطبيق'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('اسمك')), findsWidgets);
    expect(find.textContaining('تجريبي'), findsNothing);
    expect(find.text('📱 حسب النظام'), findsOneWidget);

    await t.ensureVisible(find.text('English'));
    await t.tap(find.text('English'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('App language'), findsOneWidget);
    expect(find.textContaining('Experimental'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'en');
    final englishNode = t.getSemantics(find.bySemanticsLabel('English'));
    expect(englishNode.flagsCollection.isSelected, Tristate.isTrue);
    expect(englishNode.flagsCollection.isButton, isTrue);

    await t.ensureVisible(find.text('📱 System'));
    await t.tap(find.text('📱 System'));
    await t.pump(const Duration(milliseconds: 300));
    expect(ThemeController.instance.mode.value, ThemeMode.system);
    expect(prefs.getString('app_theme_mode'), 'system');
    expect(t.takeException(), isNull);
    handle.dispose();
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
    expect(find.text('الرئيسية'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'سارة');
    expect(prefs.getString('user_gender'), 'female');
    expect(prefs.getBool('first_launch_v1.7'), isFalse);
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
    await t.enterText(find.byType(TextField), 'ليلى');
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('تخطي'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('الرئيسية'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'ليلى');
    expect(prefs.getString('user_gender'), 'female');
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
    await t.pumpWidget(_app(SplashScreen(
      homeBuilder: (_) => const Scaffold(body: Text('Home')),
      onboardingBuilder: (_) => const Scaffold(body: Text('Welcome')),
    )));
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
    await t.pumpWidget(_app(SplashScreen(
      homeBuilder: (_) => const Scaffold(body: Text('Home')),
      onboardingBuilder: (_) => const Scaffold(body: Text('Welcome')),
    )));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('الثعلب'), findsOneWidget);
    expect(find.textContaining('Ahmed'), findsWidgets);
    expect(find.textContaining('Next prayer'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Home'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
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
      await t.pumpWidget(_app(SplashScreen(
        homeBuilder: (_) => const Scaffold(body: Text('الرئيسية')),
        onboardingBuilder: (_) => const Scaffold(body: Text('البداية')),
      )));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('الثعلب'), findsOneWidget, reason: '$size');
      expect(find.textContaining('أحمد'), findsWidgets, reason: '$size');
      expect(t.takeException(), isNull, reason: '$size');
      await unmountScreen(t);
    }
  });

  testWidgets('قصاصات الاحتفال تختفي مع تقليل الحركة', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: FoxConfetti(),
      ),
    ));
    expect(find.byType(Text), findsNothing);
    await t.pumpWidget(const MaterialApp(home: FoxConfetti()));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(Text), findsWidgets);
    await unmountScreen(t);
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
    expect(find.text('أهلًا بك في بيتك الجديد'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _next(t);
    await _next(t);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
