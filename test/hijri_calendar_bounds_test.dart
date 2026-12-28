// R-13: تنقّل التقويم لا يتجاوز جدول أم القرى (1356–1500هـ).
// الأسهم وورقة القفز لشهر كانت تنقّل بلا حد، فعند أول شهر أو آخر
// شهر يرمي البناء ArgumentError من حزمة hijri. المطلوب: قصّ السنة
// داخل النطاق وتعطيل السهم عند الطرف الذي لا شهر بعده.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/hijri_dates.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/hijri_events_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app() => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: const Locale('ar', 'EG'),
  supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const HijriEventsScreen(initialTab: 1),
);

Future<void> _pumpCalendar(WidgetTester t) async {
  t.view.physicalSize = const Size(1080, 2700);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app());
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// يفتح ورقة القفز لشهر بالضغط على عنوان الشهر بين السهمين.
Future<void> _openJumpSheet(WidgetTester t) async {
  final prev = t.getCenter(find.byTooltip('الشهر السابق'));
  final next = t.getCenter(find.byTooltip('الشهر التالي'));
  await t.tapAt(Offset((prev.dx + next.dx) / 2, prev.dy));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  expect(find.text('الانتقال لشهر'), findsOneWidget);
}

IconButton _monthArrow(WidgetTester t, String tooltip) => t.widget<IconButton>(
  find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)),
);

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('قصّ التنقّل داخل نطاق أم القرى', () {
    test('السنة تُقصّ لطرفي الجدول', () {
      expect(HijriDates.clampYear(1200), HijriDates.minHijriYear);
      expect(HijriDates.clampYear(1600), HijriDates.maxHijriYear);
      expect(HijriDates.clampYear(1448), 1448);
    });

    test('إزاحة شهر عند الطرفين تبقى في مكانها ولا تتجاوز', () {
      expect(HijriDates.shiftMonth(1356, 1, -1), (year: 1356, month: 1));
      expect(HijriDates.shiftMonth(1500, 12, 1), (year: 1500, month: 12));
    });

    test('إزاحة شهر عادية تلفّ السنة كما كانت', () {
      expect(HijriDates.shiftMonth(1447, 12, 1), (year: 1448, month: 1));
      expect(HijriDates.shiftMonth(1448, 1, -1), (year: 1447, month: 12));
      expect(HijriDates.shiftMonth(1448, 6, 1), (year: 1448, month: 7));
    });

    test('سنة خارج النطاق أصلًا تُقصّ لأقرب طرف', () {
      expect(HijriDates.shiftMonth(1200, 6, -1), (year: 1356, month: 1));
      expect(HijriDates.shiftMonth(1600, 6, 1), (year: 1500, month: 12));
    });
  });

  testWidgets('أول شهر في الجدول: سهم السابق معطّل ولا انهيار', (t) async {
    await _pumpCalendar(t);
    await _openJumpSheet(t);
    // النزول بالسنة أبعد من أول الجدول بكثير: يجب أن تقف عند 1356.
    for (var i = 0; i < 200; i++) {
      await t.tap(find.byTooltip('السابق'), warnIfMissed: false);
      await t.pump();
    }
    expect(find.textContaining('1356'), findsWidgets);
    expect(find.textContaining('1355'), findsNothing);
    await t.tap(find.text('محرم'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(_monthArrow(t, 'الشهر السابق').onPressed, isNull);
    expect(_monthArrow(t, 'الشهر التالي').onPressed, isNotNull);
    await unmountScreen(t);
  });

  testWidgets('آخر شهر في الجدول: سهم التالي معطّل ولا انهيار', (t) async {
    await _pumpCalendar(t);
    await _openJumpSheet(t);
    // الصعود بالسنة أبعد من آخر الجدول بكثير: يجب أن تقف عند 1500.
    for (var i = 0; i < 200; i++) {
      await t.tap(find.byTooltip('التالي'), warnIfMissed: false);
      await t.pump();
    }
    expect(find.textContaining('1500'), findsWidgets);
    expect(find.textContaining('1501'), findsNothing);
    await t.tap(find.text('ذو الحجة'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(_monthArrow(t, 'الشهر التالي').onPressed, isNull);
    expect(_monthArrow(t, 'الشهر السابق').onPressed, isNotNull);
    await unmountScreen(t);
  });
}
