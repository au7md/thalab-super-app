// تجربة التوطين (M1 pilot): الترحيب + الإعدادات.
// العربية هي الافتراضي ونصوصها كما كانت حرفيًا، والإنجليزية تظهر فقط
// باختيار صريح من الإعدادات ويُحفظ الاختيار.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/features/onboarding/onboarding_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home, {Locale? locale}) {
  Widget buildApp(Locale current) => MaterialApp(
    theme: ThalabTheme.lightTheme,
    locale: current,
    supportedLocales: LocaleController.supported,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
  if (locale != null) return buildApp(locale);
  // بلا لغة صريحة: نفس توصيل main.dart (المتحكم هو مصدر اللغة).
  return ValueListenableBuilder<Locale>(
    valueListenable: LocaleController.instance.locale,
    builder: (_, current, __) => buildApp(current),
  );
}

Future<void> _pump(WidgetTester t, Widget home, {Locale? locale}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(home, locale: locale));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    seedPreferences();
    LocaleController.instance.locale.value = LocaleController.arabic;
  });
  tearDown(() {
    LocaleController.instance.locale.value = LocaleController.arabic;
  });

  testWidgets('الترحيب بالعربية افتراضيًا وبنفس النصوص', (t) async {
    await _pump(t, OnboardingScreen(homeBuilder: (_) => const SizedBox()));
    expect(find.text('أهلاً بيك في الثعلب'), findsOneWidget);
    expect(find.text('يلا نبدأ'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    final ctx = t.element(find.byType(OnboardingScreen));
    expect(Directionality.of(ctx), TextDirection.rtl);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الترحيب بالإنجليزية عند اختيارها', (t) async {
    await _pump(
      t,
      OnboardingScreen(homeBuilder: (_) => const SizedBox()),
      locale: LocaleController.english,
    );
    expect(find.text('Welcome to Thalab'), findsOneWidget);
    expect(find.text("Let's start"), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    final ctx = t.element(find.byType(OnboardingScreen));
    expect(Directionality.of(ctx), TextDirection.ltr);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الإعدادات بالعربية افتراضيًا مع اختيار اللغة', (t) async {
    await _pump(t, const AppSettingsScreen());
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('المظهر واللغة'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    // خمس مجموعات، وفتح المظهر واللغة يعرض اختياري اللغة.
    await t.tap(find.text('المظهر واللغة'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('English'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('العربية'), findsWidgets);
    expect(find.text('English'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الإعدادات بالإنجليزية عند اختيارها', (t) async {
    await _pump(t, const AppSettingsScreen(), locale: LocaleController.english);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Appearance & language'), findsOneWidget);
    expect(find.text('Prayer & adhan'), findsOneWidget);
    // ملاحظة «اللغة التجريبية» المضللة حُذفت مع إعادة بناء الإعدادات.
    expect(
      find.textContaining('Experimental: English is expanding'),
      findsNothing,
    );
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('التبديل من الإعدادات يغيّر اللغة ويُحفظ', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _pump(t, const AppSettingsScreen());
    expect(find.text('الإعدادات'), findsOneWidget);

    // افتح مجموعة المظهر واللغة، اختر English معلّقة، ثم أكّد —
    // مجرد الضغط لا يغيّر اللغة بأمر أحمد.
    await t.tap(find.text('المظهر واللغة'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('English'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('English'));
    await t.pumpAndSettle();
    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    expect(LocaleController.instance.locale.value, LocaleController.arabic);
    await t.ensureVisible(find.text('تأكيد وتفعيل'));
    await t.pumpAndSettle();
    await t.tap(find.text('تأكيد وتفعيل'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(LocaleController.instance.locale.value, LocaleController.english);
    // العنوان أعلى القائمة وقد خرج من الشاشة بعد التمرير للغة.
    await t.scrollUntilVisible(
      find.text('Appearance & language'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Appearance & language'));
    await t.pumpAndSettle();
    expect(find.text('Appearance & language'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'en');
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
