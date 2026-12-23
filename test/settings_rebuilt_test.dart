// الإعدادات الجديدة بأمر أحمد: مجموعات مطوية مرتبة، تأكيد قبل
// تفعيل الوضع والخط وحجمه واللغة، وبلا «حسب الجهاز» نهائيًا.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app() => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: LocaleController.arabic,
  supportedLocales: LocaleController.supported,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const AppSettingsScreen(),
);

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app());
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tapVisible(WidgetTester t, Finder finder) async {
  await t.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    LocaleController.instance.locale.value = LocaleController.arabic;
    ThemeController.instance.mode.value = ThemeMode.light;
    ThemeController.instance.font.value = ThalabFont.cairo;
    ThemeController.instance.textScale.value = 1.0;
    ThemeController.instance.reduceMotion.value = false;
  });

  testWidgets('لا حسب الجهاز، والمجموعات مطوية بملخصاتها', (t) async {
    await _pump(t);
    expect(find.textContaining('حسب النظام'), findsNothing);
    expect(find.textContaining('حسب الجهاز'), findsNothing);
    for (final group in [
      'المظهر والهوية اللونية',
      'اللغة / Language',
      'الأذان والتنبيهات',
      'البيانات والخصوصية',
      'التجربة',
      'حول التطبيق والمساعدة',
    ]) {
      expect(find.text(group), findsOneWidget, reason: group);
    }
    // مجموعة المظهر مفتوحة، وباقي المحتوى مطوي لا يزحم الشاشة.
    expect(find.text('وضع المظهر'), findsOneWidget);
    expect(find.text('تفعيل كل التنبيهات'), findsNothing);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('كل مجموعة تفتح وتنطوي بضغطتها، وبلا اختصارات علوية', (t) async {
    await _pump(t);
    expect(find.text('وضع المظهر'), findsOneWidget);
    // ضغطة المجموعة المفتوحة تطويها فعلًا.
    await _tapVisible(t, find.text('المظهر والهوية اللونية'));
    expect(find.text('وضع المظهر'), findsNothing);
    // وضغطة ثانية تفتحها من جديد.
    await _tapVisible(t, find.text('المظهر والهوية اللونية'));
    expect(find.text('وضع المظهر'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الوضع الليلي لا يُفعَّل إلا بالتأكيد', (t) async {
    await _pump(t);
    await _tapVisible(t, find.text('ليلي'));
    expect(ThemeController.instance.mode.value, ThemeMode.light);
    await _tapVisible(t, find.text('تأكيد وتفعيل').first);
    expect(ThemeController.instance.mode.value, ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_mode'), 'dark');
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الخط وحجمه لا يُفعَّلان إلا بالتأكيد', (t) async {
    await _pump(t);
    await _tapVisible(t, find.text('Alexandria'));
    expect(ThemeController.instance.font.value, ThalabFont.cairo);
    await _tapVisible(t, find.text('تأكيد وتفعيل').first);
    expect(ThemeController.instance.font.value, ThalabFont.alexandria);

    await _tapVisible(t, find.text('أكبر'));
    expect(ThemeController.instance.textScale.value, 1.0);
    await _tapVisible(t, find.text('تأكيد وتفعيل').first);
    expect(ThemeController.instance.textScale.value, 1.15);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('app_text_scale'), 1.15);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('المصادر والحقوق ظاهرة في مجموعة حول التطبيق', (t) async {
    await _pump(t);
    await _tapVisible(t, find.text('حول التطبيق والمساعدة'));
    expect(find.text('المصادر والحقوق'), findsOneWidget);
    expect(find.text('التراخيص والإسناد'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  test('ترحيل وضع النظام القديم إلى وضع صريح محفوظ', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_theme_mode': 'system',
      'app_text_scale': 1.2,
      'settings_reduce_motion': true,
    });
    await ThemeController.instance.load();
    expect(
      ThemeController.instance.mode.value,
      isIn([ThemeMode.light, ThemeMode.dark]),
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_mode'), isIn(['light', 'dark']));
    expect(ThemeController.instance.textScale.value, 1.15);
    expect(ThemeController.instance.reduceMotion.value, isTrue);
  });
}
