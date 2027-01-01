// تبويب رفيق الرئيسي: المصحف والأذكار والسبحة والقبلة والتقويم،
// رمضان والتلاوات وإذاعة القرآن وصدقة جارية.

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
import 'package:thalab_app/features/rafiq/religious_radio_screen.dart';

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
      'إذاعة القرآن الكريم',
    ]) {
      expect(find.text(title), findsWidgets, reason: title);
    }
    expect(find.byKey(const ValueKey('rafiq-quran-radio')), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم'), findsOneWidget);
    expect(find.text('الإذاعة الدينية'), findsNothing);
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
    expect(
      find.byKey(const ValueKey('rafiq-banner-search')),
      findsOneWidget,
    );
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
    // المحتوى أطول من الشاشة عمدًا: إذاعة القرآن وصدقة جارية جنب
    // بعض تحت، ويظهران بالتمرير بلا قصّ من الجنب، وبطاقة
    // «وردك اليوم» محذوفة نهائيًا.
    expect(t.getTopLeft(find.text('صدقة جارية')).dy, greaterThan(800));
    await t.drag(find.byType(ListView), const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 600));
    expect(t.takeException(), isNull);
    expect(find.text('إذاعة القرآن الكريم'), findsOneWidget);
    expect(find.text('الإذاعة الدينية'), findsNothing);
    expect(find.text('صدقة جارية'), findsOneWidget);
    expect(find.text('وردك اليوم'), findsNothing);
    // جنب بعض فعلًا: قمتا البطاقتين على نفس الارتفاع.
    final radioY = t
        .getTopLeft(find.byKey(const ValueKey('rafiq-quran-radio')))
        .dy;
    final sadaqahY = t
        .getTopLeft(find.byKey(const ValueKey('rafiq-sadaqah-card')))
        .dy;
    expect((radioY - sadaqahY).abs(), lessThan(2));
    // عنوان الإذاعة كامل وشارة مباشر ظاهرة بلا قص.
    expect(find.text('مباشر'), findsOneWidget);
    expect(find.text('محطات قرآنية وأذكار مباشرة'), findsOneWidget);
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

  testWidgets('بطاقة إذاعة القرآن تفتح شاشة الإذاعة الدينية الحالية', (
    t,
  ) async {
    await _pump(t);
    final radio = find.byKey(const ValueKey('rafiq-quran-radio'));
    expect(find.text('إذاعة القرآن الكريم'), findsOneWidget);
    await t.ensureVisible(radio);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('إذاعة القرآن الكريم'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));

    expect(find.byType(ReligiousRadioScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('بطاقة رمضان تعرض تقدم الختمة الحقيقي', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'perm_flow_done_v2': true,
      'quran_last_page': 120,
      'khatmah_pages_read': 302,
    });
    await _pump(t);
    await t.ensureVisible(find.byKey(const ValueKey('rafiq-ramadan-card')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('ختمة رمضان · 50٪'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
