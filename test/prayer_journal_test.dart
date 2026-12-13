import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/prayer_journal.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/prayer_journal_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

PrayerJournal _journalWith(Map<DateTime, List<String>> complete) {
  var journal = PrayerJournal.empty;
  complete.forEach((day, keys) {
    for (final key in keys) {
      journal = journal.withMark(day, key, PrayerMark.onTime);
    }
  });
  return journal;
}

void main() {
  final today = DateTime(2026, 12, 13);

  group('علامات وسلسلة ومراجعة', () {
    test('وضع ومسح وتجاهل صلاة غير معروفة', () {
      var journal = PrayerJournal.empty
          .withMark(today, 'fajr', PrayerMark.late)
          .withMark(today, 'nope', PrayerMark.onTime);
      expect(journal.markOn(today, 'fajr'), PrayerMark.late);
      expect(journal.markedCountOn(today), 1);
      journal = journal.withMark(today, 'fajr', null);
      expect(journal.totalMarked, 0);
      expect(journal.encode(), '{}');
    });

    test('اليوم غير المكتمل لا يكسر سلسلة أمس', () {
      final journal = _journalWith({
        DateTime(2026, 12, 12): prayerJournalKeys,
        DateTime(2026, 12, 11): prayerJournalKeys,
        DateTime(2026, 12, 10): ['fajr'],
        today: ['fajr', 'dhuhr'],
      });
      expect(journal.streakOn(today), 2);
      final completed = _journalWith({
        DateTime(2026, 12, 12): prayerJournalKeys,
        today: prayerJournalKeys,
      });
      expect(completed.streakOn(today), 2);
      expect(PrayerJournal.empty.streakOn(today), 0);
    });

    test('مراجعة 7 أيام تعدّ العلامات والصلوات بلا أيام خارج النطاق', () {
      var journal = _journalWith({
        today: prayerJournalKeys,
        DateTime(2026, 12, 7): prayerJournalKeys,
        DateTime(2026, 12, 6): prayerJournalKeys, // خارج السبعة
      });
      journal = journal.withMark(today, 'isha', PrayerMark.makeup);
      final review = journal.reviewLastDays(today);
      expect(review.marked, 10);
      expect(review.possible, 35);
      expect(review.completeDays, 2);
      expect(review.byMark[PrayerMark.makeup], 1);
      expect(review.byMark[PrayerMark.onTime], 9);
      expect(review.byPrayer['fajr'], 2);
    });
  });

  group('مخزن محصّن وقرار النسخة', () {
    test('قيم مشوّهة تُتخطى وحدها وتاريخ متدحرج يُرفض', () {
      final journal = PrayerJournal.decode(
        '{"2026-02-31":{"fajr":"o"},"2026-12-13":{"fajr":"x","isha":"m","nope":"o"},"bad":5}',
      );
      expect(journal.totalMarked, 1);
      expect(journal.markOn(today, 'isha'), PrayerMark.makeup);
      expect(PrayerJournal.decode('لا').totalMarked, 0);
      expect(PrayerJournal.decode(null).totalMarked, 0);
    });

    test('يدخل النسخة افتراضيًا ويُستبعد بمفتاحه صراحة في الاتجاهين', () async {
      SharedPreferences.setMockInitialValues({
        PrayerJournalStore.prefsKey: '{"2026-12-13":{"fajr":"o"}}',
      });
      var prefs = await SharedPreferences.getInstance();
      expect(isBackupSecretKey(PrayerJournalStore.prefsKey), isFalse);
      expect(backupSnapshotPrefs(prefs), contains(PrayerJournalStore.prefsKey));

      SharedPreferences.setMockInitialValues({
        PrayerJournalStore.prefsKey: '{"2026-12-13":{"fajr":"o"}}',
        PrayerJournalStore.backupExcludedKey: true,
      });
      prefs = await SharedPreferences.getInstance();
      expect(
        backupSnapshotPrefs(prefs),
        isNot(contains(PrayerJournalStore.prefsKey)),
      );
      // نسخة قديمة تحمل سجلًا لا تكتب فوق سجل جهاز مستبعِد.
      await restoreBackupPrefs(prefs, {
        PrayerJournalStore.prefsKey: '{"2026-01-01":{"isha":"m"}}',
      });
      expect(
        prefs.getString(PrayerJournalStore.prefsKey),
        '{"2026-12-13":{"fajr":"o"}}',
      );
    });

    test('تبديل نفس العلامة يمسحها', () async {
      SharedPreferences.setMockInitialValues({});
      var journal = await PrayerJournalStore.toggle(
        today,
        'asr',
        PrayerMark.late,
      );
      expect(journal.markOn(today, 'asr'), PrayerMark.late);
      journal = await PrayerJournalStore.toggle(today, 'asr', PrayerMark.late);
      expect(journal.markOn(today, 'asr'), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PrayerJournalStore.prefsKey), isNull);
    });
  });

  group('خطة التذكير اللطيف', () {
    List<DateTime> timesOf(DateTime day) => [
          for (var i = 0; i < 5; i++)
            DateTime(day.year, day.month, day.day, 5 + i * 3),
        ];

    test('مطفأ = لا خطة، ومسجّلة لا تُذكَّر، وما فات لا يُجدوَل', () {
      final now = DateTime(2026, 12, 13, 6);
      expect(
        prayerJournalReminderPlan(
          journal: PrayerJournal.empty,
          remindMinutes: 0,
          now: now,
          prayerTimesOf: timesOf,
          daysAhead: 1,
        ),
        isEmpty,
      );
      final journal = PrayerJournal.empty.withMark(
        today,
        'dhuhr',
        PrayerMark.onTime,
      );
      final plan = prayerJournalReminderPlan(
        journal: journal,
        remindMinutes: 30,
        now: now,
        prayerTimesOf: timesOf,
        daysAhead: 1,
      );
      // الفجر 5:00+30 فات، الظهر مسجّلة، يبقى العصر/المغرب/العشاء.
      expect(plan.map((r) => r.prayerKey), ['asr', 'maghrib', 'isha']);
      expect(plan.first.notifyAt, DateTime(2026, 12, 13, 11, 30));
    });
  });

  group('اكتشاف وبحث ومفضلة', () {
    test('في السجل ويُبحث بالعربية والإنجليزية بلا همزات', () {
      final tool = MoreRegistry.byId('prayer_journal');
      expect(tool, isNotNull);
      expect(tool!.matches('سجل صلاتي'), isTrue);
      expect(tool.matches('قضاء'), isTrue);
      expect(tool.matches('prayer journal'), isTrue);
      expect(tool.matches('Prayer Log'), isTrue);
    });
  });

  group('شاشة بلغتين', () {
    Future<void> pump(WidgetTester tester, Locale locale) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PrayerJournalScreen(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('عربي: تسجيل صلاة بضغطة يظهر في العدّاد', (tester) async {
      await pump(tester, const Locale('ar'));
      expect(find.text('سجلّ صلاتي'), findsWidgets);
      expect(find.text('في وقتها'), findsWidgets);
      await tester.tap(find.text('في وقتها').first);
      await tester.pumpAndSettle();
      expect(find.text('سجّلت 1 من 5'), findsOneWidget);
      final journal = await PrayerJournalStore.load();
      expect(journal.markedCountOn(DateTime.now()), 1);
    });

    testWidgets('إنجليزي: عناوين وعلامات موطّنة', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.text('My Prayer Journal'), findsWidgets);
      expect(find.text('On time'), findsWidgets);
      expect(find.text('Makeup'), findsWidgets);
    });
  });
}
