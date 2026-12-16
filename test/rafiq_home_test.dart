// تبويب رفيق الرئيسي: عدّاد الصلاة + ستة أبواب فقط (مصحف، أذكار،
// ويدجتا أذكار/سبحة وبطاقات: مصحف، أذكار، قبلة، تقويم، رمضان، رفيقي.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/main.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester t,
    {Locale locale = const Locale('ar', 'EG')}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: ThalabTheme.lightTheme,
    locale: locale,
    supportedLocales: LocaleController.supported,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const Scaffold(body: RafiqTab()),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'perm_flow_done_v2': true,
      'quran_last_page': 120,
    });
  });

  testWidgets('الرئيسية: عدّاد الصلاة والستة فقط', (t) async {
    final semantics = t.ensureSemantics();
    await _pump(t);
    expect(t.takeException(), isNull);
    expect(find.text('أركانك'), findsOneWidget);
    expect(find.text('صباحك عطر بذكر الله 🌿'), findsOneWidget);
    expect(find.text('اختصارات حيّة'), findsNothing);
    expect(find.text('حالتك الآن'), findsNothing);
    for (final title in [
      'المصحف',
      'الأذكار',
      'السبحة',
      'القبلة',
      'التقويم',
      'رمضان',
      'رفيقي',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    // لا أبواب/بطاقات محذوفة على الرئيسية.
    for (final gone in [
      'آياتي',
      'حفظي',
      'سجلّ صلاتي',
      'رفيق السفر',
      'التفسير',
      'القرّاء',
      'الحديث',
      'مختارات من حصن المسلم',
      'آية اليوم',
      'ختمتي',
      'رحلتك مع رفيق',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.bySemanticsLabel(RegExp(r'الصلاة القادمة:')), findsOneWidget);
    expect(find.bySemanticsLabel('الإشعارات والأذان'), findsNothing);
    semantics.dispose();
    await unmountScreen(t);
  });

  testWidgets('v11 ب على مقاس موبايل حقيقي بلا تجاوز', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: ThalabTheme.lightTheme,
      locale: const Locale('ar', 'EG'),
      supportedLocales: LocaleController.supported,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Scaffold(body: RafiqTab()),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(find.text('أركانك'), findsOneWidget);
    // الثعلب الشفاف يمين والإشعارات مكانه القديم يسارًا.
    final fox = t.getCenter(find.byType(FoxMascot));
    final bell = t.getCenter(find.byIcon(Icons.notifications_none_rounded));
    expect(fox.dx, greaterThan(bell.dx));
    // رفيقي ظاهر بالكامل فوق شريط التنقل على 360×800.
    expect(t.getBottomLeft(find.text('رفيقي')).dy, lessThan(700));
    await unmountScreen(t);
  });

  testWidgets('نصوص الرئيسية بالإنجليزية عند اختيارها', (t) async {
    await _pump(t, locale: const Locale('en'));
    expect(t.takeException(), isNull);
    expect(find.text('Your corners'), findsOneWidget);
    expect(find.text('Live shortcuts'), findsNothing);
    expect(find.text('Mushaf'), findsOneWidget);
    expect(find.text('Ramadan'), findsOneWidget);
    expect(find.text('My verses'), findsNothing);
    await unmountScreen(t);
  });
}
