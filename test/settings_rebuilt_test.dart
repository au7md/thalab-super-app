// الإعدادات المعتمدة: خمس مجموعات بلا بحث، كل مجموعة شاشة،
// تأكيد قبل تفعيل الوضع والخط وحجمه واللغة، وبلا «حسب الجهاز».

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/main.dart' show effectiveTextScale;

import 'support/screen_harness.dart';

Widget _app({
  Locale locale = LocaleController.arabic,
  bool dark = false,
  double textScale = 1,
}) => MaterialApp(
  theme: dark ? ThalabTheme.darkTheme : ThalabTheme.lightTheme,
  locale: locale,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  supportedLocales: LocaleController.supported,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const AppSettingsScreen(),
);

Future<void> _pump(
  WidgetTester t, {
  Locale locale = LocaleController.arabic,
  bool dark = false,
  double textScale = 1,
  Size size = const Size(1080, 2340),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(locale: locale, dark: dark, textScale: textScale));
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

Future<void> _openGroup(WidgetTester t, String title) async {
  await _tapVisible(t, find.text(title).first);
}

void main() {
  test('حجم الخط الفعلي: أصغر يصغّر فعلًا والسقف يمنع الفيض', () {
    expect(effectiveTextScale(1, 0.85), 0.85);
    expect(effectiveTextScale(0.85, 0.85), closeTo(0.8, 0.001));
    expect(effectiveTextScale(1.15, 0.85), lessThan(1.15));
    expect(effectiveTextScale(1, 1.3), 1.3);
    expect(effectiveTextScale(1.4, 1.3), 1.6);
    expect(ThemeController.textScaleChoices, [0.85, 1.0, 1.15, 1.3]);
  });

  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    LocaleController.instance.locale.value = LocaleController.arabic;
    ThemeController.instance.mode.value = ThemeMode.light;
    ThemeController.instance.font.value = ThalabFont.cairo;
    ThemeController.instance.textScale.value = 1.0;
    ThemeController.instance.accent.value = ThalabAccentPreset.foxOrange;
    ThemeController.instance.reduceMotion.value = false;
  });

  testWidgets('لا حسب الجهاز ولا بحث، وخمس مجموعات بحالاتها', (t) async {
    await _pump(t);
    expect(find.textContaining('حسب النظام'), findsNothing);
    expect(find.textContaining('حسب الجهاز'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    for (final group in [
      'المظهر واللغة',
      'الصلاة والأذان',
      'الإشعارات',
      'الخصوصية والبيانات',
      'حول التطبيق',
    ]) {
      expect(find.text(group), findsOneWidget, reason: group);
    }
    // حالة كل مجموعة قبل فتحها، ومحتواها لا يزحم القائمة.
    expect(find.text('فاتح · الأصيل'), findsOneWidget);
    expect(find.text('مفعّلة'), findsOneWidget);
    expect(find.text('محمية'), findsOneWidget);
    expect(find.text('1.2.0'), findsOneWidget);
    expect(find.text('وضع المظهر'), findsNothing);
    expect(find.textContaining('إعدادات كل قسم جوه قسمه'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('كل مجموعة شاشة لوحدها والرجوع يرد للقائمة', (t) async {
    await _pump(t);
    await _openGroup(t, 'المظهر واللغة');
    expect(find.text('وضع المظهر'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('اللغة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('اللغة'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, 2400));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('settings-back')));
    await t.pumpAndSettle();
    expect(find.text('الصلاة والأذان'), findsOneWidget);
    await _openGroup(t, 'الصلاة والأذان');
    expect(find.text('مواقيت الصلاة والمؤذن'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الوضع الليلي لا يُفعَّل إلا بالتأكيد', (t) async {
    await _pump(t);
    await _openGroup(t, 'المظهر واللغة');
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
    await _openGroup(t, 'المظهر واللغة');
    await _tapVisible(t, find.text('خط الورقة'));
    expect(ThemeController.instance.font.value, ThalabFont.cairo);
    await _tapVisible(t, find.text('تأكيد وتفعيل').first);
    expect(ThemeController.instance.font.value, ThalabFont.readexPro);

    await _tapVisible(t, find.text('أكبر'));
    expect(ThemeController.instance.textScale.value, 1.0);
    await _tapVisible(t, find.text('تأكيد وتفعيل').first);
    expect(ThemeController.instance.textScale.value, 1.15);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('app_text_scale'), 1.15);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الإلغاء يرد المعلّق، واللون واللغة بالتأكيد فقط', (t) async {
    await _pump(t);
    await _openGroup(t, 'المظهر واللغة');
    await _tapVisible(t, find.text('ليلي'));
    expect(find.text('بانتظار التأكيد'), findsWidgets);
    await _tapVisible(t, find.text('إلغاء').first);
    expect(ThemeController.instance.mode.value, ThemeMode.light);
    expect(find.text('بانتظار التأكيد'), findsNothing);

    await _tapVisible(t, find.bySemanticsLabel('الأزرق الملكي'));
    expect(ThemeController.instance.accent.value, ThalabAccentPreset.foxOrange);
    await _tapVisible(t, find.text('تأكيد وتفعيل').first);
    expect(ThemeController.instance.accent.value, ThalabAccentPreset.royalBlue);

    await _tapVisible(t, find.text('English').last);
    expect(LocaleController.instance.locale.value, LocaleController.arabic);
    await _tapVisible(t, find.text('إلغاء').first);
    expect(LocaleController.instance.locale.value, LocaleController.arabic);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('إنجليزي داكن بأكبر خط وضيق بلا فيض', (t) async {
    ThemeController.instance.mode.value = ThemeMode.dark;
    LocaleController.instance.locale.value = LocaleController.english;
    await _pump(
      t,
      locale: LocaleController.english,
      dark: true,
      textScale: 1.6,
      size: const Size(880, 2340),
    );
    expect(find.text('Appearance & language'), findsOneWidget);
    expect(find.text('Dark · Al-Asil'), findsOneWidget);
    await _tapVisible(t, find.text('Appearance & language'));
    await t.scrollUntilVisible(
      find.text('Language'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('العربية'), findsWidgets);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('المصادر والحقوق ظاهرة في مجموعة حول التطبيق', (t) async {
    await _pump(t);
    await _openGroup(t, 'حول التطبيق');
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

  testWidgets('إعادة الضبط ترجع الافتراضي بعد تأكيد وبلا مساس باللغة', (
    t,
  ) async {
    ThemeController.instance.mode.value = ThemeMode.dark;
    ThemeController.instance.font.value = ThalabFont.readexPro;
    ThemeController.instance.textScale.value = 1.15;
    await _pump(t);
    await _openGroup(t, 'الخصوصية والبيانات');
    await _tapVisible(t, find.text('إعادة ضبط الإعدادات'));
    expect(find.text('إعادة الضبط للافتراضي؟'), findsOneWidget);
    await t.tap(find.text('إعادة ضبط الإعدادات').last);
    await t.pumpAndSettle();
    expect(ThemeController.instance.mode.value, ThemeMode.light);
    expect(ThemeController.instance.font.value, ThalabFont.cairo);
    expect(ThemeController.instance.textScale.value, 1.0);
    expect(LocaleController.instance.locale.value, LocaleController.arabic);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
