// شاشة «المظهر واللغة» مباشرة: بلا بحث وبلا مجموعات.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app({Locale locale = LocaleController.arabic}) => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: locale,
  supportedLocales: LocaleController.supported,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const AppSettingsScreen(),
);

Future<void> _pump(WidgetTester t, {Locale? locale}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(locale: locale ?? LocaleController.arabic));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  group('واجهة المظهر واللغة', () {
    setUpAll(loadFonts);
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      LocaleController.instance.locale.value = LocaleController.arabic;
    });

    testWidgets('المظهر واللغة مباشرة بلا مجموعات وبلا ملف مكرر', (t) async {
      await _pump(t);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('المظهر واللغة'), findsOneWidget);
      for (final gone in ['الصلاة والأذان', 'الخصوصية والبيانات']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(find.text('الملف الشخصي'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('نقاط لون الثيم تعرض كل لون قبل التفعيل', (t) async {
      await _pump(t);
      expect(find.textContaining('فاتح'), findsWidgets);
      // «أدراج ذوقك»: اسم اللون دلالة على النقطة لا نص ظاهر،
      // ودرج اللون تحت درجَي اللغة والوضع فيُمرَّر إليه.
      await t.scrollUntilVisible(
        find.bySemanticsLabel('برتقالي الثعلب'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.bySemanticsLabel('برتقالي الثعلب'), findsOneWidget);
      expect(find.bySemanticsLabel('الأزرق الملكي'), findsOneWidget);
      expect(find.bySemanticsLabel('الياقوتي الدافئ'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('الإنجليزية: المظهر واللغة موطّنة بلا مجموعات', (t) async {
      await _pump(t, locale: LocaleController.english);
      expect(find.text('Appearance & language'), findsOneWidget);
      expect(find.text('Prayer & adhan'), findsNothing);
      expect(find.text('Notifications'), findsNothing);
      expect(find.text('Privacy & data'), findsNothing);
      expect(find.text('About the app'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
