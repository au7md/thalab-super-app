// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/religious_radio_data.dart';
import 'package:thalab_app/features/rafiq/religious_radio_player.dart';
import 'package:thalab_app/features/rafiq/religious_radio_screen.dart';

Widget _app(Widget home, {Locale locale = const Locale('ar')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

Future<void> _pumpRadio(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  setUp(ReligiousRadioPlayer.resetForTest);
  testWidgets('shows Cairo hero and organized groups without tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const ReligiousRadioScreen(initialStations: curatedRadioStations)),
    );
    await _pumpRadio(tester);

    expect(find.text('إذاعة القرآن الكريم'), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsWidgets);
    expect(find.text('بث مباشر الآن'), findsWidgets);
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('المحطات'), findsNothing);
    expect(find.text('الجدول'), findsNothing);
    expect(find.text('الباقات'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('إذاعات رسمية'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('إذاعات رسمية'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('إذاعات الشيوخ'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('إذاعات الشيوخ'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('باقات هادئة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('باقات هادئة'), findsOneWidget);
  });

  testWidgets('tapping a station card opens the full player', (tester) async {
    await tester.pumpWidget(
      _app(const ReligiousRadioScreen(initialStations: curatedRadioStations)),
    );
    await _pumpRadio(tester);

    await tester.tap(find.text('إذاعة القرآن الكريم من القاهرة').first);
    await _pumpRadio(tester);

    expect(find.byType(ReligiousRadioPlayer), findsOneWidget);
    expect(find.text('مشغل الإذاعة'), findsOneWidget);
    expect(find.text('بث مباشر الآن'), findsWidgets);
    await tester.scrollUntilVisible(find.text('المفضلة'), 200);
    expect(find.text('المفضلة'), findsOneWidget);
    expect(find.text('مؤقت النوم'), findsOneWidget);
    expect(find.text('مشاركة'), findsOneWidget);
  });

  testWidgets('search filters stations by name', (tester) async {
    await tester.pumpWidget(
      _app(const ReligiousRadioScreen(initialStations: curatedRadioStations)),
    );
    await _pumpRadio(tester);

    await tester.enterText(find.byType(TextField), 'المنشاوي');
    await _pumpRadio(tester);
    expect(find.text('إذاعة الشيخ محمد صديق المنشاوي'), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsNothing);
  });

  testWidgets('English locale shows English station names', (tester) async {
    await tester.pumpWidget(
      _app(
        const ReligiousRadioScreen(initialStations: curatedRadioStations),
        locale: const Locale('en'),
      ),
    );
    await _pumpRadio(tester);
    expect(find.text('Quran Radio'), findsOneWidget);
    expect(find.text('Quran Radio from Cairo'), findsWidgets);
    expect(find.text('Live now'), findsWidgets);
  });
}
