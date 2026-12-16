// تصميم السبحة بمحاكاة v2 المعتمدة: كبسولة وضع عدّ واضحة، بطاقة
// ذكر بمعنى ونقاط، دائرة خرز، وشريط اختصارات واحد منظم بأربع خلايا
// (إعادة/الهدف بقيمته/ذكر جديد/أذكاري بعددها). بلا خط تقدم/إحصاءات.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/tasbih_screen.dart';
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
      home: const TasbihScreen(),
    );

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('السبحة 360×800 بالمحاكاة واختصارات منظمة', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app());
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('السبحة'), findsOneWidget);
    expect(find.text('سبّح بهدوء، عدّة بعد عدّة'), findsOneWidget);
    // كبسولة وضع العدّ باسم الوضع مكتوبًا.
    expect(find.text('اهتزاز'), findsOneWidget);
    expect(find.text('ذكرك الآن'), findsOneWidget);
    expect(find.text('تنزيه الله عن كل نقص'), findsOneWidget);
    expect(find.text('من 33'), findsOneWidget);
    expect(find.text('المس الدائرة للتسبيح'), findsOneWidget);
    expect(find.text('الجولة الأولى'), findsOneWidget);
    // شريط الاختصارات: اسم ووصف لكل خلية وقيم حية.
    expect(find.text('إعادة'), findsOneWidget);
    expect(find.text('من الصفر'), findsOneWidget);
    expect(find.text('الهدف'), findsOneWidget);
    expect(find.text('33 مرة'), findsOneWidget);
    expect(find.text('ذكر جديد'), findsOneWidget);
    expect(find.text('أضف ذكرك'), findsOneWidget);
    expect(find.text('أذكاري'), findsOneWidget);
    expect(find.text('8 أذكار'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
