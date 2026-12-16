// مصحف الفيديو الفاتح: رئيسية بأنشطة أخيرة وسورة/أجزاء، بحث،
// مفضلة وعلامات، ختمة، وقارئ بلا ثعلب وشريط آية ثلاثي فقط.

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
    'quran_is_image_mode': false,
    'quran_font_size': 23.0,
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

  testWidgets('الرئيسية: أخيرة وسورة/أجزاء وبيانات قديمة محفوظة',
      (tester) async {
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
    expect(find.text('يوسف · ٥٣'), findsOneWidget);
    expect(find.text('الختمة'), findsOneWidget);
    expect(find.text('سورة'), findsOneWidget);
    expect(find.text('الأجزاء'), findsOneWidget);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.byType(FoxMascot), findsNothing);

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

  testWidgets('المفضلة: سورة وآية وصفحة، وعلامة الآية لا تمس ملاحظتها',
      (tester) async {
    _seed({
      'quran_last_page': 1,
      'quran_fav_surahs': ['الكهف'],
      'quran_bookmarks': ['50'],
      'quran_verse_marks_json': jsonEncode([
        {'s': 18, 'v': 107, 'b': true, 'h': true, 'n': 'ملاحظة قديمة', 't': 2},
      ]),
    });

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.byTooltip('المفضلة'));
    await _pump(tester);
    expect(find.text('الكهف'), findsOneWidget);
    expect(find.textContaining('علامة محفوظة'), findsOneWidget);
    expect(find.text('الصفحات المحفوظة'), findsOneWidget);
    expect(find.byType(FoxMascot), findsNothing);

    await tester.tap(find.textContaining('علامة محفوظة'));
    await _pump(tester, 8);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('مشاركة'), findsOneWidget);
    expect(find.text('علامة'), findsOneWidget);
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

  testWidgets('الختمة: إعداد ٣٠ يومًا ثم تفاصيل وإتمام ورد وبدء قراءة',
      (tester) async {
    _seed({'quran_last_page': 1});

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.byTooltip('الختمة'));
    await _pump(tester);
    expect(find.text('هدف القراءة'), findsOneWidget);
    expect(find.text('٣٠'), findsWidgets);
    expect(find.text('متابعة'), findsOneWidget);

    await tester.ensureVisible(find.text('متابعة'));
    await tester.tap(find.text('متابعة'));
    await _pump(tester, 8);
    expect(find.text('الختمة ١'), findsOneWidget);
    expect(find.text('رحلة ٣٠ يومًا'), findsOneWidget);
    expect(find.text('ابدأ القراءة'), findsOneWidget);
    expect(find.text('أتمم الورد'), findsOneWidget);

    await tester.tap(find.text('أتمم الورد'));
    await _pump(tester);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('quran_completed_pages'), hasLength(21));
    expect(prefs.getInt('khatmah_pages_read'), 21);
    expect(prefs.getInt('khatmah_goal_days'), 30);

    await tester.tap(find.text('ابدأ القراءة'));
    await _pump(tester, 8);
    expect(find.text('سورة البقرة'), findsOneWidget);
    expect(find.text('٢٢'), findsOneWidget);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('quran_last_page'), 22);
    expect(prefs.getBool('quran_is_khatmah_entry'), isTrue);
    await unmountScreen(tester);
  });

  testWidgets('البحث في الآيات يفتح الآية وشريطها الثلاثي', (tester) async {
    _seed({'quran_last_page': 1});

    await renderScreen(tester, const QuranScreen());
    await tester.tap(find.byTooltip('ابحث عن سورة أو كلمة...'));
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'الحمد');
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(seconds: 1));
      if (find.text('الفاتحة · ٢').evaluate().isNotEmpty) break;
    }
    expect(find.text('الفاتحة · ٢'), findsOneWidget);

    await tester.tap(find.text('الفاتحة · ٢'));
    await _pump(tester, 8);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('مشاركة'), findsOneWidget);
    expect(find.text('علامة'), findsOneWidget);
    expect(find.byType(FoxMascot), findsNothing);
    await unmountScreen(tester);
  });
}
