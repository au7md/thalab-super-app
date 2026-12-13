import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/utilities/gis_projects.dart';
import 'package:thalab_app/features/more/utilities/gis_tools.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Locale locale, void Function(BuildContext) open) {
  return MaterialApp(
    theme: ThalabTheme.lightTheme,
    locale: locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(
    WidgetTester t, Locale locale, void Function(BuildContext) open) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(locale, open));
  await t.pumpAndSettle();
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('قطعة الأرض بالعربية: حساب وحفظ مشروع واسترجاعه', (t) async {
    await _open(t, const Locale('ar'), GisTools.showPolygonArea);
    expect(find.text('مساحة ومحيط قطعة أرض'), findsOneWidget);
    expect(find.text('لا مشاريع محفوظة بعد'), findsOneWidget);

    final fields = find.byType(TextField);
    await t.enterText(fields.first, '0 0\n100 0\n100 100\n0 100');
    await t.pumpAndSettle();
    expect(find.textContaining('10000'), findsWidgets);

    await t.enterText(fields.last, 'قطعة الاختبار');
    await t.ensureVisible(find.text('حفظ كمشروع'));
    await t.tap(find.text('حفظ كمشروع'));
    await t.pumpAndSettle();
    expect(find.text('قطعة الاختبار'), findsWidgets);

    final prefs = await SharedPreferences.getInstance();
    final saved = decodeGisProjects(prefs.getString(gisProjectsPrefsKey));
    expect(saved.length, 1);
    expect(saved.first.points.length, 4);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('UTM بالإنجليزية مع تحذير مدى صادق', (t) async {
    await _open(t, const Locale('en'), GisTools.showUtm);
    expect(find.text('UTM ⇄ geographic coordinates'), findsOneWidget);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), '-82');
    await t.enterText(fields.at(1), '31');
    await t.pumpAndSettle();
    expect(find.textContaining('80°S to 84°N'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('الميزانية بالعربية: خطأ إغلاق ظاهر', (t) async {
    await _open(t, const Locale('ar'), GisTools.showLeveling);
    expect(find.text('جدول الميزانية (Leveling)'), findsOneWidget);
    expect(find.text('منسوب الإغلاق المعلوم (اختياري)'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
