// تهيئة مشتركة لاختبارات الشاشات: خطوط الريبو، وmocks للتخزين، وهيكل التطبيق.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// يحمّل خطوط الريبو تحت الأسماء اللي google_fonts بيسجّلها، عشان الاختبار
/// مايحاولش يجيب حاجة من الشبكة (اللي مقفولة) فيرجع خط من غير حروف عربي.
Future<void> loadFonts() async {
  // rootBundle يحتاج ربطًا مهيأً؛ ملفات بلا testWidgets لا تهيئه وحدها.
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> one(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  }

  GoogleFonts.config.allowRuntimeFetching = false;
  const readex = [
    'assets/fonts/ReadexPro-Regular.ttf',
    'assets/fonts/ReadexPro-Medium.ttf',
    'assets/fonts/ReadexPro-Bold.ttf',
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
    // GEN-27: العائلة المحزومة نفسها اللي الثيم مثبّت عليها.
    'Readex Pro',
  ]) {
    await one(fam, readex);
  }
  await one('Cairo', const [
    'assets/fonts/Cairo-Regular.ttf',
    'assets/fonts/Cairo-Medium.ttf',
    'assets/fonts/Cairo-SemiBold.ttf',
    'assets/fonts/Cairo-Bold.ttf',
  ]);
  await one('Amiri', const [
    'assets/google_fonts/Amiri-Regular.ttf',
    'assets/google_fonts/Amiri-Bold.ttf',
  ]);
  for (final fam in const ['AmiriQuran', 'AmiriQuran_regular']) {
    await one(fam, const ['assets/google_fonts/AmiriQuran-Regular.ttf']);
  }
}

/// قيم التخزين اللي الشاشات بتقراها في أول بناء.
void seedPreferences() {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'mushaf_offline_downloaded': true,
    'mushaf_asked_offline_download': true,
    'mushaf_legacy_png_cleared': true,
  });
}

Widget appFor(Widget home, {double textScale = 1.0}) {
  final theme = ThalabTheme.lightTheme.copyWith(
    textTheme: ThalabTheme.lightTheme.textTheme.apply(fontFamily: 'ReadexPro'),
  );
  return MaterialApp(
    theme: theme,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: textScale == 1.0
        ? null
        : (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child ?? const SizedBox.shrink(),
          ),
    home: home,
  );
}

/// يرسم الشاشة على مقاس موبايل حديث، ويترك الإطارات تستقر.
Future<void> renderScreen(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(appFor(screen, textScale: textScale));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// يفك الشاشة ويصفّي أي مؤقتات معلّقة (بعض الشاشات بتطلب إعادة تخطيط
/// لما خطوط النظام تتغير)، عشان الاختبار مايفشلش بـ"animation is still running".
Future<void> unmountScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}
