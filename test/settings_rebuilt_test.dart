// «أدراج ذوقك» المعتمدة: اللغة أولًا ثم الوضع واللون والخط
// وحجمه أصغر/عادي/أكبر (عادي في النص بأمر أحمد 2027-01-01)
// ودرج الويدجت/تقليل الحركة، وكل اختيار يتطبق فورًا بلا
// تأكيد أو إلغاء، وبلا «حسب الجهاز».

// ignore_for_file: deprecated_member_use
import 'dart:ui' as ui;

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

void main() {
  test('حجم الخط الفعلي: أصغر يصغّر فعلًا والسقف يمنع الفيض', () {
    expect(effectiveTextScale(1, 0.85), 0.85);
    expect(effectiveTextScale(0.85, 0.85), closeTo(0.8, 0.001));
    expect(effectiveTextScale(1.15, 0.85), lessThan(1.15));
    expect(effectiveTextScale(1, 1.15), 1.15);
    expect(effectiveTextScale(1.4, 1.15), 1.6);
    expect(ThemeController.textScaleChoices, [0.85, 1.0, 1.15]);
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

  testWidgets('لا حسب الجهاز ولا بحث ولا مجموعات، المظهر مباشرة', (t) async {
    await _pump(t);
    expect(find.textContaining('حسب النظام'), findsNothing);
    expect(find.textContaining('حسب الجهاز'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('المظهر واللغة'), findsOneWidget);
    for (final gone in ['الصلاة والأذان', 'الخصوصية والبيانات']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.text('وضع المظهر'), findsOneWidget);
    // اللغة أول درج، قبل وضع المظهر.
    expect(
      t.getTopLeft(find.text('اللغة')).dy,
      lessThan(t.getTopLeft(find.text('وضع المظهر')).dy),
    );
    expect(find.text('تأكيد وتفعيل'), findsNothing);
    expect(find.text('بانتظار التأكيد'), findsNothing);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الوضع الليلي يتطبق فورًا بلا تأكيد', (t) async {
    await _pump(t);
    await _tapVisible(t, find.text('ليلي'));
    expect(ThemeController.instance.mode.value, ThemeMode.dark);
    expect(find.text('تأكيد وتفعيل'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_mode'), 'dark');
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الخط وحجمه يتطبقان فورًا، وعادي في النص يرجّع الطبيعي', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await _pump(t);
    await _tapVisible(t, find.text('خط الورقة'));
    expect(ThemeController.instance.font.value, ThalabFont.readexPro);

    // الحالي ١٫٠ يعلّم «عادي» وحده، ولا درجات أخرى أصلًا.
    expect(find.text('عادي'), findsOneWidget);
    expect(find.text('الأكبر'), findsNothing);
    bool selected(String label) => t
        .getSemantics(find.bySemanticsLabel(label))
        .hasFlag(ui.SemanticsFlag.isSelected);
    expect(selected('عادي'), isTrue);
    expect(selected('أصغر'), isFalse);
    expect(selected('أكبر'), isFalse);

    // RTL: أصغر يمين، عادي في النص، أكبر شمال.
    final smallerX = t.getCenter(find.text('أصغر')).dx;
    final normalX = t.getCenter(find.text('عادي')).dx;
    final largerX = t.getCenter(find.text('أكبر')).dx;
    expect(smallerX, greaterThan(normalX));
    expect(normalX, greaterThan(largerX));

    // أهداف لمس الأزرار الثلاثة لا تقل عن ٤٨ ارتفاعًا وعرضًا.
    for (final label in ['أصغر', 'عادي', 'أكبر']) {
      final size = t.getSize(find.bySemanticsLabel(label));
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
    }

    final prefs = await SharedPreferences.getInstance();
    await _tapVisible(t, find.text('أكبر'));
    expect(ThemeController.instance.textScale.value, 1.15);
    expect(prefs.getDouble('app_text_scale'), 1.15);
    expect(selected('أكبر'), isTrue);
    expect(selected('عادي'), isFalse);

    // الرجوع للطبيعي دوسة صريحة على «عادي» وتتحفظ ١٫٠.
    await _tapVisible(t, find.text('عادي'));
    expect(ThemeController.instance.textScale.value, 1.0);
    expect(prefs.getDouble('app_text_scale'), 1.0);
    expect(selected('عادي'), isTrue);

    await _tapVisible(t, find.text('أصغر'));
    expect(ThemeController.instance.textScale.value, 0.85);
    expect(prefs.getDouble('app_text_scale'), 0.85);
    // دوس الحالي تاني يبقيه؛ الإلغاء الضمني القديم راح.
    await _tapVisible(t, find.text('أصغر'));
    expect(ThemeController.instance.textScale.value, 0.85);
    await _tapVisible(t, find.text('عادي'));
    expect(ThemeController.instance.textScale.value, 1.0);
    expect(t.takeException(), isNull);
    semantics.dispose();
    await unmountScreen(t);
  });

  test('اختيار أصغر/عادي/أكبر المحفوظ يبقى كما هو عند التحميل', () async {
    for (final scale in [0.85, 1.0, 1.15]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'app_theme_mode': 'light',
        'app_text_scale': scale,
      });
      await ThemeController.instance.load();
      expect(ThemeController.instance.textScale.value, scale);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('app_text_scale'), scale);
    }
  });

  testWidgets('إنجليزي ليلي ضيق ٣٢٠ وبأكبر تكبير: Normal في النص بلا فيض', (
    t,
  ) async {
    ThemeController.instance.mode.value = ThemeMode.dark;
    LocaleController.instance.locale.value = LocaleController.english;
    ThemeController.instance.textScale.value = 1.15;
    await _pump(
      t,
      locale: LocaleController.english,
      dark: true,
      textScale: 1.6,
      size: const Size(880, 2340),
    );
    await t.scrollUntilVisible(
      find.text('Normal'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    // LTR: Smaller شمال، Normal في النص، Larger يمين.
    final smallerX = t.getCenter(find.text('Smaller')).dx;
    final normalX = t.getCenter(find.text('Normal')).dx;
    final largerX = t.getCenter(find.text('Larger')).dx;
    expect(smallerX, lessThan(normalX));
    expect(normalX, lessThan(largerX));
    for (final label in ['Smaller', 'Normal', 'Larger']) {
      final size = t.getSize(find.bySemanticsLabel(label));
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
    }
    await _tapVisible(t, find.text('Normal'));
    expect(ThemeController.instance.textScale.value, 1.0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('app_text_scale'), 1.0);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('اللون واللغة يتطبقان فورًا بلا تأكيد أو إلغاء', (t) async {
    await _pump(t);
    await _tapVisible(t, find.bySemanticsLabel('الأزرق الملكي'));
    expect(ThemeController.instance.accent.value, ThalabAccentPreset.royalBlue);
    expect(find.text('بانتظار التأكيد'), findsNothing);
    expect(find.text('تأكيد وتفعيل'), findsNothing);
    expect(find.text('إلغاء'), findsNothing);

    // درج اللغة فوق: نرجع لأعلى القائمة حتى يُبنى من جديد.
    await t.drag(find.byType(ListView), const Offset(0, 1600));
    await t.pumpAndSettle();
    await _tapVisible(t, find.text('English').last);
    expect(LocaleController.instance.locale.value, LocaleController.english);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'en');
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('درج الويدجت ينقل لتخصيصها واختصاراتها FIFO بأربعة دائمًا', (
    t,
  ) async {
    await _pump(t);
    await _tapVisible(t, find.text('الويدجت'));
    await t.pumpAndSettle();
    expect(find.text('تخصيص الويدجت'), findsOneWidget);
    for (final gone in [
      'الرجوع للكحلي المعتمد',
      'أسماء الاختصارات',
      'السطح',
      'شفافية السطح',
      'لون اللمسة',
      'استدارة الحواف',
      'يُطبق فورًا على الويدجت الموجودة',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    // مفاتيح ويدجت الصلاة الخمسة موجودة.
    await t.scrollUntilVisible(
      find.text('الثواني في العدّاد'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    for (final label in [
      'ويدجت الصلاة',
      'الثعلب الصغير',
      'الموقع',
      'التاريخ الهجري',
      'أيقونات المواقيت',
      'الثواني في العدّاد',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await _tapVisible(t, find.text('اختر ٤ تظهر على الشاشة الرئيسية'));
    // دوس غير المختار يحل محل أقدم مختار: المصحف يخرج.
    await _tapVisible(t, find.text('القبلة'));
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('widget_custom_shortcuts'), [
      'adhkar',
      'gallery',
      'more',
      'qibla',
    ]);
    // دوس المختار لا يفعل شيئًا.
    await _tapVisible(t, find.text('المزيد'));
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('widget_custom_shortcuts'), [
      'adhkar',
      'gallery',
      'more',
      'qibla',
    ]);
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

  test('درجة الخط ١٫٣ اليتيمة تُرحَّل إلى «أكبر» ١٫١٥ وتُحفظ', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_theme_mode': 'light',
      'app_text_scale': 1.3,
    });
    await ThemeController.instance.load();
    expect(ThemeController.instance.textScale.value, 1.15);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('app_text_scale'), 1.15);
  });

  testWidgets('إعادة الضبط ترجع الافتراضي بعد تأكيد وبلا مساس باللغة', (
    t,
  ) async {
    ThemeController.instance.mode.value = ThemeMode.dark;
    ThemeController.instance.font.value = ThalabFont.readexPro;
    ThemeController.instance.textScale.value = 1.15;
    await _pump(t);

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
