// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/religious_radio_data.dart';
import 'package:thalab_app/features/rafiq/religious_radio_player.dart';
import 'package:thalab_app/features/rafiq/religious_radio_screen.dart';

const _station = RadioStation(
  id: 'radio-test',
  name: 'إذاعة القرآن الكريم',
  category: RadioCategory.quran,
  country: 'مصر',
  language: 'العربية',
  description: 'إذاعة قرآنية',
  streamUrl: 'https://radio.example/stream',
  sourceName: 'Test source',
  sourceUrl: 'https://example.com/',
);

Future<void> _pumpRadio(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('shows the four required tabs in order and live card', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        home: ReligiousRadioScreen(initialStations: [_station]),
      ),
    );
    await _pumpRadio(tester);

    final tabTexts = tester
        .widgetList<Text>(
          find.descendant(of: find.byType(TabBar), matching: find.byType(Text)),
        )
        .map((text) => text.data)
        .toList();
    expect(tabTexts, ['المحطات', 'الجدول', 'الباقات', 'المحفوظة']);
    expect(find.text('مباشر'), findsOneWidget);
    expect(find.text(_station.name), findsWidgets);
    expect(find.byTooltip('تشغيل'), findsOneWidget);
  });

  testWidgets('tapping the live card opens its radio player', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        home: ReligiousRadioScreen(initialStations: [_station]),
      ),
    );
    await _pumpRadio(tester);
    await tester.tap(find.text(_station.name).first);
    await _pumpRadio(tester);
    expect(find.text('مشغل الإذاعة'), findsOneWidget);
  });

  testWidgets('schedule tab shows honest continuous-broadcast state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        home: ReligiousRadioScreen(initialStations: [_station]),
      ),
    );
    await _pumpRadio(tester);
    await tester.tap(find.text('الجدول'));
    await _pumpRadio(tester);
    expect(find.text('بث متواصل'), findsOneWidget);
  });

  testWidgets('bundle and saved tabs render their content', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        home: ReligiousRadioScreen(initialStations: [_station]),
      ),
    );
    await _pumpRadio(tester);

    await tester.tap(find.text('الباقات'));
    await _pumpRadio(tester);
    expect(find.text('باقة الفجر'), findsOneWidget);

    await tester.tap(find.text('المحفوظة'));
    await _pumpRadio(tester);
    expect(find.text('لم تحفظ محطات في المفضلة بعد.'), findsOneWidget);
  });

  testWidgets('player switches between live and station guide modes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        home: ReligiousRadioPlayer(station: _station, stations: [_station]),
      ),
    );
    await _pumpRadio(tester);
    expect(find.text('مباشر'), findsOneWidget);

    await tester.tap(find.byTooltip('دليل المحطة'));
    await _pumpRadio(tester);
    expect(find.text('عن المحطة'), findsOneWidget);
    expect(find.text('بث متواصل — لا يتوفر جدول منشور.'), findsOneWidget);

    await tester.tap(find.byTooltip('البث الحي'));
    await _pumpRadio(tester);
    expect(find.text('مباشر'), findsOneWidget);
  });
}
