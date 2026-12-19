// درجة أ المعتمدة لواجهة الأذكار وشاشة الذكر على مقاس موبايل حقيقي
// ٣٦٠×٨٠٠: بلاطات بمشاهد ٢×٣ وقلب مفضلة بلا مرشحات، وقارئ بمشهد
// ودوائر اختصار ثلاث فقط في سطر المصدر، بلا فيض تخطيط.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_scene.dart';

import 'support/screen_harness.dart';

Future<void> _render360(
  WidgetTester t,
  Widget screen, {
  double textScale = 1.0,
}) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(appFor(screen, textScale: textScale));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('واجهة الأذكار أ: ٦ بلاطات بمشاهد وقلب مفضلة بلا فيض', (t) async {
    seedPreferences();
    await _render360(t, const AdhkarHubScreen());
    expect(t.takeException(), isNull);
    // ٦ بلاطات + مشهد شريط الأسماء الحسنى السفلي.
    expect(find.byType(AdhkarScene), findsNWidgets(7));
    expect(find.text('أذكار الصباح'), findsWidgets);
    expect(find.text('الرقية الشرعية'), findsOneWidget);
    expect(find.text('الأسماء الحسنى'), findsOneWidget);
    // قلب المفضلة وبجانبه زر رجوع صغير (محاكاة معتمدة)، ولا مرشحات.
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('لم أكملها'), findsNothing);
    expect(find.textContaining('الآن وقتها'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('واجهة الأذكار عند خط نظام 1.5 بلا فيض', (t) async {
    seedPreferences();
    await _render360(t, const AdhkarHubScreen(), textScale: 1.5);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('شاشة الذكر: مشهد وثلاث أدوات وعدّاد دائري كبير بلا فيض', (
    t,
  ) async {
    seedPreferences();
    await _render360(
      t,
      AdhkarReaderScreen(
        title: 'أذكار الصباح',
        categoryKey: 'sabah',
        items: AdhkarRepository.morningAdhkar,
        accent: const Color(0xFFD97706),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.byType(AdhkarScene), findsOneWidget);
    expect(find.textContaining('أتممت 0 من'), findsOneWidget);
    // الاختصارات ثلاثة فقط في سطر المصدر.
    expect(find.byTooltip('تصغير الخط'), findsOneWidget);
    expect(find.byTooltip('تكبير الخط'), findsOneWidget);
    expect(find.byTooltip('نسخ الذكر'), findsOneWidget);
    expect(find.byTooltip('الوضع الليلي'), findsNothing);
    expect(find.byTooltip('مشاركة الذكر'), findsNothing);
    expect(find.byTooltip('إعادة من البداية'), findsNothing);
    expect(find.textContaining('اضغط للعدّ'), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_counter')), findsOneWidget);
    expect(find.byTooltip('الذكر السابق'), findsOneWidget);
    expect(find.byTooltip('الذكر التالي'), findsOneWidget);
    expect(find.text('أذكار الصباح'), findsOneWidget);

    // تكبير الخط يُحفظ ويبقى بعد إعادة الفتح.
    await t.tap(find.byTooltip('تكبير الخط'));
    await t.pump(const Duration(milliseconds: 200));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('adhkar_font_size'), 26);
    await unmountScreen(t);
  });
}
