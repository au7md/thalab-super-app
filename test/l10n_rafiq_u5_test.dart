// توطين رفيق (U5): الهجري ورمضان ومركز/قارئ الأذكار والقبلة
// والسبحة ورئيسية رفيق — العربية كما كانت حرفيًا، والإنجليزية
// بلا عربية صلبة في إطار الواجهة، ونصوص الأذكار والأدعية
// المقتبسة تبقى عربية في الواجهتين.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';
import 'package:thalab_app/features/rafiq/hijri_events_screen.dart';
import 'package:thalab_app/features/rafiq/prayer_times_ui.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home, Locale locale) => MaterialApp(
      theme: ThalabTheme.lightTheme,
      locale: locale,
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  group('الهجري: العربية كما كانت والإنجليزية مترجمة', () {
    test('العناوين والبانر والأيام البيض والمناسبات', () {
      expect(ar.hijriTitle, 'التقويم الهجري والمناسبات');
      expect(ar.hijriRamadanBannerIn(5),
          'اليوم 5 من رمضان • الإمساكية والورد والعبادات');
      expect(ar.hijriRamadanBannerBefore(30),
          'متبقي 30 يوم على رمضان • الإمساكية والعبادات');
      expect(ar.hijriTodayTitle, 'التاريخ الهجري اليوم');
      expect(ar.hijriGregorianDate(13, 'ديسمبر', 2026), '13 ديسمبر 2026 م');
      expect(ar.hijriOffsetLabel, 'تعديل فرق الهلال:');
      expect(ar.hijriOffsetExact, 'مضبوط (0)');
      expect(ar.hijriOffsetValue('+1', 1), '+1 يوم');
      expect(ar.hijriOffsetValue('-2', 2), '-2 يوم');
      expect(ar.hijriWhiteDaysToday(13, 'رجب'),
          'اليوم من الأيام البيض المباركة (13 رجب)');
      expect(ar.hijriWhiteDaysUpcoming('شعبان'),
          'الأيام البيض القادمة (13، 14، 15 شعبان)');
      expect(ar.hijriFastMonThu, 'اليوم يُستحب صيامه (سنة الإثنين والخميس)');
      expect(ar.hijriUpcomingEvents, 'المناسبات الإسلامية القادمة');
      expect(ar.hijriEventDateLine(10, 'محرم', '25 يونيو 2026 م'),
          '10 محرم • يوافق 25 يونيو 2026 م');
      expect(ar.hijriMonthYear('رمضان', 1448), 'رمضان 1448 هـ');
      expect(ar.hijriCorrespondsMonth('مارس', 2027), 'يوافق مارس 2027 م');
      expect(ar.hijriSelectedWhiteDay,
          'يوم من الأيام البيض المباركة — يُستحب صيامه.');
      expect(ar.hijriEventAshuraTitle, 'يوم عاشوراء');
      expect(ar.hijriEventArafahVirtue,
          'صيامه يكفّر السنة الماضية والباقية لغير الحاج.');
    });

    test('صيغ «بعد كذا يوم» العربية كما كانت، والإنجليزية سليمة', () {
      expect(ar.hijriAfterDays(1), 'بعد يوم');
      expect(ar.hijriAfterDays(2), 'بعد يومين');
      expect(ar.hijriAfterDays(5), 'بعد 5 أيام');
      expect(ar.hijriAfterDays(10), 'بعد 10 أيام');
      expect(ar.hijriAfterDays(26), 'بعد 26 يوماً');
      expect(en.hijriAfterDays(1), 'in 1 day');
      expect(en.hijriAfterDays(26), 'in 26 days');
      expect(en.hijriRamadanBannerBefore(1),
          '1 day until Ramadan • timetable & worship');
    });

    test('إنجليزية الهجري والمناسبات بلا عربية', () {
      for (final text in [
        en.hijriTitle,
        en.hijriRamadanBannerIn(5),
        en.hijriTodayTitle,
        en.hijriOffsetLabel,
        en.hijriWhiteDaysToday(13, 'Rajab'),
        en.hijriFastThreeDays,
        en.hijriUpcomingEvents,
        en.hijriLegendWhiteDays,
        en.hijriSelectedOrdinaryDay,
        en.hijriEventNewYearTitle,
        en.hijriEventNewYearDescription,
        en.hijriEventLaylatAlQadrVirtue,
        en.hijriEventEidAlAdhaDescription,
        en.hijriCellSemantic(1, 'Ramadan', 1448, '18 February 2027'),
      ]) {
        expect(arabic.hasMatch(text), isFalse, reason: text);
      }
    });
  });

  group('الأذكار: الأقسام والقارئ', () {
    test('عناوين الأقسام باللغتين والعربي كما كان', () {
      final cats = adhkarCategories(l10n: ar);
      expect(cats.map((c) => c.titleFor(ar)), [
        'أذكار الصباح',
        'أذكار المساء',
        'أذكار الاستيقاظ',
        'أذكار النوم',
        'أذكار الصلاة',
        'الأسماء الحسنى',
        'الرقية الشرعية',
        'أذكار السفر',
        'أذكار المنزل',
        'أذكار الطعام',
        'أذكار الهم والحزن',
        'الاستغفار والتوبة',
        'أدعية قرآنية',
      ]);
      expect(cats.first.subtitleFor(ar), 'اذكر الله في صباحك');
      for (final c in cats) {
        expect(arabic.hasMatch(c.titleFor(en)), isFalse, reason: c.key);
        expect(arabic.hasMatch(c.subtitleFor(en)), isFalse, reason: c.key);
      }
      final fav = adhkarCategories(favoriteItems: const [], l10n: ar).last;
      expect(fav.titleFor(ar), 'المفضلة');
      expect(fav.subtitleFor(ar), 'أذكارك المحفوظة');
      // مرجع الاسم إطار واجهة؛ نص الاسم ومعناه يبقيان عربيًا.
      final names =
          adhkarCategories(l10n: en).firstWhere((c) => c.key == 'asma').items;
      expect(names.first.reference, 'Name 1');
      expect(arabic.hasMatch(names.first.text), isTrue);
    });

    test('نصوص المركز والقارئ العربية كما كانت', () {
      expect(ar.adhkarHubStats(8, 300), '8 أقسام · 300 ذكرًا');
      expect(ar.adhkarSearchHint, 'ابحث في الأذكار أو الأدعية أو الأبواب...');
      expect(ar.adhkarOpenSemantic('أذكار الصباح', 2, 10),
          'فتح أذكار الصباح، أُنجز 2 من 10');
      expect(ar.adhkarNowProgress(2, 10), 'الآن · 2 من 10');
      expect(ar.adhkarNoSearchResults, 'ما فيش نتيجة للبحث');
      expect(ar.adhkarCopied, 'تم نسخ الذكر بنجاح');
      expect(ar.adhkarReadCount(1), 'تم قراءة 1 ذكر');
      expect(ar.adhkarReadCount(3), 'تم قراءة 3 أذكار');
      expect(ar.adhkarProgressDone(2, 10), 'تم 2 من 10');
      expect(ar.adhkarItemDone(1), 'الذكر 1 · تمّ');
      expect(ar.adhkarItemOf(1, 10), 'الذكر 1 من 10');
      expect(ar.adhkarRepeatCount(1), '1 مرة');
      expect(ar.adhkarRepeatCount(3), '3 مرات');
      expect(ar.adhkarFinishedTitle, 'أتممت هذه الأذكار');
      expect(ar.adhkarCounterSemantic(1, 2, 3),
          'اضغط للتسبيح، الذكر 1، المتبقي 2 من 3');
      expect(
          ar.adhkarShareText('نص', 'مرجع', ''), 'نص\n\n(مرجع) — تطبيق الثعلب');
      expect(en.adhkarShareText('نص', 'مرجع', ''), 'نص\n\n(مرجع) — Thalab app');
      for (final text in [
        en.adhkarHubStats(8, 300),
        en.adhkarSearchHint,
        en.adhkarFavoritesEmpty,
        en.adhkarCopied,
        en.adhkarFontDecrease,
        en.adhkarShowDone(2),
        en.adhkarReadCount(3),
        en.adhkarFinishedTitle,
        en.adhkarCounterLine(1, 2, 3),
      ]) {
        expect(arabic.hasMatch(text), isFalse, reason: text);
      }
    });
  });

  group('القبلة ورئيسية رفيق', () {
    test('حروف البوصلة وتسميات الموقع المحفوظة', () {
      expect([ar.qiblaDialN, ar.qiblaDialE, ar.qiblaDialS, ar.qiblaDialW],
          ['ش', 'ق', 'ج', 'غ']);
      expect([en.qiblaDialN, en.qiblaDialE, en.qiblaDialS, en.qiblaDialW],
          ['N', 'E', 'S', 'W']);
      // تسمية مدينة قبلة مختصرة وتسمية GPS محفوظة تُعرضان بالإنجليزية.
      expect(resolveLocationLabel(ar, 'المنصورة، مصر'), 'المنصورة، مصر');
      expect(resolveLocationLabel(en, 'المنصورة، مصر'), 'Mansoura, Egypt');
      expect(resolveLocationLabel(en, 'طنطا، مصر'), 'Tanta, Egypt');
      expect(resolveLocationLabel(ar, 'موقعك الحالي (30.04, 31.24)'),
          'موقعك الحالي (30.04, 31.24)');
      expect(resolveLocationLabel(en, 'موقعك الحالي (30.04, 31.24)'),
          'Your current location (30.04, 31.24)');
      expect(resolveLocationLabel(ar, 'Your current location (30.04, 31.24)'),
          'موقعك الحالي (30.04, 31.24)');
    });

    test('البانر الوقتي: العربي كما كان والدعاء المقتبس يبقى عربيًا', () {
      expect(ar.rafiqHomeTimelyAfterPrayerTitle, 'أذكار بعد الصلاة');
      expect(ar.rafiqHomeTimelyAfterPrayerSubtitle('الفجر'),
          'دُبُر صلاة الفجر — استغفر الله ثلاثاً وسبّح');
      expect(ar.rafiqHomeTimelyAfterPrayerBadge, 'وقت الفرض الآن');
      expect(ar.rafiqHomeTimelyMiddayTitle, 'أذكار وتسابيح الظهيرة');
      expect(ar.rafiqHomeTimelySleepBadge, 'قبل المنام');
      expect(en.rafiqHomeTimelyWakingSubtitle,
          'الحمد لله الذي أحيانا بعد ما أماتنا وإليه النشور');
      expect(en.rafiqHomeTimelyMorningSubtitle,
          contains('fortify your day with dhikr'));
      expect(arabic.hasMatch(en.rafiqHomeTimelyAfterPrayerTitle), isFalse);
    });
  });

  group('شاشات باللغتين', () {
    testWidgets('الهجري بالعربية ثم بالإنجليزية', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(const HijriEventsScreen(), const Locale('ar')));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('التقويم'), findsWidgets);
      expect(find.text('التاريخ الهجري اليوم'), findsOneWidget);
      // الشهري بلا قسم مناسبات مكرر وبلا «العودة لليوم» (محاكاة معتمدة).
      expect(find.text('المناسبات الإسلامية القادمة'), findsNothing);
      expect(find.text('العودة لليوم'), findsNothing);
      expect(t.takeException(), isNull);

      await t.pumpWidget(_app(const HijriEventsScreen(), const Locale('en')));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text("Today's Hijri date"), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await t.drag(
            find.byType(ListView).hitTestable().first, const Offset(0, -500));
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Upcoming Islamic occasions'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('مركز الأذكار وقارئه بالإنجليزية، والنص يبقى عربيًا',
        (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(const AdhkarHubScreen(), const Locale('en')));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Adhkar'), findsOneWidget);
      expect(find.text('Morning adhkar'), findsWidgets);
      expect(t.takeException(), isNull);

      await t.pumpWidget(_app(
        AdhkarReaderScreen(
          title: 'Morning adhkar',
          categoryKey: 'sabah',
          items: AdhkarRepository.morningAdhkar,
          accent: const Color(0xFFD97706),
        ),
        const Locale('en'),
      ));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.byTooltip('Decrease font size'), findsOneWidget);
      expect(find.textContaining('1 of'), findsWidgets);
      expect(find.textContaining('tap to count'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
