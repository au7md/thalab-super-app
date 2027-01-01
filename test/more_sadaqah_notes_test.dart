// ركنا «صدقة جارية» و«ملاحظات سريعة» الموحّدان: منطق
// الاستمرارية، ترتيب/حفظ الملاحظات، توصيل السجل (وحذف النسبة
// وفرق التواريخ منه)، وتدفقات الشاشتين بحفظ محلي حقيقي
// بمفاتيح موحّدة واحدة (more_sadaqah_*).

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  test('٨٤ فكرة متنوعة محلية بلا تكرار ومتوازنة على الفئات السبع', () {
    final ar = sadaqahIdeas(lookupAppLocalizations(const Locale('ar')));
    final en = sadaqahIdeas(lookupAppLocalizations(const Locale('en')));
    expect(ar, hasLength(sadaqahIdeaCount));
    expect(en, hasLength(sadaqahIdeaCount));
    expect(ar.toSet(), hasLength(sadaqahIdeaCount));
    expect(en.toSet(), hasLength(sadaqahIdeaCount));
    for (var kind = 0; kind < 7; kind++) {
      expect(
        [
          for (var index = 0; index < sadaqahIdeaCount; index++)
            if (sadaqahIdeaKind(index) == kind) index,
        ],
        hasLength(12),
      );
    }
    expect(sadaqahParseLog('{"2026-12-17":27}'), {'2026-12-17': 27});
    expect(sadaqahParseLog('{"2026-12-17":55}'), {'2026-12-17': 55});
    expect(sadaqahParseLog('{"2026-12-17":83}'), {'2026-12-17': 83});
  });

  group('استمرارية صدقة جارية', () {
    final now = DateTime(2026, 12, 17, 10);

    test('تبقى إن كان آخر إتمام اليوم أو أمس، وتنقطع بعد يوم فائت', () {
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-17',
          now: now,
        ),
        5,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-16',
          now: now,
        ),
        5,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-15',
          now: now,
        ),
        0,
      );
      expect(
        sadaqahEffectiveStreak(storedStreak: 5, lastDoneDate: null, now: now),
        0,
      );
      expect(
        sadaqahEffectiveStreak(storedStreak: 5, lastDoneDate: 'تالف', now: now),
        0,
      );
    });

    test('إتمام اليوم بعد أمس يزيد، وبعد انقطاع يبدأ من واحد', () {
      expect(
        sadaqahNextStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-16',
          now: now,
        ),
        6,
      );
      expect(
        sadaqahNextStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-10',
          now: now,
        ),
        1,
      );
      expect(
        sadaqahNextStreak(storedStreak: 0, lastDoneDate: null, now: now),
        1,
      );
    });

    test('مفتاح اليوم بصيغة ثابتة عبر حدود الشهر والسنة', () {
      expect(sadaqahDayKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(sadaqahDayKey(DateTime(2026, 12, 31)), '2026-12-31');
    });

    test('بديلا البذرة من نوعين مختلفين عنها وعن بعضهما', () {
      for (var day = 1; day <= 28; day++) {
        final date = DateTime(2026, 2, day);
        final alternatives = sadaqahAlternativeIdeas(date);
        expect(alternatives, hasLength(2));
        final kinds = {
          sadaqahIdeaKind(sadaqahIdeaIndexOfDay(date)),
          for (final index in alternatives) sadaqahIdeaKind(index),
        };
        expect(kinds, hasLength(3), reason: 'يوم $day');
      }
    });

    test('الأثر المصنف يعدّ أيام السجل بأنواعها فقط', () {
      final counts = sadaqahKindCounts({
        '2026-12-10': 0, // كلمة طيبة
        '2026-12-11': 6, // كلمة طيبة
        '2026-12-12': 1, // غرس
        '2026-12-13': 5, // علم نافع
      });
      expect(counts[sadaqahIdeaKind(0)], 2);
      expect(counts[sadaqahIdeaKind(1)], 1);
      expect(counts[sadaqahIdeaKind(5)], 1);
      expect(counts.length, 3);
      expect(sadaqahKindCounts(const {}), isEmpty);
    });

    test('تقدم الأسبوع يعدّ آخر سبعة أيام من السجل وآخر يوم قديم', () {
      final log = {
        sadaqahDayKey(DateTime(2026, 12, 17)): 0,
        sadaqahDayKey(DateTime(2026, 12, 15)): 1,
        sadaqahDayKey(DateTime(2026, 12, 10)): 2, // خارج الأسبوع
      };
      expect(
        sadaqahDoneInLastDays(
          log: log,
          lastDoneDate: '2026-12-16',
          now: now,
          days: 7,
        ),
        3,
      );
    });
  });

  group('سجل المزيد', () {
    test('الدفتر والنسبة وفرق التواريخ محذوفون من السجل', () {
      expect(MoreRegistry.byId('sadaqah'), isNull);
      expect(MoreRegistry.byId('notes'), isNull);
      expect(MoreRegistry.byId('percent'), isNull);
      expect(MoreRegistry.byId('date_diff'), isNull);
      expect(MoreRegistry.byId('text'), isNull);
    });

    test('عنوان المنبّه ووصفه بالعربية والإنجليزية', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(MoreRegistry.byId('alarm')!.titleFor(ar), isNotEmpty);
      expect(MoreRegistry.byId('alarm')!.titleFor(en), isNotEmpty);
      expect(MoreRegistry.byId('alarm')!.subtitleFor(en), isNotEmpty);
    });
  });

  group('شاشة صدقة جارية', () {
    testWidgets(
      'إتمام اليوم يزيد الاستمرارية والإجمالي ويُحفظ، والتراجع يعيدهما',
      (tester) async {
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        SharedPreferences.setMockInitialValues(<String, Object>{
          SadaqahPrefs.streakDays: 4,
          SadaqahPrefs.totalDays: 10,
          SadaqahPrefs.lastDoneDate: sadaqahDayKey(yesterday),
          SadaqahPrefs.intention: 'عمل محفوظ',
        });
        await renderScreen(tester, const SadaqahScreen());
        expect(find.text('صدقة جارية'), findsWidgets);
        expect(find.text('4 يوم متتالٍ'), findsOneWidget);
        // بذرة اليوم حاضرة بزر إتمامها الوحيد وطريق الأسبوع.
        expect(find.text('بذرة اليوم'), findsOneWidget);
        expect(find.text('طريقك هذا الأسبوع'), findsOneWidget);

        await tester.ensureVisible(find.text('فعلت خيرًا اليوم'));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.tap(find.text('فعلت خيرًا اليوم'));
        await tester.pump(const Duration(milliseconds: 300));
        var prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt(SadaqahPrefs.streakDays), 5);
        expect(prefs.getInt(SadaqahPrefs.totalDays), 11);
        expect(prefs.getString(SadaqahPrefs.lastDoneDate), sadaqahDayKey(now));
        // سجل الأثر كتب يوم الإتمام برقم فكرته.
        expect(sadaqahParseLog(prefs.getString(SadaqahPrefs.doneLog)), {
          sadaqahDayKey(now): sadaqahIdeaIndexOfDay(now),
        });

        // البطاقة تقصر بعد الإتمام باختفاء البديلين، فيُمرَّر
        // لزر التراجع قبل ضغطه.
        await tester.scrollUntilVisible(
          find.text('أتممت عمل اليوم ✓ — اضغط للتراجع'),
          -300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('أتممت عمل اليوم ✓ — اضغط للتراجع'));
        await tester.pump(const Duration(milliseconds: 300));
        prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt(SadaqahPrefs.streakDays), 4);
        expect(prefs.getInt(SadaqahPrefs.totalDays), 10);
        expect(
          prefs.getString(SadaqahPrefs.lastDoneDate),
          sadaqahDayKey(yesterday),
        );
        expect(sadaqahParseLog(prefs.getString(SadaqahPrefs.doneLog)), isEmpty);
        await unmountScreen(tester);
      },
    );

    testWidgets('إنجليزية وليلي على شاشة ضيقة بلا تجاوز', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SadaqahPrefs.streakDays: 3,
        SadaqahPrefs.totalDays: 9,
        SadaqahPrefs.intention: 'A daily deed',
      });
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.darkTheme,
          locale: const Locale('en'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const SadaqahScreen(),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text("Today's seed"), findsOneWidget);
      expect(find.text('Your path this week'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Your intention'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(TextField), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Your impact log'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });

    testWidgets('حفظ النية من الحقل ومن اقتراح جاهز', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await renderScreen(tester, const SadaqahScreen());

      await tester.scrollUntilVisible(
        find.byType(TextField),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(find.byType(TextField).first, 'نية أكتبها بنفسي');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('حفظ'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('حفظ'));
      await tester.pump(const Duration(milliseconds: 300));
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SadaqahPrefs.intention), 'نية أكتبها بنفسي');

      await tester.ensureVisible(find.text('كلمة طيبة لشخص'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('كلمة طيبة لشخص'));
      await tester.pump(const Duration(milliseconds: 300));
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SadaqahPrefs.intention), 'كلمة طيبة لشخص');
      await unmountScreen(tester);
    });

    testWidgets('اختيار بديل البذرة يُسجل هو عند الإتمام لا الافتراضي', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await renderScreen(tester, const SadaqahScreen());
      final ar = lookupAppLocalizations(const Locale('ar'));
      final now = DateTime.now();
      final alternative = sadaqahAlternativeIdeas(now).first;
      final alternativeText = sadaqahIdeas(ar)[alternative];

      await tester.ensureVisible(find.text(alternativeText));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text(alternativeText));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.ensureVisible(find.text('فعلت خيرًا اليوم'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('فعلت خيرًا اليوم'));
      await tester.pump(const Duration(milliseconds: 300));
      final prefs = await SharedPreferences.getInstance();
      expect(sadaqahParseLog(prefs.getString(SadaqahPrefs.doneLog)), {
        sadaqahDayKey(now): alternative,
      });
      await unmountScreen(tester);
    });

    testWidgets('أثر مصنف بعدّات السجل وتذكير واحد بلا تكرار', (tester) async {
      final now = DateTime.now();
      String dayKey(int daysAgo) =>
          sadaqahDayKey(DateTime(now.year, now.month, now.day - daysAgo));
      SharedPreferences.setMockInitialValues(<String, Object>{
        SadaqahPrefs.streakDays: 2,
        SadaqahPrefs.totalDays: 4,
        SadaqahPrefs.lastDoneDate: dayKey(1),
        SadaqahPrefs.doneLog:
            '{"${dayKey(1)}":0,"${dayKey(2)}":6,"${dayKey(3)}":1}',
      });
      await renderScreen(tester, const SadaqahScreen());

      await tester.scrollUntilVisible(
        find.text('سجل أثرك'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      // كلمة طيبة يومان وغرس يوم، من السجل وحده.
      expect(find.text('كلمة طيبة'), findsWidgets);
      expect(find.text('2'), findsWidgets);
      expect(find.text('غرس'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('ذكّرني كل يوم'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      // بطاقة تذكير واحدة: مفتاح واحد ووقت واحد، بلا عنوان قسم.
      expect(find.byType(Switch), findsOneWidget);
      expect(find.textContaining('وقت التذكير'), findsOneWidget);
      expect(find.text('التذكير اليومي'), findsNothing);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });

    testWidgets('داكن وأكبر خط بلا فيض حتى آخر الشاشة', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SadaqahPrefs.streakDays: 3,
        SadaqahPrefs.totalDays: 9,
        SadaqahPrefs.intention: 'عمل خير يومي',
      });
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.darkTheme,
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const SadaqahScreen(),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.scrollUntilVisible(
        find.text('ذكّرني كل يوم'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('ذكّرني كل يوم'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });
  });
}
