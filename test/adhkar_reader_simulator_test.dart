// عقد محاكاة «قارئ الذكر المستقل» المعتمدة: لا أسهم جانبية،
// بطاقة كاملة العرض، عدّاد ١٢٨ ينتقل وحده، زر عودة عائم عند
// الحاجة فقط، وعدّ محفوظ لكل ذكر — على بيانات أقسام حقيقية
// الشكل (لا أذكار المحاكاة الستة).
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

DhikrItem _item(String text, int count, [String source = 'رواه مسلم • ٢٦٩٢']) =>
    DhikrItem(
      text: text,
      reference: '',
      count: count,
      category: 'أذكار الصباح',
      source: source,
      sourceStatus: DhikrSourceStatus.verified,
    );

final _items = [
  _item('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 3),
  _item('الْحَمْدُ لِلَّهِ', 1),
  _item('اللَّهُ أَكْبَرُ', 100),
];

Widget _reader({List<DhikrItem>? items}) => AdhkarReaderScreen(
  title: 'أذكار الصباح',
  categoryKey: 'sabah',
  items: items ?? _items,
  accent: const Color(0xFFD97706),
);

Future<void> _open(WidgetTester t, {List<DhikrItem>? items}) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(appFor(_reader(items: items)));
  await _pump(t);
}

double _pillOpacity(WidgetTester t) => t
    .widget<AnimatedOpacity>(
      find.byKey(const ValueKey('adhkar_return_pill_opacity')),
    )
    .opacity;

void main() {
  setUpAll(loadFonts);

  testWidgets('الهندسة: بطاقة ١٤ هامشًا وعدّاد ١٢٨ ولا أسهم جانبية', (t) async {
    seedPreferences();
    await _open(t);
    expect(t.takeException(), isNull);

    final card = find.byKey(const ValueKey('adhkar_card'));
    final cardRect = t.getRect(card);
    expect(cardRect.left, 14);
    // كاملة العرض بهامش ١٤ من الجانبين، بلا فراغ القلب القديم.
    expect(cardRect.width, 360 - 28);
    final cardBox = t.widget<Container>(card);
    expect(cardBox.padding, const EdgeInsets.fromLTRB(20, 18, 20, 16));

    // نص الذكر ٢٤ بسطر ٢٫١ افتراضيًا.
    final dhikr = t.widget<Text>(find.text('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'));
    expect(dhikr.style!.fontSize, 24);
    expect(dhikr.style!.height, 2.1);

    // رأس المشهد: موضع وحالة وشريط ونقاط بعدد الأذكار.
    expect(find.text('1 من 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    final dots = t.widget<Row>(
      find.byKey(const ValueKey('adhkar_position_dots')),
    );
    expect(dots.children.length, 3);
    final bar = t.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('adhkar_progress_bar')),
    );
    expect(bar.value, 0);

    // شارة المصدر سطر واحد لا ينكسر، وتحتها سطر التكرار.
    final src = t.widget<Text>(find.text('رواه مسلم • ٢٦٩٢'));
    expect(src.maxLines, 1);
    expect(src.softWrap, isFalse);
    expect(
      t.getSize(find.byKey(const ValueKey('adhkar_source_badge'))).height,
      lessThan(40),
    );
    expect(find.text('يُقال 3 مرات'), findsOneWidget);

    // العدّاد الدائري ٩٦ أسفل البطاقة يمينًا، وكبسولة أدوات
    // أفقية (تكبير/تصغير/نسخ) بجانبه لا داخل البطاقة.
    final counter = find.byKey(const ValueKey('adhkar_counter'));
    expect(t.getSize(counter), const Size(84, 84));
    expect(t.getRect(counter).top, greaterThan(cardRect.bottom));
    final capsule = find.byKey(const ValueKey('adhkar_tools_capsule'));
    expect(capsule, findsOneWidget);
    expect(t.getRect(capsule).top, greaterThan(cardRect.bottom));
    expect(t.getCenter(counter).dx, greaterThan(t.getCenter(capsule).dx));
    expect(find.text('تكبير'), findsOneWidget);
    expect(find.text('تصغير'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('من 3 • اضغط للعدّ'), findsOneWidget);

    // السابق/التالي صف نحيف واحد أسفل العدّاد، لا بجانب البطاقة.
    final prev = t.getCenter(find.byTooltip('الذكر السابق'));
    final next = t.getCenter(find.byTooltip('الذكر التالي'));
    expect((prev.dy - next.dy).abs(), lessThan(2));
    expect(prev.dy, greaterThan(t.getRect(counter).bottom));
    // قلب المفضلة داخل كبسولة الأدوات تحت البطاقة مع
    // النسخ والتصغير والتكبير، والبطاقة كاملة العرض بلا
    // فراغ جانبي كان يتركه القلب على طرفها.
    final heart = find.byIcon(Icons.favorite_border_rounded);
    expect(heart, findsOneWidget);
    expect(find.text('المفضلة'), findsOneWidget);
    expect(t.getRect(capsule).contains(t.getCenter(heart)), isTrue);
    expect(cardRect.left, closeTo(t.getRect(capsule).left, 1));
    expect(cardRect.width, greaterThan(t.getRect(capsule).width));
    for (final icon in find.byType(Icon).evaluate()) {
      if ((icon.widget as Icon).icon == Icons.favorite_border_rounded) {
        continue;
      }
      final rect = t.getRect(find.byWidget(icon.widget));
      final besideCard =
          rect.center.dy > cardRect.top &&
          rect.center.dy < cardRect.bottom &&
          (rect.center.dx < cardRect.left + 4 ||
              rect.center.dx > cardRect.right - 4);
      expect(besideCard, isFalse, reason: 'أيقونة بجانب البطاقة: $rect');
    }

    // سطر التكرار بصيغه: مرة واحدة و١٠٠ مرة.
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(find.text('يُقال مرة واحدة'), findsOneWidget);
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(find.text('يُقال 100 مرة'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('العدّ محفوظ لكل ذكر والانتقال التلقائي لأول غير مُتمّ', (
    t,
  ) async {
    seedPreferences();
    await _open(t);
    final counter = find.byKey(const ValueKey('adhkar_counter'));

    await t.tap(counter);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(counter);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('2'), findsOneWidget);

    // تنقّل ذهابًا وإيابًا لا يضيّع العدّ.
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(find.text('2 من 3'), findsOneWidget);
    await t.tap(find.byTooltip('الذكر السابق'));
    await _pump(t, 3);
    expect(find.text('2'), findsOneWidget);

    // الإتمام: أخضر بـ✓ لحظة ثم انتقال وحده للتالي غير المُتمّ.
    await t.tap(counter);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    expect(find.text('تم بحمد الله • اضغط للإعادة'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 950));
    await _pump(t, 3);
    expect(find.text('2 من 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    final bar = t.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('adhkar_progress_bar')),
    );
    expect(bar.value, closeTo(1 / 3, 0.01));

    // الضغط على عدّاد ذكر مُتمّ يعيد عدّه من الصفر.
    await t.tap(find.byTooltip('الذكر السابق'));
    await _pump(t, 3);
    expect(find.text('تم بحمد الله • اضغط للإعادة'), findsOneWidget);
    await t.tap(counter);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('0'), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    await unmountScreen(t);
  });

  testWidgets('زر العودة العائم يظهر فقط بعيدًا عن الحالي ولا يضغط البطاقة', (
    t,
  ) async {
    seedPreferences();
    await _open(t);
    expect(_pillOpacity(t), 0);
    final cardHeight = t
        .getSize(find.byKey(const ValueKey('adhkar_card')))
        .height;

    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(_pillOpacity(t), 1);
    expect(find.text('عودة للذكر الحالي (1 من 3)'), findsOneWidget);
    // عائم: ارتفاع البطاقة لم يتغيّر بظهوره.
    expect(
      t.getSize(find.byKey(const ValueKey('adhkar_card'))).height,
      cardHeight,
    );

    await t.tap(find.byKey(const ValueKey('adhkar_return_pill')));
    await _pump(t, 3);
    expect(find.text('1 من 3'), findsOneWidget);
    expect(_pillOpacity(t), 0);
    await unmountScreen(t);
  });

  testWidgets('إنهاء في الأخير يرجع لغير المُتمّ، والإتمام الكلي تقبل الله', (
    t,
  ) async {
    seedPreferences();
    await _open(t, items: [_item('أ', 1), _item('ب', 1)]);
    // تصفّح للأخير واضغط إنهاء قبل إتمام الأول: لا إنهاء كاذب.
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(find.byTooltip('إنهاء الأذكار'), findsOneWidget);
    await t.tap(find.byTooltip('إنهاء الأذكار'));
    await _pump(t, 3);
    expect(find.text('1 من 2'), findsOneWidget);
    expect(find.textContaining('بقي ذكر لم يكتمل'), findsOneWidget);

    final counter = find.byKey(const ValueKey('adhkar_counter'));
    await t.tap(counter);
    await t.pump(const Duration(milliseconds: 950));
    await _pump(t, 3);
    expect(find.text('2 من 2'), findsOneWidget);
    await t.tap(counter);
    await t.pump(const Duration(milliseconds: 950));
    await _pump(t, 6);
    // حالة الإتمام: تقبل الله في التنبيه الهادئ، والزر العائم إعادة.
    expect(find.text('تقبل الله — أتممت أذكار الصباح'), findsWidgets);
    expect(_pillOpacity(t), 1);
    expect(find.text('إعادة الأذكار من البداية'), findsOneWidget);
    expect(find.text('تم بحمد الله • اضغط للإعادة'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('adhkar_return_pill')));
    await _pump(t, 3);
    expect(find.text('1 من 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    expect(find.text('0'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('A−/A+ تعمل بحدّي ١٩–٣١ وتثبت، والنسخ بالمصدر', (t) async {
    seedPreferences();
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _open(t);

    for (var i = 0; i < 5; i++) {
      await t.tap(find.byTooltip('تكبير الخط'));
      await t.pump(const Duration(milliseconds: 80));
    }
    var dhikr = t.widget<Text>(find.text('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'));
    expect(dhikr.style!.fontSize, 31); // وقف عند الحد الأعلى
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('adhkar_font_size'), 31);

    // الحجم يثبت عند التنقل.
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    dhikr = t.widget<Text>(find.text('الْحَمْدُ لِلَّهِ'));
    expect(dhikr.style!.fontSize, 31);
    await t.tap(find.byTooltip('الذكر السابق'));
    await _pump(t, 3);

    for (var i = 0; i < 8; i++) {
      await t.tap(find.byTooltip('تصغير الخط'));
      await t.pump(const Duration(milliseconds: 80));
    }
    dhikr = t.widget<Text>(find.text('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'));
    expect(dhikr.style!.fontSize, 19); // وقف عند الحد الأدنى

    await t.tap(find.byTooltip('نسخ الذكر'));
    await _pump(t, 2);
    expect(copied, 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ\n(رواه مسلم • ٢٦٩٢)');
    expect(find.text('تم نسخ الذكر بنجاح'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('التقدّم خارج الترتيب يُحفظ ويُستأنف، والبادئة القديمة تُرحّل', (
    t,
  ) async {
    seedPreferences();
    await _open(t);
    // إتمام الذكر الثاني أولًا (خارج الترتيب).
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    await t.tap(find.byKey(const ValueKey('adhkar_counter')));
    await t.pump(const Duration(milliseconds: 950));
    await _pump(t, 3);
    expect(find.text('1 من 3'), findsOneWidget); // رجع لأول غير مُتمّ
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    expect(
      prefs.getInt('adhkar_v2_sabah_${now.year}-${now.month}-${now.day}'),
      1,
    );
    await unmountScreen(t);

    // إعادة الفتح: الإتمام خارج الترتيب باقٍ.
    await _open(t);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    expect(find.text('1 من 3'), findsOneWidget);
    await t.tap(find.byTooltip('الذكر التالي'));
    await _pump(t, 3);
    expect(find.text('تم بحمد الله • اضغط للإعادة'), findsOneWidget);
    await unmountScreen(t);

    // تقدّم قديم بلا عدّات: بادئة مكتملة تُزرع كما هي.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_v2_sabah_${now.year}-${now.month}-${now.day}': 2,
    });
    await _open(t);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    expect(find.text('3 من 3'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('السور الثلاث معًا في بطاقة واحدة منظمة', (t) async {
    seedPreferences();
    await _open(
      t,
      items: [
        _item(
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ: قُلْ هُوَ اللَّهُ أَحَدٌ ۝ '
          'اللَّهُ الصَّمَدُ.\n'
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ: قُلْ أَعُوذُ بِرَبِّ '
          'الْفَلَقِ ۝ مِنْ شَرِّ مَا خَلَقَ.\n'
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ: قُلْ أَعُوذُ بِرَبِّ '
          'النَّاسِ ۝ مَلِكِ النَّاسِ.',
          3,
        ),
      ],
    );
    expect(t.takeException(), isNull);
    expect(find.byKey(const ValueKey('adhkar_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_surah_cards')), findsNothing);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(ValueKey('adhkar_surah_section_$i')), findsOneWidget);
    }
    expect(find.text('الإخلاص'), findsOneWidget);
    expect(find.text('الفلق'), findsOneWidget);
    expect(find.text('الناس'), findsOneWidget);
    expect(find.text('يُقال 3 مرات'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('إنجليزي وليلي وتقليل حركة بلا فيض', (t) async {
    seedPreferences();
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(
          textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'ReadexPro'),
        ),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child ?? const SizedBox.shrink(),
        ),
        home: AdhkarReaderScreen(
          title: 'Morning adhkar',
          categoryKey: 'sabah',
          items: [_item('Subhan Allah', 1), _item('Alhamdulillah', 3)],
          accent: const Color(0xFFD97706),
        ),
      ),
    );
    await _pump(t);
    expect(t.takeException(), isNull);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('adhkar_status_line')), findsNothing);
    expect(find.text('Said once'), findsOneWidget);
    expect(find.text('of 1 • tap to count'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('adhkar_counter')));
    await t.pump(const Duration(milliseconds: 950));
    await _pump(t, 2);
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('Said 3 times'), findsOneWidget);
    await unmountScreen(t);
  });
}
