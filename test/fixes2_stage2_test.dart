// إصلاحات ٢ — المرحلة الثانية: ملء صفحة المصحف بلا فراغات،
// بحث بالكلمة/الآية، إعدادات مواقيت منظمة، وحذف البطاقة
// المكررة أسفل شاشة المواقيت.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/prayer_settings.dart';
import 'package:thalab_app/features/rafiq/mushaf_page_fill.dart';
import 'package:thalab_app/features/rafiq/prayer_times_screen.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/quran_search.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  test('فهرس البحث كسول: لا يُبنى قبل أول استخدام', () {
    expect(QuranSearchIndex.isLoaded, isFalse);
    final index = QuranSearchIndex.ensureLoaded();
    expect(QuranSearchIndex.isLoaded, isTrue);
    expect(index.verseCount, 6236);
    // قياس فعلي: نص مطبّع أقل من ١MB، بلا أي بيانات مضافة
    // لحجم التطبيق (يُبنى في الذاكرة من نص موجود أصلًا).
    expect(index.normalizedBytes, lessThan(1024 * 1024));
    expect(index.normalizedBytes, greaterThan(0));
  });

  test('تطبيع عربي: تشكيل وة/ه وى/ي وهمزات وألف وصل وتطويل', () {
    expect(normalizeQuranSearchText('ٱلرَّحۡمَٰنِ'), 'الرحمن');
    expect(normalizeQuranSearchText('رَحْمَةٌ'), 'رحمه');
    expect(normalizeQuranSearchText('هُدَى'), 'هدي');
    expect(normalizeQuranSearchText('إِيَّاكَ'), 'اياك');
    expect(normalizeQuranSearchText('ٱلۡقُرۡءَانُ'), 'القران');
    expect(normalizeQuranSearchText('القرآن'), 'القران');
    expect(normalizeQuranSearchText('الصـــبر'), 'الصبر');
    expect(normalizeQuranSearchText('  تطمئن   القلوب '), 'تطمين القلوب');
    expect(normalizeQuranSearchText('تطمئن، القلوب'), 'تطمين القلوب');
  });

  test('بحث بالكلمة: نتائج بترتيب المصحف داخل الرتبة وصفحة صحيحة', () {
    final index = QuranSearchIndex.ensureLoaded();

    final sabr = index.search('الصبر', cap: 200);
    expect(sabr.total, greaterThan(50));
    expect((sabr.hits.first.surah, sabr.hits.first.verse), (2, 45));
    final baqara153 = sabr.hits.firstWhere(
      (h) => h.surah == 2 && h.verse == 153,
    );
    expect(baqara153.page, 23);
    expect(sabr.hits.any((h) => h.surah == 39 && h.verse == 10), isTrue);

    final noor = index.search('نور', cap: 200);
    final kahf35 = noor.hits.firstWhere((h) => h.surah == 24 && h.verse == 35);
    expect(kahf35.page, 354);
    expect(kahf35.rank, 0);
    // الرتب غير متناقصة، وداخل الرتبة ترتيب المصحف.
    for (var i = 1; i < noor.hits.length; i++) {
      final prev = noor.hits[i - 1];
      final curr = noor.hits[i];
      expect(curr.rank, greaterThanOrEqualTo(prev.rank));
      if (curr.rank == prev.rank) {
        expect(
          curr.surah * 1000 + curr.verse,
          greaterThan(prev.surah * 1000 + prev.verse),
        );
      }
    }

    final phrase = index.search('تطمئن القلوب');
    expect((phrase.hits.first.surah, phrase.hits.first.verse), (13, 28));
    expect(phrase.hits.first.page, 252);
    final punctuatedPhrase = index.search('تطمئن، القلوب');
    expect(
      (punctuatedPhrase.hits.first.surah, punctuatedPhrase.hits.first.verse),
      (13, 28),
    );

    final fullPhrase = index.search('إن الله مع الصابرين');
    expect(
      (fullPhrase.hits.first.surah, fullPhrase.hits.first.verse),
      (2, 153),
    );

    // ة/ه وى/ي في البحث يصلان للنص المشكّل.
    expect(index.search('رحمه').hits.first.verseText, contains('رَحۡمَة'));
    expect(
      index.search('هدي').hits.any((h) => h.surah == 2 && h.verse == 2),
      isTrue,
    );

    // «لا ينهاكم» رسمها العثماني «ينهٰكم»: تظهر في أول
    // النتائج لا مدفونة تحت مطابقات تتابع ضعيفة
    // (الممتحنة ٨).
    final yanhakum = index.search('لا ينهاكم');
    final mumtahana8 = yanhakum.hits.indexWhere(
      (h) => h.surah == 60 && h.verse == 8,
    );
    expect(mumtahana8, greaterThanOrEqualTo(0));
    expect(mumtahana8, lessThan(10));
    expect(yanhakum.hits[mumtahana8].page, inInclusiveRange(549, 551));
    expect(yanhakum.hits[mumtahana8].rank, lessThan(3));

    // بلا سقف: النتائج كاملة. وبسقف وإزاحة: الدفعات
    // مجتمعة تساوي الكل بلا تكرار ولا فقد.
    final capped = index.search('الله', cap: 60);
    expect(capped.hits.length, 60);
    expect(capped.total, greaterThan(60));
    final all = index.search('الله');
    expect(all.hits.length, all.total);
    final paged = <String>{
      for (var offset = 0; offset < capped.total; offset += 60)
        for (final hit in index.search('الله', cap: 60, offset: offset).hits)
          '${hit.surah}:${hit.verse}',
    };
    expect(paged.length, capped.total);
    expect(index.search('').total, 0);
    expect(index.search('xyz').total, 0);
  });

  test('تظليل المقتطف يقع على موضع الكلمة في النص المشكّل', () {
    final index = QuranSearchIndex.ensureLoaded();
    final hit = index
        .search('الصبر', cap: 200)
        .hits
        .firstWhere((h) => h.surah == 2 && h.verse == 153);
    expect(hit.snippetHighlights, isNotEmpty);
    final highlighted = [
      for (final (start, end) in hit.snippetHighlights)
        normalizeQuranSearchText(hit.snippet.substring(start, end)),
    ].join(' ');
    expect(highlighted, contains('صبر'));
  });

  test('ملء الصفحة: هامش ٦ وتمدد بسقف ٦٪ وإطار ورق يمتص الباقي', () {
    // شاشة طويلة: الصفحة أطول طبيعيًّا من أن تملأ، فيُمدَّد
    // بسقف ٦٪ فقط والباقي إطار علوي/سفلي متساوٍ.
    final tall = computeMushafPageFill(
      area: const Size(360, 700),
      imageAspectRatio: 0.64,
    );
    expect(tall.width, 348); // 360 - 6*2
    expect(tall.stretch, closeTo(1.06, 0.0001));
    expect(tall.height, closeTo(348 / 0.64 * 1.06, 0.01));
    expect(tall.frameTop, tall.frameBottom);
    expect(
      tall.frameTop + tall.height + tall.frameBottom,
      closeTo(700 - 12, 0.01),
    );

    // شاشة قصيرة: تناسب الارتفاع بنسبة أبعادها بلا قصّ ولا تمدد.
    final short = computeMushafPageFill(
      area: const Size(800, 360),
      imageAspectRatio: 0.64,
    );
    expect(short.stretch, 1);
    expect(short.height, 348);
    expect(short.width, closeTo(348 * 0.64, 0.01));
    expect(short.frameTop + short.frameBottom, 0);

    // ملاءمة تامة: لا تمدد ولا إطار.
    final exact = computeMushafPageFill(
      area: const Size(372, 574.5),
      imageAspectRatio: 0.64,
    );
    expect(exact.stretch, closeTo(1, 0.01));
  });

  testWidgets('بحث الآيات في الواجهة: تبويبات ونتيجة تفتح الصفحة وبطاقتها', (
    t,
  ) async {
    seedPreferences();
    await renderScreen(t, const QuranScreen());
    await t.tap(find.byTooltip('بحث في المصحف'));
    await _pump(t);

    // التبويبات الثلاثة، والافتراضي كلمة أو آية بأمثلتها.
    expect(find.byKey(const ValueKey('mushaf-search-tab-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('mushaf-search-tab-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('mushaf-search-tab-2')), findsOneWidget);
    expect(find.text('كلمة أو آية'), findsOneWidget);
    expect(find.text('الصبر'), findsOneWidget);

    await t.enterText(find.byType(TextField).first, 'الصبر');
    await _pump(t, 4);
    final hit153 = find.byKey(const ValueKey('mushaf-verse-hit-2-153'));
    expect(hit153, findsOneWidget);
    expect(find.textContaining('نتيجة'), findsWidgets);

    // الضغط يفتح الصفحة المصوّرة ٢٣ مع بطاقة الآية، وشريط
    // القارئ يعرض رقم الصفحة فقط.
    await t.tap(hit153);
    await _pump(t, 8);
    expect(find.text('٢٣'), findsOneWidget);
    expect(find.textContaining('٢٣ / ٦٠٤'), findsNothing);
    expect(find.textContaining('آية ١٥٣'), findsWidgets);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('بحث السورة والصفحة القديم سليم في تبويبيه', (t) async {
    seedPreferences();
    await renderScreen(t, const QuranScreen());
    await t.tap(find.byTooltip('بحث في المصحف'));
    await _pump(t);

    // تبويب السورة: مقترحة أولًا ثم فلترة بالاسم.
    await t.tap(find.byKey(const ValueKey('mushaf-search-tab-0')));
    await _pump(t, 3);
    expect(find.text('سور مقترحة'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'الكهف');
    await _pump(t, 3);
    expect(find.text('الكهف'), findsWidgets);

    // تبويب الصفحة: رقم صحيح يعرض نتيجته والصفحات السريعة موجودة.
    await t.tap(find.byKey(const ValueKey('mushaf-search-tab-1')));
    await _pump(t, 3);
    expect(find.text('صفحات سريعة'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '23');
    await _pump(t, 3);
    expect(find.text('صفحة ٢٣'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  void seedPrayer() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saved_lat': 30.0444,
      'saved_lng': 31.2357,
      'saved_loc_name': 'القاهرة، مصر',
      'saved_loc_mode': 'أوفلاين',
      'mushaf_offline_downloaded': true,
      'mushaf_asked_offline_download': true,
      'mushaf_legacy_png_cleared': true,
    });
    PrayerSettings.methodOverride = '';
    PrayerSettings.asrMadhab = 'shafi';
    PrayerSettings.fajrOffset = PrayerSettings.sunriseOffset = 0;
    PrayerSettings.dhuhrOffset = PrayerSettings.asrOffset = 0;
    PrayerSettings.maghribOffset = PrayerSettings.ishaOffset = 0;
  }

  testWidgets(
    'إعدادات المواقيت: بطاقات بلا قسم موقع وشبكة ثابتة وحفظ ثابت بملخص',
    (t) async {
      seedPrayer();
      await renderScreen(t, const PrayerTimesScreen());

      // الترس موجود ويفتح الإعدادات.
      expect(find.byTooltip('الإعدادات'), findsOneWidget);
      await t.tap(find.byTooltip('الإعدادات'));
      await _pump(t);
      expect(find.text('إعدادات المواقيت'), findsOneWidget);
      // قسم الموقع محذوف من الإعدادات: تعيينه من شريط الصفحة.
      expect(
        find.byKey(const ValueKey('prayer-settings-location')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('prayer-settings-method')),
        findsOneWidget,
      );
      // زر الحفظ ثابت ظاهر بملخصه دون تمرير.
      expect(
        find.byKey(const ValueKey('prayer-settings-save-bar')),
        findsOneWidget,
      );
      expect(find.text('حفظ وتطبيق'), findsOneWidget);
      expect(find.textContaining('القاهرة'), findsWidgets);

      // شبكة الطرق: خانات متساوية الحجم والارتفاع.
      final egyptian = find.byKey(const ValueKey('prayer-method-egyptian'));
      final kuwait = find.byKey(const ValueKey('prayer-method-kuwait'));
      await t.scrollUntilVisible(
        kuwait,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _pump(t, 3);
      expect(t.getSize(egyptian), t.getSize(kuwait));

      // اختيار طريقة يحدّث الملخص فورًا كما كان الحفظ فوريًّا.
      await t.tap(kuwait);
      await _pump(t, 3);
      expect(PrayerSettings.methodOverride, 'kuwait');
      expect(find.textContaining('الكويت'), findsWidgets);

      // المذهب مبدّل ثنائي بشرح أثره، ويحدّث الإعداد فورًا.
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('prayer-madhab-toggle')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _pump(t, 3);
      expect(
        find.byKey(const ValueKey('prayer-settings-madhab')),
        findsOneWidget,
      );
      await t.tap(find.text('حنفي'));
      await _pump(t, 3);
      expect(PrayerSettings.asrMadhab, 'hanafi');
      expect(find.textContaining('يؤثر في وقت العصر فقط'), findsOneWidget);

      // بطاقتا التعديل اليدوي ورؤية الهلال عند التمرير لنهايتها.
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('prayer-settings-crescent')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _pump(t, 3);
      expect(
        find.byKey(const ValueKey('prayer-settings-adjust')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('prayer-settings-crescent')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    },
  );

  testWidgets('أسفل المواقيت: لا بطاقة مكررة والمصادر باقية والترس يعمل', (
    t,
  ) async {
    seedPrayer();
    await renderScreen(t, const PrayerTimesScreen());
    expect(find.byTooltip('الإعدادات'), findsOneWidget);

    // مرّر لنهاية الشاشة.
    for (var i = 0; i < 8; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -600));
      await _pump(t, 2);
    }
    expect(find.text('طريقة الحساب والمذهب'), findsNothing);
    expect(find.textContaining('المصادر بأمانة'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
