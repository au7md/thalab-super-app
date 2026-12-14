import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/dua_journal.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/dua_journal_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('نموذج وترميز', () {
    test('دورة ترميز تحفظ النص والرابط والوسم', () {
      final entries = [
        DuaEntry(
          id: 'a',
          text: 'دعاء أول',
          createdAtMs: 2000,
          answeredAtMs: 3000,
          link: const DuaLink.verse(surah: 2, verse: 255, surahName: 'البقرة'),
        ),
        const DuaEntry(
          id: 'b',
          text: 'دعاء ثانٍ',
          createdAtMs: 1000,
          link: DuaLink.adhkar(
            adhkarReference: 'سيد الاستغفار',
            adhkarSource: 'صحيح البخاري 6306',
          ),
        ),
      ];
      final decoded = DuaJournalStore.decode(DuaJournalStore.encode(entries));
      expect(decoded.length, 2);
      expect(decoded.first.id, 'a'); // الأحدث أولًا
      expect(decoded.first.answered, isTrue);
      expect(decoded.first.link!.surah, 2);
      expect(decoded.last.link!.adhkarSource, 'صحيح البخاري 6306');
    });

    test('مشوّه يُتخطى وحده وذكر بلا إسناد لا يُربط', () {
      final decoded = DuaJournalStore.decode(
        '[{"i":"x","t":"دعاء","c":5,"l":{"k":"d","r":"ذكر","src":""}},'
        '{"i":"","t":"فارغ","c":5},{"t":"بلا معرّف","c":5},"زبالة"]',
      );
      expect(decoded.length, 1);
      expect(decoded.single.link, isNull);
      expect(DuaJournalStore.decode('ليس json'), isEmpty);
      expect(DuaJournalStore.decode(null), isEmpty);
    });
  });

  group('خطة التذكير اللطيف', () {
    test('مطفأ أو دفتر مستجاب كله = لا تذكير، وما فات لا يُجدوَل', () {
      final now = DateTime(2026, 12, 14, 22, 0);
      expect(
        duaReminderPlan(remindMinutes: null, hasOpenEntries: true, now: now),
        isEmpty,
      );
      expect(
        duaReminderPlan(
            remindMinutes: 21 * 60, hasOpenEntries: false, now: now),
        isEmpty,
      );
      final plan = duaReminderPlan(
        remindMinutes: 21 * 60,
        hasOpenEntries: true,
        now: now,
        daysAhead: 3,
      );
      expect(plan, [DateTime(2026, 12, 15, 21), DateTime(2026, 12, 16, 21)]);
    });
  });

  group('قرار النسخة الاحتياطية: حساسة اختيارية مشفّرة فقط', () {
    test('مستبعد افتراضيًا ومن العادية ولو وافق، ويدخل المشفّرة بموافقة',
        () async {
      expect(isBackupSecretKey(DuaJournalStore.prefsKey), isTrue);
      expect(isBackupSecretKey(DuaJournalStore.backupOptInKey), isTrue);
      expect(isBackupSecretKey(DuaJournalStore.lockEnabledKey), isTrue);

      SharedPreferences.setMockInitialValues({
        DuaJournalStore.prefsKey: '[{"i":"a","t":"سرّي","c":5}]',
      });
      var prefs = await SharedPreferences.getInstance();
      expect(backupSnapshotPrefs(prefs, includeSensitiveOptIn: true),
          isNot(contains(DuaJournalStore.prefsKey)));

      SharedPreferences.setMockInitialValues({
        DuaJournalStore.prefsKey: '[{"i":"a","t":"سرّي","c":5}]',
        DuaJournalStore.backupOptInKey: true,
        DuaJournalStore.lockEnabledKey: true,
      });
      prefs = await SharedPreferences.getInstance();
      // نسخة عادية: لا يخرج ولو وافق صاحبه.
      expect(backupSnapshotPrefs(prefs),
          isNot(contains(DuaJournalStore.prefsKey)));
      // نسخة مشفّرة + موافقة: يدخل، ومفتاحا الموافقة والقفل لا يسافران.
      final encrypted = backupSnapshotPrefs(prefs, includeSensitiveOptIn: true);
      expect(encrypted[DuaJournalStore.prefsKey], contains('سرّي'));
      expect(encrypted, isNot(contains(DuaJournalStore.backupOptInKey)));
      expect(encrypted, isNot(contains(DuaJournalStore.lockEnabledKey)));
    });

    test('الاستيراد العادي يرفضها والمشفّر يقبلها بلا مفتاح موافقة', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await restoreBackupPrefs(prefs, {
        DuaJournalStore.prefsKey: '[{"i":"a","t":"مزروع","c":5}]',
        DuaJournalStore.backupOptInKey: true,
      });
      expect(prefs.getString(DuaJournalStore.prefsKey), isNull);
      expect(prefs.getBool(DuaJournalStore.backupOptInKey), isNull);

      await restoreBackupPrefs(
        prefs,
        {DuaJournalStore.prefsKey: '[{"i":"a","t":"مشفر","c":5}]'},
        allowSensitive: true,
      );
      expect(prefs.getString(DuaJournalStore.prefsKey), contains('مشفر'));
      // الموافقة لا تُسترجع: نسخ هذا الجهاز القادمة مستبعدة حتى قرار جديد.
      expect(prefs.getBool(DuaJournalStore.backupOptInKey), isNull);
    });
  });

  group('اكتشاف وبحث', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('dua_journal');
      expect(tool, isNotNull);
      expect(tool!.matches('دفتر دعائي'), isTrue);
      expect(tool.matches('استجيب'), isTrue);
      expect(tool.matches('dua journal'), isTrue);
    });
  });

  group('شاشة بلغتين وقفل', () {
    Future<void> pump(
      WidgetTester tester,
      Locale locale, {
      Map<String, Object> values = const {},
      Future<bool> Function()? auth,
    }) async {
      SharedPreferences.setMockInitialValues(values);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // تقليل الحركة: الثعلب يتحرك بتكرار لا نهائي فلا يستقر pumpAndSettle.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: DuaJournalScreen(authenticateOverride: auth),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('عربي: إضافة دعاء ووسمه مستجابًا', (tester) async {
      await pump(tester, const Locale('ar'));
      expect(find.text('دفتر دعائي'), findsWidgets);
      await tester.tap(find.text('دعاء جديد').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'يا رب اشفِ أمي');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(find.text('يا رب اشفِ أمي'), findsOneWidget);
      expect(find.text('دعاؤك'), findsOneWidget);
      await tester.tap(find.text('وسم «استُجيب»'));
      await tester.pumpAndSettle();
      expect(find.text('استُجيب'), findsWidgets);
      final entries = await DuaJournalStore.load();
      expect(entries.single.answered, isTrue);
    });

    testWidgets('إنجليزي: عناوين موطّنة وصدق القفل', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.text('Dua Journal'), findsWidgets);
      await tester.scrollUntilVisible(
        find.textContaining('not encryption'),
        200,
      );
      expect(find.textContaining('not encryption'), findsWidgets);
    });

    testWidgets('القفل يمنع العرض حتى تنجح المصادقة', (tester) async {
      var ok = false;
      await pump(
        tester,
        const Locale('ar'),
        values: {
          DuaJournalStore.lockEnabledKey: true,
          DuaJournalStore.prefsKey: '[{"i":"a","t":"دعاء خفي","c":5}]',
        },
        auth: () async => ok,
      );
      expect(find.text('دفترك مقفل'), findsOneWidget);
      expect(find.text('دعاء خفي'), findsNothing);
      await tester.tap(find.text('فتح الدفتر'));
      await tester.pumpAndSettle();
      expect(find.text('دعاء خفي'), findsNothing);
      ok = true;
      await tester.tap(find.text('فتح الدفتر'));
      await tester.pumpAndSettle();
      expect(find.text('دعاء خفي'), findsOneWidget);
    });
  });
}
