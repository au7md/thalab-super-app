// تصميم التقويم بالمحاكاة المعتمدة: شهري بمبدّل في النص وحده،
// بلا دائرة وبلا «العودة لليوم» وبلا قسم مناسبات مكرر؛ المناسبات
// بتفاصيلها كاملة كما هي؛ والمحوّل بتسميات فوق الحقول وسنة واسعة.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/hijri_events_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(int tab) => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: const Locale('ar', 'EG'),
  supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: HijriEventsScreen(initialTab: tab),
);

Future<void> _pump(WidgetTester t, int tab) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(tab));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('الشهري 360×800: مبدّل في النص وبلا تكرار', (t) async {
    await _pump(t, 1);
    expect(find.text('هجري ✓'), findsOneWidget);
    expect(find.text('ميلادي'), findsOneWidget);
    // المبدّل في النص بالظبط لوحده في السطر.
    final segCenter = t.getCenter(find.text('هجري ✓')).dx;
    final gregCenter = t.getCenter(find.text('ميلادي')).dx;
    expect((segCenter + gregCenter) / 2, closeTo(180, 3));
    expect(find.text('العودة لليوم'), findsNothing);
    expect(find.text('المناسبات الإسلامية القادمة'), findsNothing);
    for (var i = 0; i < 4; i++) {
      await t.drag(
        find.byType(ListView).hitTestable().first,
        const Offset(0, -500),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('المناسبات الإسلامية القادمة'), findsNothing);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('المناسبات: التفاصيل والفضل محفوظة كما هي', (t) async {
    await _pump(t, 0);
    expect(find.text('المناسبات الإسلامية القادمة'), findsOneWidget);
    for (
      var i = 0;
      i < 8 && find.textContaining('أول أيام شهر الصيام').evaluate().isEmpty;
      i++
    ) {
      await t.drag(
        find.byType(ListView).hitTestable().first,
        const Offset(0, -500),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('أول أيام شهر الصيام'), findsOneWidget);
    expect(find.textContaining('تُفتح فيه أبواب الجنة'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('المحوّل: تسمية فوق الحقل وسنة واسعة ظاهرة', (t) async {
    await _pump(t, 2);
    expect(find.byType(TextField), findsNWidgets(3));
    final labelTop = t.getTopLeft(find.text('السنة الهجرية')).dy;
    final fieldTop = t.getTopLeft(find.byType(TextField).at(2)).dy;
    expect(labelTop, lessThan(fieldTop));
    expect(
      t.getSize(find.byType(TextField).at(2)).width,
      greaterThan(t.getSize(find.byType(TextField).at(0)).width),
    );
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
