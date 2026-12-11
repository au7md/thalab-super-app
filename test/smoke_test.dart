// اختبارات دخان: كل شاشة أساسية تفتح وتترسم من غير استثناء.
// الهدف حماية من الانحدار السريع — مش اختبار تفاصيل.
//
// التشغيل: flutter test test/smoke_test.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_screen.dart';
import 'package:thalab_app/features/rafiq/prayer_times_screen.dart';

/// يحمّل خطوط الريبو تحت الأسماء اللي google_fonts بيسجّلها، عشان الاختبار
/// مايحاولش يجيب حاجة من الشبكة (اللي مقفولة) فيرجع خط من غير حروف عربي.
Future<void> _loadFonts() async {
  Future<void> one(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  }

  GoogleFonts.config.allowRuntimeFetching = false;
  const readex = [
    'assets/google_fonts/ReadexPro-Regular.ttf',
    'assets/google_fonts/ReadexPro-Medium.ttf',
    'assets/google_fonts/ReadexPro-Bold.ttf',
  ];
  for (final fam in const [
    'Roboto',
    'FlutterTest',
    'Ahem',
    'ReadexPro',
    'ReadexPro_regular',
    'ReadexPro_medium',
    'ReadexPro_bold',
    'ReadexPro_semibold',
    'ReadexPro_500',
    'ReadexPro_600',
    'ReadexPro_700',
  ]) {
    await one(fam, readex);
  }
  await one('Amiri', const [
    'assets/google_fonts/Amiri-Regular.ttf',
    'assets/google_fonts/Amiri-Bold.ttf',
  ]);
  for (final fam in const ['AmiriQuran', 'AmiriQuran_regular']) {
    await one(fam, const ['assets/google_fonts/AmiriQuran-Regular.ttf']);
  }
}

Widget _app(Widget home) {
  final theme = ThalabTheme.lightTheme.copyWith(
    textTheme: ThalabTheme.lightTheme.textTheme.apply(fontFamily: 'ReadexPro'),
  );
  return MaterialApp(
    theme: theme,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

/// يرسم الشاشة، يستهلك أي استثناء من إضافات المنصة (مفيش حساسات ولا ملفات
/// في بيئة الاختبار)، ويرجّع أول استثناء حقيقي لو فيه.
Future<void> _render(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_app(screen));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// يفك الشاشة ويصفّي أي مؤقتات معلّقة، عشان الاختبار مايفشلش بسبب
/// "animation is still running" وقت التخلّص.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  // بعض الشاشات بتطلب إعادة تخطيط لما خطوط النظام تتغير؛ بنسيبها تتنفّذ
  // قبل نهاية الاختبار عشان مايفشلش بـ"animation is still running".
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  setUpAll(_loadFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mushaf_offline_downloaded': true,
      'mushaf_asked_offline_download': true,
      'mushaf_legacy_png_cleared': true,
      'quran_is_image_mode': false,
      'quran_font_size': 23.0,
    });
  });

  testWidgets('شاشة المصحف تفتح وتترسم', (t) async {
    await _render(t, const QuranScreen());
    expect(find.byType(QuranScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await _unmount(t);
  });

  testWidgets('شاشة الأذكار تفتح وتترسم', (t) async {
    await _render(t, const AdhkarScreen());
    expect(find.byType(AdhkarScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await _unmount(t);
  });

  testWidgets('شاشة مواقيت الصلاة تفتح وتترسم', (t) async {
    await _render(t, const PrayerTimesScreen());
    expect(find.byType(PrayerTimesScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await _unmount(t);
  });
}
