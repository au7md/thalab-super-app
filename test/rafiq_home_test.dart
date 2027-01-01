// تبويب رفيق الرئيسي: المصحف والأذكار والسبحة والقبلة والتقويم،
// فالتلاوات عريضة فرمضان. الإذاعة وصدقة جارية محذوفتان نهائيًا.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/features/rafiq/rafiq_tab.dart';

import 'support/screen_harness.dart';

Future<void> _pump(
  WidgetTester t, {
  Locale locale = const Locale('ar', 'EG'),
}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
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
    ),
  );
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'perm_flow_done_v2': true,
      'quran_last_page': 120,
    });
  });

  testWidgets('الرئيسية: عدّاد الصلاة والستة فقط', (t) async {
    final semantics = t.ensureSemantics();
    await _pump(t);
    expect(t.takeException(), isNull);
    expect(find.text('أركانك'), findsOneWidget);
    // جملة البانر التفاعلية تتغير كل ساعتين: واحدة من جمل
    // الفترات الاثنتي عشرة، وكل واحدة جنبها رمز واحد هادئ.
    final phrases = [
      'ليلك راحة وسلام 🤎',
      'أستغفر الله العظيم 🌱',
      'فجرك نور وبركة 🌿',
      'صلِّ على النبي ﷺ 🤎',
      'سبحان الله وبحمده ☘️',
      'اللهم ارزقنا القبول 🌱',
      'ظهرك طمأنينة ورضا 🍂',
      'صلِّ على النبي ﷺ 🌿',
      'عصرك سكينة وقبول 🍂',
      'مساؤك طمأنينة ورضا 🤎',
      'أستغفر الله العظيم ☘️',
      'ليلك هدوء وراحة بال 🌱',
    ];
    final shown = phrases
        .where((g) => find.text(g).evaluate().isNotEmpty)
        .toList();
    expect(shown, hasLength(1), reason: 'جملة بانر واحدة: $shown');
    // لا سلام دائم في البانر.
    expect(find.textContaining('السلام عليكم'), findsNothing);
    expect(find.text('اختصارات حيّة'), findsNothing);
    expect(find.text('حالتك الآن'), findsNothing);
    for (final title in [
      'المصحف',
      'الأذكار',
      'السبحة',
      'القبلة',
      'التقويم',
      'رمضان',
      'التلاوات القرآنية',
    ]) {
      expect(find.text(title), findsWidgets, reason: title);
    }
    // الإذاعة وصدقة جارية محذوفتان نهائيًا من الرئيسية.
    expect(find.byKey(const ValueKey('rafiq-quran-radio')), findsNothing);
    expect(find.byKey(const ValueKey('rafiq-sadaqah-card')), findsNothing);
    expect(find.text('إذاعة القرآن الكريم'), findsNothing);
    expect(find.text('الإذاعة الدينية'), findsNothing);
    expect(find.text('صدقة جارية'), findsNothing);
    // التلاوات مكان رمضان العريض فوقه، بنفس التصميم وبارتفاعه.
    final recitationsCard = find.byKey(
      const ValueKey('rafiq-recitations-card'),
    );
    final ramadanCard = find.byKey(const ValueKey('rafiq-ramadan-card'));
    expect(recitationsCard, findsOneWidget);
    expect(ramadanCard, findsOneWidget);
    expect(
      t.getTopLeft(recitationsCard).dy,
      lessThan(t.getTopLeft(ramadanCard).dy),
    );
    expect(t.getSize(recitationsCard).height, 150);
    expect(t.getSize(ramadanCard).height, 122);
    expect(t.getSize(recitationsCard).width, t.getSize(ramadanCard).width);
    expect(find.text('رفيقي'), findsNothing);
    // لا أبواب/بطاقات محذوفة على الرئيسية.
    for (final gone in [
      'آياتي',
      'حفظي',
      'سجلّ صلاتي',
      'رفيق السفر',
      'التفسير',
      'القرّاء',
      'الحديث',
      'مختارات من حصن المسلم',
      'آية اليوم',
      'ختمتي',
      'رحلتك مع رفيق',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.bySemanticsLabel(RegExp(r'الصلاة القادمة:')), findsOneWidget);
    // بانر البحث بجوار الإشعارات، بتسميتَي قارئ شاشة واضحتين.
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);
    expect(find.byKey(const ValueKey('rafiq-banner-search')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('rafiq-banner-notifications')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('ابحث في رفيق'), findsOneWidget);
    expect(find.bySemanticsLabel('مركز الإشعارات'), findsOneWidget);
    expect(find.bySemanticsLabel('الإشعارات والأذان'), findsNothing);
    for (final icon in [Icons.search_rounded, Icons.notifications_rounded]) {
      final iconFinder = find.byIcon(icon);
      expect(t.widget<Icon>(iconFinder).size, 21);
      final target = find.ancestor(
        of: iconFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SizedBox && widget.width == 48 && widget.height == 48,
        ),
      );
      expect(t.getSize(target.first), const Size(48, 48));
      // خيار ٤: دائرة بيضاء ٤٦ بإطار ذهبي رفيع وأيقونة زمردية.
      expect(t.widget<Icon>(iconFinder).color, const Color(0xFF1F5E5B));
      final surface = find.ancestor(
        of: iconFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(t.getSize(surface.first), const Size(46, 46));
      final decoration =
          t.widget<Container>(surface.first).decoration! as BoxDecoration;
      expect(decoration.color, Colors.white);
      expect(decoration.border!.top.color, const Color(0xFFC5A059));
      expect(decoration.border!.top.width, 2);
    }
    semantics.dispose();
    await unmountScreen(t);
  });

  testWidgets('v15 على مقاس موبايل حقيقي بلا تجاوز وقابل للتمرير', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThalabTheme.lightTheme,
        locale: const Locale('ar', 'EG'),
        supportedLocales: LocaleController.supported,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(body: RafiqTab()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(find.text('أركانك'), findsOneWidget);
    expect(find.textContaining('السلام عليكم'), findsNothing);
    expect(find.text('مرّر لتحت ↓'), findsOneWidget);
    final phraseText = t.widget<Text>(
      find.byKey(const ValueKey('rafiq_banner_phrase')),
    );
    expect(phraseText.style!.fontSize, 15.5);
    expect(phraseText.maxLines, 1);
    expect(phraseText.softWrap, isFalse);
    expect(phraseText.overflow, isNot(TextOverflow.ellipsis));
    // الثعلب يمين بخلفية شفافة مندمجًا مع الخلفية، والبحث
    // بجوار الإشعارات يسارًا في سطر البانر نفسه.
    final fox = t.getCenter(find.byType(FoxMascot));
    final bell = t.getCenter(find.byIcon(Icons.notifications_rounded));
    final search = t.getCenter(find.byIcon(Icons.search_rounded));
    expect(fox.dx, greaterThan(bell.dx));
    expect(find.byKey(const ValueKey('fox-white-background')), findsNothing);
    // البحث والإشعارات متجاوران: نفس الارتفاع، والبحث يمين
    // الإشعارات (قبلها في RTL) بمسافة زر واحد وفاصل صغير.
    expect((search.dy - bell.dy).abs(), lessThan(2));
    expect(search.dx - bell.dx, inInclusiveRange(48, 64));
    // البانر سطر مضغوط واحد: الثعلب والجملة والزرّان في
    // نفس الارتفاع، بلا مساحة زيادة فوق الأركان.
    expect((fox.dy - bell.dy).abs(), lessThan(2));
    expect((search.dy - fox.dy).abs(), lessThan(2));
    // المحتوى أطول من الشاشة عمدًا: التلاوات العريضة فوق رمضان
    // تحت، ويظهران بالتمرير بلا قصّ من الجنب، وبطاقات الإذاعة
    // وصدقة جارية و«وردك اليوم» محذوفة نهائيًا.
    await t.drag(find.byType(ListView), const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 600));
    expect(t.takeException(), isNull);
    expect(find.text('التلاوات القرآنية'), findsOneWidget);
    expect(find.text('رمضان'), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم'), findsNothing);
    expect(find.text('الإذاعة الدينية'), findsNothing);
    expect(find.text('صدقة جارية'), findsNothing);
    expect(find.text('وردك اليوم'), findsNothing);
    expect(
      t.getTopLeft(find.byKey(const ValueKey('rafiq-recitations-card'))).dy,
      lessThan(
        t.getTopLeft(find.byKey(const ValueKey('rafiq-ramadan-card'))).dy,
      ),
    );
    await unmountScreen(t);
  });

  testWidgets('نصوص الرئيسية بالإنجليزية عند اختيارها', (t) async {
    await _pump(t, locale: const Locale('en'));
    expect(t.takeException(), isNull);
    expect(find.text('Your corners'), findsOneWidget);
    expect(find.text('Live shortcuts'), findsNothing);
    expect(find.text('Mushaf'), findsWidgets);
    expect(find.text('Ramadan'), findsOneWidget);
    expect(find.text('My verses'), findsNothing);
    await unmountScreen(t);
  });

  testWidgets('بطاقة رمضان: شريط تقدم الختمة بلا تسمية «ختمة رمضان»', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'perm_flow_done_v2': true,
      'quran_last_page': 120,
      'khatmah_pages_read': 302,
    });
    await _pump(t);
    await t.ensureVisible(find.byKey(const ValueKey('rafiq-ramadan-card')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('ختمة رمضان'), findsNothing);
    final progress = find.byKey(
      const ValueKey('rafiq-ramadan-khatma-progress'),
    );
    expect(progress, findsOneWidget);
    // الشريط يعكس 302/604 فعلًا: الجزء الممتلئ نصف عرضه.
    final filled = find.descendant(
      of: progress,
      matching: find.byType(FractionallySizedBox),
    );
    expect(filled, findsOneWidget);
    expect(t.widget<FractionallySizedBox>(filled).widthFactor, 0.5);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
