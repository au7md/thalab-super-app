// تهيئة مشتركة لاختبارات الشاشات: خطوط الريبو، وmocks للتخزين، وهيكل التطبيق.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/design/tokens.dart';
import 'package:thalab_app/core/theme.dart';

/// يحمّل خطوط الريبو تحت الأسماء اللي google_fonts بيسجّلها، عشان الاختبار
/// مايحاولش يجيب حاجة من الشبكة (اللي مقفولة) فيرجع خط من غير حروف عربي.
Future<void> loadFonts() async {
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

/// قيم التخزين اللي الشاشات بتقراها في أول بناء.
void seedPreferences() {
  // أسبوع تجريبي لسجل العادات عشان عمود الأسبوع في اللقطة يبان بمعنى.
  final now = DateTime.now();
  String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final week = <String, int>{
    for (var i = 6; i >= 0; i--)
      key(DateTime(now.year, now.month, now.day).subtract(Duration(days: i))): [
        3,
        2,
        3,
        1,
        3,
        2,
        1
      ][6 - i],
  };
  SharedPreferences.setMockInitialValues(<String, Object>{
    'thalab_habit_history_json': jsonEncode(week),
    'daily_habits_goal': 3,
    'mushaf_offline_downloaded': true,
    'mushaf_asked_offline_download': true,
    'mushaf_legacy_png_cleared': true,
    'quran_is_image_mode': false,
    'quran_font_size': 23.0,
  });
}

Widget appFor(Widget home, {double textScale = 1.0, bool dark = false}) {
  final base = dark ? ThalabTheme.darkTheme : ThalabTheme.lightTheme;
  final theme = base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'ReadexPro'),
  );
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    // الخلفية بتيجي من توكنز التطبيق عشان اللقطة تعرض سطح الشاشة الحقيقي
    // بدل شفافية بتظهر سودا.
    builder: (context, child) {
      Widget body = child ?? const SizedBox.shrink();
      if (textScale != 1.0) {
        body = MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: body,
        );
      }
      return Container(
        decoration: BoxDecoration(gradient: ThalabPalette.background(context)),
        child: body,
      );
    },
    // الشاشات المدفوعة بتترسم في اللقطات على إنها الجذر، فسهم الرجوع التلقائي
    // بتاع الـAppBar مش بيظهر. بنلف الشاشة في مسار مدفوع عشان اللقطة تطابق
    // اللي المستخدم بيشوفه فعلاً.
    home: _PushedScreen(child: home),
  );
}

class _PushedScreen extends StatefulWidget {
  const _PushedScreen({required this.child});
  final Widget child;
  @override
  State<_PushedScreen> createState() => _PushedScreenState();
}

class _PushedScreenState extends State<_PushedScreen> {
  bool _pushed = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pushed) return;
    _pushed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => widget.child),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.shrink());
}

/// يحمّل صور الأصول (التميمة/اللوجو) قبل اللقطة، وإلا بتظهر دواير فاضية.
Future<void> precacheAppImages(WidgetTester tester) async {
  final context = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final asset in const [
      'assets/images/fox_head.png',
      'assets/images/app_logo.png',
    ]) {
      try {
        await precacheImage(AssetImage(asset), context);
      } catch (_) {
        // الأصل مش موجود في الاختبار؛ بنكمل من غيره.
      }
    }
  });
  await tester.pump();
}

/// يرسم الشاشة على مقاس موبايل حديث، ويترك الإطارات تستقر.
Future<void> renderScreen(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1.0,
  bool dark = false,
  double height = 2340,
}) async {
  tester.view.physicalSize = Size(1080, height);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(appFor(screen, textScale: textScale, dark: dark));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  // بعض الشاشات بتقرا من الملفات (تحميل المصحف مثلًا)، فبنسمح للـIO الحقيقي
  // يخلص قبل اللقطة بدل ما نلتقط شاشة تحميل.
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
  await tester.pump();
  await precacheAppImages(tester);
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// يفك الشاشة ويصفّي أي مؤقتات معلّقة (بعض الشاشات بتطلب إعادة تخطيط
/// لما خطوط النظام تتغير)، عشان الاختبار مايفشلش بـ"animation is still running".
Future<void> unmountScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}
