// ignore_for_file: depend_on_referenced_packages
// (path_provider_platform_interface يصل عبر path_provider نفسه،
// ويُستخدم هنا لمحاكاة مجلد المستندات فقط.)

// الضغط المطوّل على الآية، تنزيل السورة/الجزء/الكامل، وختمة القلب اليدوي:
// حالات دقيقة كانت تنكسر صامتة (مضلع شامل متداخل، ادعاء
// اكتمال المصحف عند تنزيل سورة، صح لكل صفحة أو رجوع للبداية).

import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester tester, [int times = 5]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// مسح ملفات الصفحات المنزّلة IO حقيقي: يُترك له وقت حقيقي
/// ثم تُرسم النتيجة، بدل انتظار زمن وهمي لا يحرّكه.
Future<void> _settleReal(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await _pump(tester, 4);
  }
}

void _seed(Map<String, Object> extra) {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'mushaf_offline_downloaded': false,
    'mushaf_asked_offline_download': true,
    'mushaf_legacy_png_cleared': true,
    ...extra,
  });
}

List<int> _webpBytes() {
  final bytes = List<int>.filled(2048, 0);
  bytes.setAll(0, 'RIFF'.codeUnits);
  final riffSize = bytes.length - 8;
  bytes[4] = riffSize & 0xff;
  bytes[5] = (riffSize >> 8) & 0xff;
  bytes[6] = (riffSize >> 16) & 0xff;
  bytes[7] = (riffSize >> 24) & 0xff;
  bytes.setAll(8, 'WEBP'.codeUnits);
  bytes.setAll(12, 'VP8 '.codeUnits);
  return bytes;
}

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String path;
  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

Directory _docsWithPages(Iterable<int> pages) {
  final dir = Directory.systemTemp.createTempSync('thalab_mushaf_test_');
  final pagesDir = Directory('${dir.path}/$kMushafPagesDirName');
  final polygonsDir = Directory('${dir.path}/$kMushafPolygonsDirName');
  pagesDir.createSync(recursive: true);
  polygonsDir.createSync(recursive: true);
  for (final page in pages) {
    File('${pagesDir.path}/page_$page.webp').writeAsBytesSync(_webpBytes());
    final polygons = <Map<String, Object>>[
      for (final segment in quran.getPageData(page))
        for (
          var verse = segment['start'] as int;
          verse <= (segment['end'] as int);
          verse++
        )
          {
            'surahNumber': segment['surah'] as int,
            'ayahNumber': verse,
            'polygon': 'M 0 0 L 342 0 L 342 40 L 0 40 Z',
          },
    ];
    File('${polygonsDir.path}/page_$page.json')
        .writeAsStringSync(jsonEncode(polygons));
  }
  final original = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _FakePathProvider(dir.path);
  addTearDown(() {
    PathProviderPlatform.instance = original;
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return dir;
}

Future<MushafDownloadResult> _fakeFull({void Function(int, int)? onProgress}) =>
    Future.value(
      const MushafDownloadResult(
        fromPage: 1,
        toPage: 604,
        downloaded: 604,
        missing: 0,
      ),
    );

void main() {
  setUpAll(loadFonts);

  group('مضلعات الآيات', () {
    test('صيغة الافتتاح نقاط لا مستطيل شامل: كل آية في مكانها', () {
      final polygons = mushafOpeningPolygons(1);
      expect(polygons, hasLength(7));
      const display = Size(360, 780);
      // مراكز أسطر الفاتحة كما في لقطة الجهاز: الآية الأولى
      // عند ٤٢٪ من ارتفاع منطقة القراءة لا عند ١٤٪.
      expect(
        mushafVerseAtPoint(polygons, 1, const Offset(180, 328), display)?.verse,
        1,
      );
      // سطر واحد فيه آيتان: اليمين للثالثة واليسار للرابعة.
      expect(
        mushafVerseAtPoint(polygons, 1, const Offset(240, 407), display)?.verse,
        3,
      );
      expect(
        mushafVerseAtPoint(polygons, 1, const Offset(91, 407), display)?.verse,
        4,
      );
      expect(
        mushafVerseAtPoint(polygons, 1, const Offset(180, 566), display)?.verse,
        7,
      );
      // فراغ أعلى كتلة النص لا يختار آية بعيدة.
      expect(
        mushafVerseAtPoint(polygons, 1, const Offset(180, 60), display),
        isNull,
      );
    });

    test('صيغة الأسطر M/Z: الفجوة بين سطري آية ليست منها', () {
      final polygons = parseMushafVersePolygons(
        jsonEncode([
          {
            'surahNumber': 2,
            'ayahNumber': 10,
            'polygon':
                'M 0 0 L 342 0 L 342 40 L 0 40 Z '
                'M 0 80 L 200 80 L 200 120 L 0 120 Z',
          },
          {
            'surahNumber': 2,
            'ayahNumber': 11,
            'polygon': 'M 200 80 L 342 80 L 342 120 L 200 120 Z',
          },
        ]),
      );
      const display = Size(342.5, 547.46);
      expect(
        mushafVerseAtPoint(
          polygons,
          20,
          const Offset(100, 100),
          display,
        )?.verse,
        10,
      );
      expect(
        mushafVerseAtPoint(
          polygons,
          20,
          const Offset(300, 100),
          display,
        )?.verse,
        11,
      );
      // بين السطرين فراغ، لا تظليل شامل يبتلعه.
      expect(
        mushafVerseAtPoint(polygons, 20, const Offset(170, 60), display),
        isNull,
      );
    });
  });

  group('نطاقات التنزيل وحالاته', () {
    test('نطاق الجزء يشمل صفحة بدايته المشتركة', () {
      // الجزء الثالث يبدأ بالبقرة ٢٥٣ في صفحة ٤٢، لا ٤٣.
      expect(mushafJuzPageRange(3).$1, 42);
      expect(mushafJuzPageRange(1), (1, 21));
      expect(mushafJuzPageRange(30).$2, 604);
    });

    test('سورة منزّلة جزئيًا ليست منزّلة، وكاملة بصح', () {
      final range = mushafSurahPageRange(2);
      final partial = {for (var p = range.$1; p < range.$2; p++) p};
      expect(mushafSurahDownloaded(partial, 2), isFalse);
      expect(
        mushafDownloadedInRange(partial, range.$1, range.$2),
        range.$2 - range.$1,
      );
      expect(mushafSurahDownloaded({...partial, range.$2}, 2), isTrue);
      // صفحة ٦٠٤ وحدها تُكمل الإخلاص والفلق والناس والجزء لا.
      expect(mushafSurahDownloaded({604}, 112), isTrue);
      expect(mushafJuzDownloaded({604}, 30), isFalse);
    });

    test('نتيجة سورة لا تدّعي المصحف كاملًا', () {
      const result = MushafDownloadResult(
        fromPage: 604,
        toPage: 604,
        downloaded: 1,
        missing: 0,
      );
      expect(result.complete, isTrue);
      expect(result.isFullMushaf, isFalse);
      const failed = MushafDownloadResult(
        fromPage: 1,
        toPage: 21,
        downloaded: 20,
        missing: 1,
      );
      expect(failed.complete, isFalse);
    });
  });

  group('صفحات الورد التي مرّ بها القارئ', () {
    test('قبل النهاية وعندها وبعدها وقبل البداية', () {
      final sequence = [for (var p = 1; p <= 604; p++) p];
      final ward = [for (var p = 1; p <= 5; p++) p];
      expect(
        mushafKhatmaPagesThrough(sequence: sequence, ward: ward, page: 3),
        [1, 2, 3],
      );
      expect(
        mushafKhatmaPagesThrough(sequence: sequence, ward: ward, page: 5),
        ward,
      );
      expect(
        mushafKhatmaPagesThrough(sequence: sequence, ward: ward, page: 9),
        ward,
      );
      expect(
        mushafKhatmaPagesThrough(
          sequence: sequence,
          ward: [6, 7, 8, 9, 10],
          page: 3,
        ),
        isEmpty,
      );
    });

    test('الورد الملتف بعد ٦٠٤ بترتيب التسلسل', () {
      final sequence = [602, 603, 604, 1, 2, 3];
      expect(
        mushafKhatmaPagesThrough(
          sequence: sequence,
          ward: [603, 604, 1, 2],
          page: 1,
        ),
        [603, 604, 1],
      );
      expect(
        mushafKhatmaPagesThrough(
          sequence: sequence,
          ward: [603, 604, 1, 2],
          page: 3,
        ),
        [603, 604, 1, 2],
      );
    });
  });

  testWidgets('الضغط العادي على آية الفاتحة لا يظلّل ولا يُظهر الشريط، '
      'والمطوّل ثانية كاملة يظلّل ويُظهره وأزراره تعمل', (tester) async {
    _docsWithPages(const []);
    _seed({'quran_last_page': 1});
    await renderScreen(
      tester,
      QuranPageReaderScreen(initialPage: 1, onDownloadAllRequested: _fakeFull),
    );
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    // مركز الآية الأولى في لقطة الجهاز داخل منطقة القراءة.
    final verseAt = Offset(size.width / 2, size.height * 0.47);

    // ضغط عادي: قراءة وتنقل بلا تظليل ولا شريط إجراءات.
    await tester.tapAt(verseAt);
    await tester.pump();
    expect(find.byKey(const Key('mushaf_verse_highlight')), findsNothing);
    expect(find.byKey(const Key('mushaf_verse_toolbar')), findsNothing);

    // إصبع يتحرك قبل الثانية: لا اختيار ولو ثبت بعدها.
    final moved = await tester.startGesture(verseAt);
    await moved.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('mushaf_verse_highlight')), findsNothing);
    expect(find.byKey(const Key('mushaf_verse_toolbar')), findsNothing);
    await moved.up();
    await tester.pump();

    // ضغط مطوّل: قبل الثانية الكاملة لا شيء، وعندها يظهر
    // التظليل والشريط بأزراره الخمسة كما هي.
    final press = await tester.startGesture(verseAt);
    await tester.pump(const Duration(milliseconds: 999));
    expect(find.byKey(const Key('mushaf_verse_highlight')), findsNothing);
    expect(find.byKey(const Key('mushaf_verse_toolbar')), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byKey(const Key('mushaf_verse_highlight')), findsOneWidget);
    expect(find.byKey(const Key('mushaf_verse_toolbar')), findsOneWidget);
    expect(find.text('مشاركة'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('تلاوة'), findsOneWidget);
    expect(find.text('تفسير'), findsOneWidget);
    expect(find.text('علامة'), findsOneWidget);
    // رفع الإصبع بعد اكتمال الثانية لا يصرف الاختيار.
    await press.up();
    await tester.pump();
    expect(find.byKey(const Key('mushaf_verse_highlight')), findsOneWidget);
    expect(find.byKey(const Key('mushaf_verse_toolbar')), findsOneWidget);

    // أزرار الشريط تعمل كما هي: النسخ ينسخ الآية بمرجعها.
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.text('نسخ'));
    await tester.pump();
    expect(copied, isNotNull);
    expect(copied, startsWith('﴿'));
    expect(copied, contains('الفاتحة'));
    expect(find.text('نُسخت الآية'), findsOneWidget);

    // ضغط عادي بعد الاختيار يصرفه ولا يظلّل من جديد،
    // فتعود الصفحة للقراءة الصافية.
    await tester.tapAt(verseAt);
    await tester.pump();
    expect(find.byKey(const Key('mushaf_verse_highlight')), findsNothing);
    expect(find.byKey(const Key('mushaf_verse_toolbar')), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('الختمة: قلب بلا صح ثم صح تحسب ما مرّ به وتنقل للتالية', (
    tester,
  ) async {
    _docsWithPages(const []);
    _seed({
      'quran_last_page': 1,
      'khatma_plan_v1': jsonEncode([
        {
          'id': 'khatma-1',
          'number': 1,
          'mode': 'pages',
          'goalDays': 121,
          'pagesPerDay': 5,
          'startPage': 1,
          'completedPages': <int>[],
          'createdAtMs': 1,
          'completedWards': 0,
          'lastCompletedDate': '',
        },
      ]),
    });
    await renderScreen(
      tester,
      QuranPageReaderScreen(
        initialPage: 1,
        isKhatmahMode: true,
        khatmaPlanId: 'khatma-1',
        onDownloadAllRequested: _fakeFull,
      ),
    );
    // دائرة صغيرة بشريط نسبة حولها.
    final ring = tester.getSize(
      find.byKey(const Key('mushaf_khatma_progress_ring')),
    );
    expect(ring.width, lessThanOrEqualTo(44));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // قلب يدوي حتى صفحة ٤ بلا أي صح، عبر كارت الانتقال.
    await tester.tap(find.text('١'));
    await _pump(tester);
    await tester.enterText(find.byType(TextField), '4');
    await tester.tap(find.text('انتقال'));
    await _pump(tester, 8);
    expect(find.text('٤'), findsOneWidget);
    expect(find.bySemanticsLabel('أكملت الصفحة'), findsOneWidget);
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.value, closeTo(0.8, 0.001));

    // صح واحدة: تُحسب ١–٤ وينتقل لصفحة ٥، لا لبداية الورد.
    await tester.tap(find.byKey(const Key('mushaf_khatma_check')));
    await _pump(tester, 8);
    expect(find.text('٥'), findsOneWidget);
    expect(find.bySemanticsLabel('إتمام الورد ✓'), findsOneWidget);
    var prefs = await SharedPreferences.getInstance();
    var plan =
        (jsonDecode(prefs.getString('khatma_plan_v1')!) as List).single as Map;
    expect(plan['completedPages'], [1, 2, 3, 4]);

    // صح عند النهاية تختم الورد وتبقى مكانها.
    await tester.tap(find.byKey(const Key('mushaf_khatma_check')));
    await _pump(tester, 8);
    expect(find.text('٥'), findsOneWidget);
    prefs = await SharedPreferences.getInstance();
    plan =
        (jsonDecode(prefs.getString('khatma_plan_v1')!) as List).single as Map;
    expect(plan['completedPages'], [1, 2, 3, 4, 5]);
    expect(plan['completedWards'], 1);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('الختمة: تجاوز نهاية الورد ثم صح يختمه ويبقى مكانه', (
    tester,
  ) async {
    _docsWithPages(const []);
    _seed({
      'quran_last_page': 7,
      'khatma_plan_v1': jsonEncode([
        {
          'id': 'khatma-1',
          'number': 1,
          'mode': 'pages',
          'goalDays': 121,
          'pagesPerDay': 5,
          'startPage': 1,
          'completedPages': <int>[],
          'createdAtMs': 1,
          'completedWards': 0,
          'lastCompletedDate': '',
        },
      ]),
    });
    await renderScreen(
      tester,
      QuranPageReaderScreen(
        initialPage: 7,
        isKhatmahMode: true,
        khatmaPlanId: 'khatma-1',
        onDownloadAllRequested: _fakeFull,
      ),
    );
    expect(find.bySemanticsLabel('إتمام الورد ✓'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mushaf_khatma_check')));
    await _pump(tester, 8);
    expect(find.text('٧'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final plan =
        (jsonDecode(prefs.getString('khatma_plan_v1')!) as List).single as Map;
    expect(plan['completedPages'], [1, 2, 3, 4, 5]);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('المزيد بعد اكتمال المصحف: حالة وحذف بلا خيارات زائدة', (
    tester,
  ) async {
    final dir = _docsWithPages([for (var p = 1; p <= 604; p++) p]);
    _seed({'quran_last_page': 1, 'mushaf_offline_downloaded': true});
    await renderScreen(
      tester,
      QuranPageReaderScreen(initialPage: 1, onDownloadAllRequested: _fakeFull),
    );
    await _settleReal(tester);
    await tester.tap(find.byKey(const Key('mushaf_more_lines')));
    await _pump(tester, 8);
    expect(find.byKey(const Key('mushaf_download_card')), findsOneWidget);
    expect(find.textContaining('٦٠٤ / ٦٠٤'), findsOneWidget);
    expect(find.byKey(const Key('mushaf_download_full')), findsNothing);
    expect(find.byKey(const Key('mushaf_download_juz')), findsNothing);
    expect(find.byKey(const Key('mushaf_download_surah')), findsNothing);
    expect(find.byKey(const Key('mushaf_download_delete')), findsOneWidget);
    // أدوات الصفحة منظمة ظاهرة في نفس الشاشة.
    expect(find.byKey(const Key('mushaf_more_search')), findsOneWidget);
    expect(find.byKey(const Key('mushaf_more_share_page')), findsOneWidget);

    await tester.tap(find.byKey(const Key('mushaf_download_delete')));
    await _pump(tester);
    await tester.tap(find.text('حذف').last);
    await _settleReal(tester);
    expect(
      File('${dir.path}/$kMushafPagesDirName/page_1.webp').existsSync(),
      isFalse,
    );
    expect(find.byKey(const Key('mushaf_download_full')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('تنزيل سورة: صح بجانبها ورسالة بنطاقها لا بالمصحف كاملًا', (
    tester,
  ) async {
    final dir = _docsWithPages(const []);
    _seed({'quran_last_page': 604});
    var attempts = 0;
    Future<MushafDownloadResult> fakeRange(
      int from,
      int to, {
      void Function(int, int)? onProgress,
    }) async {
      attempts++;
      onProgress?.call(0, to - from + 1);
      if (attempts == 1) {
        return MushafDownloadResult(
          fromPage: from,
          toPage: to,
          downloaded: 0,
          missing: to - from + 1,
        );
      }
      for (var page = from; page <= to; page++) {
        await File('${dir.path}/$kMushafPagesDirName/page_$page.webp')
            .writeAsBytes(_webpBytes());
      }
      onProgress?.call(to - from + 1, to - from + 1);
      return MushafDownloadResult(
        fromPage: from,
        toPage: to,
        downloaded: to - from + 1,
        missing: 0,
      );
    }

    await renderScreen(
      tester,
      QuranPageReaderScreen(
        initialPage: 604,
        onDownloadAllRequested: _fakeFull,
        onDownloadRangeRequested: fakeRange,
      ),
    );
    await tester.tap(find.byKey(const Key('mushaf_more_lines')));
    await _pump(tester, 8);
    expect(find.textContaining('٠ / ٦٠٤'), findsOneWidget);
    final surahChoice = tester.getCenter(
      find.byKey(const Key('mushaf_download_surah')),
    );
    final fullChoice = tester.getCenter(
      find.byKey(const Key('mushaf_download_full')),
    );
    expect(
      surahChoice.dx,
      greaterThan(fullChoice.dx),
      reason:
          'In RTL, surah range is the first visible primary download choice.',
    );
    await tester.tap(find.byKey(const Key('mushaf_download_surah')));
    await _pump(tester, 8);
    await tester.scrollUntilVisible(
      find.byKey(const Key('mushaf_download_surah_112')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await _pump(tester);
    expect(
      find.byKey(const Key('mushaf_download_surah_112_check')),
      findsNothing,
    );
    // المحاولة الأولى تفشل: نقص صريح وإعادة محاولة، لا صح.
    await tester.tap(find.byKey(const Key('mushaf_download_surah_112')));
    await _settleReal(tester);
    expect(find.textContaining('تعذّر تنزيل'), findsOneWidget);
    expect(
      find.byKey(const Key('mushaf_download_surah_112_check')),
      findsNothing,
    );
    // الاستكمال ينجح: صح بجانب السورة ورسالة نطاقها فقط.
    await tester.tap(find.text('إعادة المحاولة'));
    await _settleReal(tester);
    expect(
      find.byKey(const Key('mushaf_download_surah_112_check')),
      findsOneWidget,
    );
    expect(find.textContaining('صفحة ٦٠٤'), findsWidgets);
    expect(find.textContaining('تم تنزيل المصحف كاملًا'), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets(
    'لا صح منزّل في رئيسية السور وصح في فهرس القارئ، والمزيد ليليًا',
    (tester) async {
      _docsWithPages([1]);
      _seed({'quran_last_page': 1, 'quran_reader_theme': 'dark'});
      await renderScreen(tester, const QuranScreen());
      await _settleReal(tester);
      expect(find.byKey(const Key('mushaf_downloaded_check_١')), findsNothing);
      await unmountScreen(tester);

      await renderScreen(
        tester,
        QuranPageReaderScreen(
          initialPage: 1,
          onDownloadAllRequested: _fakeFull,
        ),
      );
      await _settleReal(tester);
      await tester.tap(find.byKey(const Key('mushaf_surah_pill')));
      await _pump(tester, 8);
      expect(
        find.byKey(const Key('mushaf_index_downloaded_check_1')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('إغلاق'));
      await _pump(tester, 8);
      await tester.tap(find.byKey(const Key('mushaf_more_lines')));
      await _pump(tester, 8);
      expect(find.byKey(const Key('mushaf_download_card')), findsOneWidget);
      expect(find.text('ليلي'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    },
  );
  test('بديل مضلعات الصفحة العادية يغطي آياتها كلها', () {
    final fallback = mushafFallbackPolygons(3);
    expect(fallback.map((p) => p.verse), [
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
    ]);
    final hit = mushafVerseAtPoint(
      fallback,
      3,
      const Offset(180, 60),
      const Size(360, 720),
      mushafPageImageRect(const Size(360, 720)),
    );
    expect(hit, isNotNull);
  });
}
