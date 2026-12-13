// تبويب رفيق الرئيسي: تنظيم الأقسام واختصارات الأركان ووصول وتوطين.
// البلاطات تعرض حالة حقيقية، و«آياتي» اختصار من الرئيسية بعدّاد العلامات،
// وبلاطة الحصن لا تدّعي اكتمال الكتاب (هي مختارات).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/main.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester t, {Locale locale = const Locale('ar', 'EG')}) async {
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
      'khatmah_pages_read': 120,
      'quran_verse_marks_json':
          '[{"s":2,"v":255,"b":true,"t":1},{"s":1,"v":1,"h":true,"t":2}]',
    });
  });

  testWidgets('الرئيسية منظمة: وصول سريع وكل الأركان باختصارات', (t) async {
    final semantics = t.ensureSemantics();
    await _pump(t);
    expect(t.takeException(), isNull);
    expect(find.text('وصول سريع'), findsOneWidget);
    expect(find.text('المصحف'), findsOneWidget);
    expect(find.text('الأذكار'), findsOneWidget);
    expect(find.text('السبحة'), findsOneWidget);
    expect(find.text('القبلة'), findsOneWidget);
    expect(find.text('التقويم'), findsOneWidget);
    // اختصار «آياتي» بعدّاد العلامات الفعلي (علامتان في التخزين).
    expect(find.text('آياتي'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'آياتي، 2،')), findsOneWidget);
    // تسميات وصول صريحة لأزرار الأيقونات والبطاقات.
    expect(find.bySemanticsLabel('الإشعارات والأذان'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'الصلاة القادمة:')), findsOneWidget);
    semantics.dispose();
    await unmountScreen(t);
  });

  testWidgets('بلاطة الحصن صادقة: مختارات لا «كامل»', (t) async {
    await _pump(t);
    expect(find.text('مختارات من حصن المسلم'), findsOneWidget);
    expect(find.text('كامل'), findsNothing);
    await unmountScreen(t);
  });

  testWidgets('نصوص الرئيسية بالإنجليزية عند اختيارها', (t) async {
    await _pump(t, locale: const Locale('en'));
    expect(t.takeException(), isNull);
    expect(find.text('Quick access'), findsOneWidget);
    expect(find.text('Mushaf'), findsOneWidget);
    expect(find.text('My verses'), findsOneWidget);
    expect(find.text('Selections from Hisn al-Muslim'), findsOneWidget);
    await unmountScreen(t);
  });
}
