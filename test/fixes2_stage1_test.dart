// إصلاحات ٢ — المرحلة الأولى: ثعلب شفاف داخل التطبيق، قارئ ذكر
// غير مضغوط (لا أسهم جانبية)، ونهاية رئيسية نظيفة بلا سطر شرح.
// ignore_for_file: deprecated_member_use
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';
import 'package:thalab_app/features/rafiq/rafiq_tab.dart';
import 'package:thalab_app/main.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

const _items = [
  DhikrItem(
    text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
    reference: '',
    count: 3,
    category: 'أذكار الصباح',
    source: 'رواه مسلم • ٢٧٢٣',
    sourceStatus: DhikrSourceStatus.verified,
  ),
  DhikrItem(
    text: 'الْحَمْدُ لِلَّهِ',
    reference: '',
    count: 1,
    category: 'أذكار الصباح',
    source: 'رواه مسلم • ٢٧٢٣',
    sourceStatus: DhikrSourceStatus.verified,
  ),
  DhikrItem(
    text: 'اللَّهُ أَكْبَرُ',
    reference: '',
    count: 1,
    category: 'أذكار الصباح',
    source: 'رواه مسلم • ٢٧٢٣',
    sourceStatus: DhikrSourceStatus.verified,
  ),
];

void main() {
  setUpAll(loadFonts);

  test('أصل الثعلب داخل التطبيق شفاف تمامًا بلا قرص أسود', () async {
    final data = await rootBundle.load(foxTransparentAsset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(bytes, isNotNull);
    final px = bytes!.buffer.asUint8List();
    int alphaAt(int x, int y) => px[(y * image.width + x) * 4 + 3];
    // الحواف والفراغ المحصور تحت خد الثعلب شفافة.
    expect(alphaAt(0, 0), 0);
    expect(alphaAt(image.width - 1, 0), 0);
    expect(alphaAt(0, image.height - 1), 0);
    expect(alphaAt(image.width - 1, image.height - 1), 0);
    expect(alphaAt(340, 380), 0);
    var opaque = 0;
    var darkOpaque = 0;
    for (var i = 0; i < px.length; i += 4) {
      if (px[i + 3] > 200) {
        opaque++;
        if (px[i] < 30 && px[i + 1] < 30 && px[i + 2] < 30) darkOpaque++;
      }
    }
    final total = image.width * image.height;
    // شكل الثعلب فقط: لا قرص/مربع معتم يملأ الصورة.
    expect(opaque / total, lessThan(0.45));
    expect(darkOpaque / total, lessThan(0.08));
  });

  testWidgets('قارئ الذكر: لا أسهم جانبية والسابق/التالي أسفل البطاقة', (
    t,
  ) async {
    seedPreferences();
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      appFor(
        const AdhkarReaderScreen(
          title: 'أذكار الصباح',
          categoryKey: 'sabah',
          items: _items,
          accent: Color(0xFFD97706),
        ),
      ),
    );
    await _pump(t);
    expect(t.takeException(), isNull);
    expect(find.text('1 من 3'), findsOneWidget);
    // شارة المصدر سطر واحد، وأدوات الخط/النسخ موجودة.
    expect(find.text('رواه مسلم • ٢٧٢٣'), findsOneWidget);
    expect(find.byTooltip('تصغير الخط'), findsOneWidget);
    expect(find.byTooltip('تكبير الخط'), findsOneWidget);
    expect(find.byTooltip('نسخ الذكر'), findsOneWidget);
    // السابق/التالي في صف واحد أسفل الشاشة، لا بجانب البطاقة.
    final prev = t.getCenter(find.byTooltip('الذكر السابق'));
    final next = t.getCenter(find.byTooltip('الذكر التالي'));
    final dhikr = t.getCenter(find.text('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'));
    expect((prev.dy - next.dy).abs(), lessThan(2));
    expect(prev.dy, greaterThan(dhikr.dy + 120));
    expect(next.dy, greaterThan(680));
    // زر العودة للحالي مخفي وأنت على الحالي.
    expect(
      t
          .widget<AnimatedOpacity>(
            find.byKey(const ValueKey('adhkar_return_pill_opacity')),
          )
          .opacity,
      0,
    );
    // التالي ينقل للعرض ويظهر زر العودة برقم الحالي، والعودة ترجع له.
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(find.text('2 من 3'), findsOneWidget);
    expect(find.text('عودة للذكر الحالي (1 من 3)'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('adhkar_return_pill')));
    await _pump(t, 3);
    expect(find.text('1 من 3'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('قارئ الذكر على شاشة قصيرة وخط مكبّر بلا فيض', (t) async {
    seedPreferences();
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      appFor(
        const AdhkarReaderScreen(
          title: 'أذكار الصباح',
          categoryKey: 'sabah',
          items: _items,
          accent: Color(0xFFD97706),
        ),
        textScale: 1.3,
      ),
    );
    await _pump(t);
    expect(t.takeException(), isNull);
    expect(find.byTooltip('الذكر التالي'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('نهاية الرئيسية: الرسالة وحدها بلا سطر شرح تحتها', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'perm_flow_done_v2': true,
      'quran_last_page': 120,
    });
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(appFor(const Scaffold(body: RafiqTab())));
    await _pump(t);
    for (
      var i = 0;
      i < 10 && find.text('تقبل الله منك يا أحمد').evaluate().isEmpty;
      i++
    ) {
      await t.drag(find.byType(ListView).first, const Offset(0, -700));
      await _pump(t, 3);
    }
    expect(find.text('تقبل الله منك يا أحمد'), findsOneWidget);
    expect(find.textContaining('ده آخر الصفحة'), findsNothing);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
