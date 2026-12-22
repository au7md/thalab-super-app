// المصحف بالمحاكاة المعتمدة: رئيسية مضغوطة، بحث سورة/صفحة فقط،
// علامات/مفضلة بتبويبين، ختمة بمهام وتفاصيل وزر ختمة جديدة،
// وقارئ نصي تفاعلي: آيات قابلة للضغط وكارت آية ومحرر مشاركة.

import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/screen_harness.dart';

void _seed(Map<String, Object> extra) {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'mushaf_offline_downloaded': true,
    'mushaf_asked_offline_download': true,
    'mushaf_legacy_png_cleared': true,
    ...extra,
  });
}

Future<void> _pump(WidgetTester tester, [int times = 5]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('الرئيسية: متابعة هادئة وسورة/أجزاء وبيانات قديمة محفوظة', (
    tester,
  ) async {
    final yusufPage = quran.getPageNumber(12, 53);
    _seed({
      'quran_last_page': yusufPage,
      'quran_fav_surahs': ['18'],
      'quran_bookmarks': ['50', '2:255'],
      'khatmah_goal_days': 30,
      'quran_completed_pages': ['1', '2'],
      'khatmah_pages_read': 2,
      'quran_recent_activities_v1': jsonEncode([
        {
          'p': yusufPage,
          's': 12,
          'v': 53,
          'k': 'khatma',
          'plan': 'khatma-1',
          't': 1,
        },
      ]),
    });

    await renderScreen(tester, const QuranScreen());
    expect(find.text('القرآن'), findsOneWidget);
    expect(find.text('الأنشطة الأخيرة'), findsOneWidget);
    expect(find.text('أكمل القراءة — سورة يوسف'), findsOneWidget);
    expect(find.text('سورة'), findsOneWidget);
    expect(find.text('الأجزاء'), findsOneWidget);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.byType(FoxMascot), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('الأجزاء'));
    await _pump(tester);
    expect(find.text('الجزء ١'), findsOneWidget);
    expect(find.text('يبدأ صفحة ١'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('khatma_plan_v1'), isNotNull);
    expect(prefs.getStringList('quran_completed_pages'), ['1', '2']);
    expect(prefs.getStringList('quran_bookmarks'), ['50', '2:255']);
    expect(prefs.getStringList('quran_fav_surahs'), ['18']);
    await unmountScreen(tester);
  });

  testWidgets('العلامات والمفضلة بتبويبين، وعلامة الآية لا تمس ملاحظتها', (
    tester,
  ) async {
    _seed({
      'quran_last_page': 1,
      'quran_fav_surahs': ['الكهف'],
      'quran_bookmarks': ['50'],
      'quran_verse_marks_json': jsonEncode([
        {'s': 18, 'v': 107, 'b': true, 'h': true, 'n': 'ملاحظة قديمة', 't': 2},
      ]),
    });

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.byTooltip('علاماتي والمفضلة'));
    await _pump(tester);
    expect(find.text('علاماتي والمفضلة'), findsOneWidget);
    expect(find.text('العلامات'), findsOneWidget);
    expect(find.textContaining('علامة محفوظة'), findsOneWidget);
    expect(find.text('الصفحات المحفوظة'), findsOneWidget);

    await tester.tap(find.text('المفضلة'));
    await _pump(tester);
    expect(find.text('الكهف'), findsOneWidget);

    await tester.tap(find.text('العلامات'));
    await _pump(tester);
    await tester.tap(find.textContaining('علامة محفوظة'));
    await _pump(tester, 20);
    // لا شريط أرقام آيات: حبة صفحة/حزب في الشريط السفلي،
    // وبطاقة الآية مفتوحة فوق الصفحة النصية. «مشاركة» و«تفسير»
    // مرتين: اختصار الشريط السفلي وزر بطاقة الآية.
    expect(find.textContaining(' / ٦٠٤'), findsOneWidget);
    expect(find.textContaining('الحزب'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('مشاركة'), findsNWidgets(2));
    expect(find.text('علامة'), findsOneWidget);
    expect(find.text('تفسير'), findsNWidgets(2));
    expect(find.byType(FoxMascot), findsNothing);

    await tester.tap(find.text('علامة'));
    await _pump(tester);
    final prefs = await SharedPreferences.getInstance();
    final marks =
        jsonDecode(prefs.getString('quran_verse_marks_json')!) as List<dynamic>;
    expect(marks, hasLength(1));
    expect(marks.single['b'], isNull);
    expect(marks.single['h'], isTrue);
    expect(marks.single['n'], 'ملاحظة قديمة');
    expect(prefs.getStringList('quran_bookmarks'), ['50']);
    await unmountScreen(tester);
  });

  testWidgets('الختمة: إضافة كاملة ثم تفاصيل بلا مهام يوم وزر ختمة جديدة', (
    tester,
  ) async {
    _seed({'quran_last_page': 1});

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.byTooltip('الختمة'));
    await _pump(tester);
    expect(find.text('ختمة جديدة'), findsWidgets);
    expect(find.text('اسم الختمة'), findsOneWidget);
    expect(find.text('هتبدأ منين؟'), findsOneWidget);
    expect(find.text('من أول المصحف'), findsOneWidget);
    expect(find.textContaining('وردك اليومي:'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('إنشاء الختمة وبدء الورد'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('إنشاء الختمة وبدء الورد'));
    await _pump(tester, 8);
    expect(find.text('＋ ختمة جديدة'), findsOneWidget);
    expect(find.text('مهام اليوم'), findsNothing);
    expect(find.textContaining('أكمل ورد اليوم من صفحة'), findsOneWidget);
    // «تفاصيل الخطة» تحت قسم صفحات ورد اليوم، فلا تُبنى في
    // القائمة الكسولة قبل التمرير إليها.
    await tester.scrollUntilVisible(
      find.text('تفاصيل الخطة'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await _pump(tester, 2);
    expect(find.text('تفاصيل الخطة'), findsOneWidget);
    expect(find.byIcon(Icons.settings_rounded), findsNothing);

    for (
      var i = 0;
      i < 6 && find.text('الأجزاء الثلاثون').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await _pump(tester, 2);
    }
    await _pump(tester);
    expect(find.text('الأجزاء الثلاثون'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('البحث بالسورة والصفحة وكلمة من الآية', (tester) async {
    _seed({'quran_last_page': 1});

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.byTooltip('بحث في المصحف'));
    await _pump(tester);
    expect(
      find.textContaining('ابحث بالسورة أو الصفحة أو كلمة من الآية'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'الكهف');
    await _pump(tester);
    expect(find.text('الكهف'), findsWidgets);

    await tester.enterText(find.byType(TextField), '50');
    await _pump(tester);
    expect(find.text('صفحة ٥٠'), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('القراءة: صفحة نصية تفاعلية وكارت آية ومحرر مشاركة كامل', (
    tester,
  ) async {
    _seed({'quran_last_page': 2});

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.text('البقرة').first);
    await _pump(tester, 8);
    // صفحة ٢: كبسولة سورة البقرة في الشريط العلوي وترويسة
    // السورة المزخرفة فوق النص، وكبسولة الجزء الأول، وبسملة.
    expect(find.text('سورة البقرة'), findsNWidgets(2));
    expect(find.text('الجزء ١'), findsOneWidget);
    expect(
      find.text(quran.getVerse(1, 1, verseEndSymbol: false)),
      findsOneWidget,
    );
    // لا شريط أرقام آيات؛ الشريط السفلي سابق/تالي حول حبة
    // «صفحة ٢ / ٦٠٤ • الحزب ١».
    expect(find.text('آيات الصفحة'), findsNothing);
    expect(find.text('اضغط رقم الآية لعرضها'), findsNothing);
    expect(find.textContaining('٢ / ٦٠٤'), findsOneWidget);
    expect(find.textContaining('الحزب ١'), findsOneWidget);
    expect(find.byType(FoxMascot), findsNothing);

    // قراءة عادية: لا زر إتمام إطلاقًا — «أكملت الصفحة» و«إتمام
    // الورد» لوضع الختمة فقط.
    expect(find.text('أكملت الصفحة'), findsNothing);
    expect(find.text('إتمام الورد ✓'), findsNothing);
    expect(find.textContaining('إتمام الصفحة'), findsNothing);

    // شريط علوي رفيع بلا أيقونات مكررة ولا ثلاث نقط؛ الاختصارات
    // الستة دوائر بتسميات صغيرة في قاعدة الشريط السفلي تحت
    // حبة الصفحة/الحزب، بأهداف لمس ٤٨ على الأقل وتلميحات
    // بالأسماء الكاملة.
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    for (final label in [
      'تلاوة',
      'تفسير',
      'مشاركة',
      'بحث',
      'العلامات',
      'الإعدادات',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byTooltip('تلاوة'), findsOneWidget);
    expect(find.byTooltip('تفسير'), findsOneWidget);
    expect(find.byTooltip('مشاركة الصفحة كصورة'), findsOneWidget);
    expect(find.byTooltip('بحث في المصحف'), findsOneWidget);
    expect(find.byTooltip('علاماتي والمفضلة'), findsOneWidget);
    expect(find.byTooltip('إعدادات المصحف'), findsOneWidget);
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byIcon(Icons.bookmarks_rounded), findsOneWidget);
    expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
    final pagePillDy = tester.getCenter(find.textContaining('الحزب ١')).dy;
    final shortcutSize = tester.getSize(find.byTooltip('تلاوة'));
    expect(shortcutSize.width, greaterThanOrEqualTo(48));
    expect(shortcutSize.height, greaterThanOrEqualTo(48));
    expect(tester.getCenter(find.text('تلاوة')).dy, greaterThan(pagePillDy));
    expect(
      tester.getCenter(find.text('سورة البقرة').first).dy,
      lessThan(pagePillDy),
    );

    // اختصار التفسير بلا اختيار آية يفتح تفسير أول آية بالصفحة.
    await tester.tap(find.byTooltip('تفسير'));
    // نص التفسير يُقرأ من أصل محزَّم كبير: وقت حقيقي قصير
    // لاكتمال القراءة ثم إطارات لفتح الشيت.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await _pump(tester, 8);
    expect(find.text('التفسير الميسر'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await _pump(tester);

    // ضغطة اختصار الإعدادات نفسه تفتح إعدادات المصحف مباشرة.
    await tester.tap(find.byTooltip('إعدادات المصحف'));
    await _pump(tester, 8);
    // كارت «المصحف المصوّر فقط» حُذف من إعدادات المصحف بأمر أحمد.
    expect(find.text('المصحف المصوّر فقط'), findsNothing);
    expect(find.textContaining('لا يوجد مصحف نصي للقراءة'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await _pump(tester);

    // نص الآية الخامسة نفسه في الصفحة وقابل للضغط: ضغطته
    // تفتح بطاقتها وتظلّلها، ولا تخفي الأدوات.
    final verse5 = quran.getVerse(2, 5, verseEndSymbol: false);
    final verse5Head = verse5.substring(0, 30);
    expect(find.textRange.ofSubstring(verse5Head), findsWidgets);
    await tester.tapOnText(find.textRange.ofSubstring(verse5Head));
    await _pump(tester, 8);
    // بطاقة مضغوطة: سطر مرجع واحد (سورة • آية ٥) وثلاثة أزرار.
    expect(find.textContaining('• آية ٥'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    // «مشاركة» مرتين: اختصار الشريط السفلي وزر بطاقة الآية.
    expect(find.text('مشاركة'), findsNWidgets(2));
    expect(find.text('علامة'), findsOneWidget);
    // الأدوات ما زالت ظاهرة: ضغطة الآية لا تبدّلها.
    expect(find.text('الجزء ١'), findsOneWidget);
    // الآية المختارة مظللة في نص الصفحة.
    bool spanHighlighted(InlineSpan span) {
      if (span is TextSpan) {
        if ((span.text ?? '').contains(verse5Head) &&
            span.style?.backgroundColor != null) {
          return true;
        }
        return (span.children ?? const []).any(spanHighlighted);
      }
      return false;
    }

    final highlighted = find
        .byType(RichText)
        .evaluate()
        .map((e) => (e.widget as RichText).text)
        .any(spanHighlighted);
    expect(highlighted, isTrue);

    // زر مشاركة بطاقة الآية هو الأخير في الشجرة (الشيت فوق
    // الشريط السفلي)، لا اختصار مشاركة الصفحة.
    await tester.tap(find.text('مشاركة').last);
    await _pump(tester, 8);
    expect(find.text('تحرير كارت المشاركة'), findsOneWidget);
    // تذييل البطاقة ثابت بصريًا: «الثعلب ـ رفيق» يسارًا والمرجع يمينًا.
    final brand = tester.getCenter(find.text('الثعلب ـ رفيق'));
    final ref = tester.getCenter(find.textContaining('• آية ٥'));
    expect(brand.dx, lessThan(ref.dx));
    expect((brand.dy - ref.dy).abs(), lessThan(4));
    // لا نجوم/معيّنات فوق رقم الآية، والآية فوق ميداليتها.
    expect(find.text('✦ ✦ ✦'), findsNothing);
    // نص الآية هو النص الوحيد بحجم خط البطاقة الافتراضي ٢٥.
    final verseDy = tester
        .getCenter(
          find.byWidgetPredicate((w) => w is Text && w.style?.fontSize == 25),
        )
        .dy;
    final medallionDy = tester.getCenter(find.text('٥').last).dy;
    expect(verseDy, lessThan(medallionDy));
    expect(find.bySemanticsLabel(RegExp(r'^قالب الكارت')), findsNWidgets(6));
    // التخصيص ٤ مجموعات قابلة للطي: المقاس/النص/العناصر مطوية.
    expect(find.text('مربع ١:١'), findsOneWidget);
    expect(find.text('عريض ١٦:٩'), findsOneWidget);
    expect(find.text('النص'), findsOneWidget);
    // الكارت ثابت ظاهر والعناصر أسفل التمرير: نمرّر لها.
    await tester.scrollUntilVisible(
      find.text('العناصر'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _pump(tester, 2);
    expect(find.text('العناصر'), findsOneWidget);
    expect(find.text('إظهار اسم التطبيق «الثعلب»'), findsNothing);
    await tester.ensureVisible(find.text('العناصر'));
    await _pump(tester, 2);
    await tester.tap(find.text('العناصر'));
    await _pump(tester, 3);
    for (
      var i = 0;
      i < 8 && find.text('إظهار اسم التطبيق «الثعلب»').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await _pump(tester, 2);
    }
    await _pump(tester);
    expect(find.text('إظهار اسم التطبيق «الثعلب»'), findsOneWidget);
    for (var i = 0; i < 8 && find.text('حفظ كصورة').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await _pump(tester, 2);
    }
    expect(find.text('حفظ كصورة'), findsOneWidget);
    expect(find.byTooltip('إعادة ضبط التحرير'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
