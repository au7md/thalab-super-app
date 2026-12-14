import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/medications.dart';
import 'package:thalab_app/features/more/medications_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Medication med({
  String id = 'm1',
  MedicationRepeat repeat = MedicationRepeat.daily,
  Set<int> weekdays = const {},
  int intervalDays = 2,
  String start = '2026-12-14',
  bool active = true,
  List<int> times = const [8 * 60, 20 * 60],
  int createdAtMs = 0,
}) =>
    Medication(
      id: id,
      name: 'دواء تجريبي',
      timesMinutes: times,
      repeat: repeat,
      weekdays: weekdays,
      intervalDays: intervalDays,
      startDayKey: start,
      active: active,
      createdAtMs: createdAtMs == 0
          ? DateTime(2026, 12, 1).millisecondsSinceEpoch
          : createdAtMs,
    );

void main() {
  group('تكرار مرن', () {
    test('يومي وأيام محددة وكل عدة أيام والموقوف وقبل البدء', () {
      final monday = DateTime(2026, 12, 14); // اثنين
      expect(monday.weekday, DateTime.monday);
      expect(med().occursOn(monday), isTrue);
      expect(med(active: false).occursOn(monday), isFalse);
      expect(med().occursOn(DateTime(2026, 12, 13)), isFalse);
      final weekdays = med(
        repeat: MedicationRepeat.weekdays,
        weekdays: {DateTime.monday, DateTime.wednesday},
      );
      expect(weekdays.occursOn(monday), isTrue);
      expect(weekdays.occursOn(DateTime(2026, 12, 15)), isFalse);
      final interval = med(repeat: MedicationRepeat.interval, intervalDays: 3);
      expect(interval.occursOn(monday), isTrue);
      expect(interval.occursOn(DateTime(2026, 12, 15)), isFalse);
      expect(interval.occursOn(DateTime(2026, 12, 17)), isTrue);
    });

    test('ترميز وفك متسامح: مشوّه يُتخطى وحده', () {
      final decoded = MedicationsStore.decode(
        MedicationsStore.encode([med()]),
      );
      expect(decoded.single.timesMinutes, [480, 1200]);
      expect(
        MedicationsStore.decode(
          '[{"i":"x","n":"بلا مواعيد","t":[],"s":"2026-12-14","c":5},'
          '{"i":"y","n":"أيام فارغة","t":[60],"r":"weekdays","s":"2026-12-14","c":5}]',
        ),
        isEmpty,
      );
      expect(MedicationsStore.decode('زبالة'), isEmpty);
    });
  });

  group('التزام وخطة تذكير', () {
    test('الماضية فقط تُحسب والقادمة ليست فائتة', () {
      final now = DateTime(2026, 12, 14, 12, 0);
      final morning = dosesOn([med()], now).first;
      final log = MedicationLog.empty
          .withStatus(morning, DoseStatus.taken, now.millisecondsSinceEpoch);
      final summary = medicationAdherence([med()], log, now: now, days: 1);
      expect(summary.scheduled, 1);
      expect(summary.taken, 1);
      expect(summary.unconfirmed, 0);
    });

    test('تذكير في الوقت وتنبيه فوات بعد ساعة، والمؤكدة لا تُذكَّر', () {
      final now = DateTime(2026, 12, 14, 7, 0);
      final plan = medicationReminderPlan(
        [med()],
        MedicationLog.empty,
        now: now,
        daysAhead: 1,
      );
      expect(plan.length, 4);
      expect(plan[0].notifyAt, DateTime(2026, 12, 14, 8));
      expect(plan[0].missed, isFalse);
      expect(plan[1].notifyAt, DateTime(2026, 12, 14, 9));
      expect(plan[1].missed, isTrue);

      final morning = dosesOn([med()], now).first;
      final log = MedicationLog.empty
          .withStatus(morning, DoseStatus.skipped, now.millisecondsSinceEpoch);
      final after =
          medicationReminderPlan([med()], log, now: now, daysAhead: 1);
      expect(after.length, 2); // جرعة المساء فقط
      expect(after.first.notifyAt, DateTime(2026, 12, 14, 20));
    });

    test('سقف الخطة يحمي حد المنبهات والأقرب أولًا', () {
      final many = [
        for (var i = 0; i < 50; i++)
          med(id: 'm$i', times: const [60, 120, 180, 240, 300, 360]),
      ];
      final plan = medicationReminderPlan(
        many,
        MedicationLog.empty,
        now: DateTime(2026, 12, 14),
      );
      expect(plan.length, 240);
      expect(plan.first.notifyAt, DateTime(2026, 12, 14, 1));
    });
  });

  group('قرار النسخة الاحتياطية: صحية حساسة مشفّرة فقط بموافقة', () {
    test('مستبعدة افتراضيًا ومن العادية، وتدخل المشفّرة بموافقة', () async {
      expect(isBackupSecretKey(MedicationsStore.prefsKey), isTrue);
      expect(isBackupSecretKey(MedicationsStore.logPrefsKey), isTrue);
      expect(isBackupSecretKey(MedicationsStore.backupOptInKey), isTrue);

      SharedPreferences.setMockInitialValues({
        MedicationsStore.prefsKey: '[{"i":"m","n":"صحي"}]',
        MedicationsStore.logPrefsKey:
            '{"m|2026-12-14|480":{"s":"taken","a":5}}',
        MedicationsStore.backupOptInKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final plain = backupSnapshotPrefs(prefs);
      expect(plain, isNot(contains(MedicationsStore.prefsKey)));
      expect(plain, isNot(contains(MedicationsStore.logPrefsKey)));
      final encrypted = backupSnapshotPrefs(prefs, includeSensitiveOptIn: true);
      expect(encrypted, contains(MedicationsStore.prefsKey));
      expect(encrypted, contains(MedicationsStore.logPrefsKey));
      expect(encrypted, isNot(contains(MedicationsStore.backupOptInKey)));
    });

    test('بلا موافقة لا تدخل حتى المشفّرة، والعادية لا تزرعها', () async {
      SharedPreferences.setMockInitialValues({
        MedicationsStore.prefsKey: '[{"i":"m","n":"صحي"}]',
      });
      var prefs = await SharedPreferences.getInstance();
      expect(
        backupSnapshotPrefs(prefs, includeSensitiveOptIn: true),
        isNot(contains(MedicationsStore.prefsKey)),
      );

      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      await restoreBackupPrefs(prefs, {
        MedicationsStore.prefsKey: '[{"i":"m","n":"مزروع"}]',
      });
      expect(prefs.getString(MedicationsStore.prefsKey), isNull);
      await restoreBackupPrefs(
        prefs,
        {MedicationsStore.prefsKey: '[{"i":"m","n":"مشفر"}]'},
        allowSensitive: true,
      );
      expect(prefs.getString(MedicationsStore.prefsKey), contains('مشفر'));
      expect(prefs.getBool(MedicationsStore.backupOptInKey), isNull);
    });
  });

  group('اكتشاف وبحث', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('medications');
      expect(tool, isNotNull);
      expect(tool!.matches('أدويتي'), isTrue);
      expect(tool.matches('جرعة'), isTrue);
      expect(tool.matches('pill reminder'), isTrue);
    });
  });

  group('شاشة بلغتين', () {
    Future<void> pump(WidgetTester tester, Locale locale) async {
      final today = DateTime.now();
      final doseMed = Medication(
        id: 'm1',
        name: 'دواء الضغط',
        doseNote: 'بعد الأكل',
        timesMinutes: const [8 * 60],
        startDayKey: medicationDayKey(today),
        createdAtMs:
            DateTime(today.year, today.month, today.day).millisecondsSinceEpoch,
      );
      SharedPreferences.setMockInitialValues({
        MedicationsStore.prefsKey: MedicationsStore.encode([doseMed]),
      });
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
          home: const MedicationsScreen(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('عربي: جرعة اليوم وتأكيد أخذته وتنبيه لا نصيحة طبية',
        (tester) async {
      await pump(tester, const Locale('ar'));
      expect(find.text('أدويتي'), findsWidgets);
      expect(find.textContaining('لا يقترح جرعات'), findsOneWidget);
      expect(find.text('دواء الضغط'), findsWidgets);
      await tester.tap(find.text('أخذته'));
      await tester.pumpAndSettle();
      expect(find.text('أخذته ✓'), findsOneWidget);
      final log = await MedicationsStore.loadLog();
      final dose = dosesOn(await MedicationsStore.load(), DateTime.now()).first;
      expect(log.statusOf(dose), DoseStatus.taken);
    });

    testWidgets('إنجليزي: عناوين موطّنة', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.text('My Medications'), findsWidgets);
      expect(find.text("Today's doses"), findsOneWidget);
      expect(find.text('Taken'), findsOneWidget);
    });
  });
}
