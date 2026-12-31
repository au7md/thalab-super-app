// رئيسية «المزيد» المتكاملة: زرّا وضع/إعدادات وملف وثلاثة
// أقسام وبطاقة حول التطبيق، بلا بحث وبلا سطر «يومك».
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Future<void> _pumpTall(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 6600);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(appFor(screen));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('المتكاملة: منبّه عريض وحده وحماية وتطبيقك وحول التطبيق', (
    tester,
  ) async {
    seedPreferences();
    await _pumpTall(tester, const MoreHubScreen());

    // زر الوضع فقط أعلى الصفحة، بلا ترس إعدادات وبلا بحث.
    expect(find.byKey(const ValueKey('more-shortcut-settings')), findsNothing);
    expect(find.byKey(const ValueKey('more-shortcut-share')), findsNothing);
    expect(find.byKey(const ValueKey('more-shortcut-theme')), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('المزيد'), findsOneWidget);
    // بلا AppBar تقليدي.
    expect(find.byType(AppBar), findsNothing);

    // هوية وجيب — وصدقة جارية نُقلت لرفيق فلا بطاقة ولا اسم
    // لها في المزيد، وركن الطلاب وواحة التركيز حُذفتا نهائيًا.
    expect(find.byKey(const ValueKey('more-identity')), findsOneWidget);
    expect(find.byKey(const ValueKey('more-sadaqah-card')), findsNothing);
    expect(find.text('صدقة جارية'), findsNothing);
    expect(find.text('ركن الطلاب'), findsNothing);
    expect(find.text('واحة التركيز'), findsNothing);
    expect(find.text('خزنة الثعلب السرية'), findsOneWidget);

    // ثلاثة أقسام التصميم فقط.
    expect(find.text('أدواتك اليومية'), findsOneWidget);
    expect(find.text('حمايتك'), findsOneWidget);
    expect(find.text('تطبيقك'), findsOneWidget);
    expect(find.text('صندوق الأدوات'), findsNothing);
    for (final id in ['alarm', 'vault', 'appearance', 'backup', 'developer']) {
      expect(find.byKey(ValueKey('more-tool-$id')), findsOneWidget, reason: id);
    }
    expect(find.byKey(const ValueKey('more-tool-share')), findsNothing);
    expect(find.byKey(const ValueKey('more-tool-notes')), findsNothing);
    expect(find.text('دفتر الثعلب'), findsNothing);
    expect(find.byKey(const ValueKey('more-tool-text')), findsNothing);
    expect(find.text('محلل النصوص'), findsNothing);
    double y(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('more-tool-$id'))).dy;
    // الترتيب: منبّه عريض وحده، خزنة عريضة، المظهر واللغة
    // في تطبيقك، ثم النسخ وحول التطبيق. الدفتر محذوف نهائيًا
    // والمشاركة داخل حول التطبيق.
    expect(y('vault'), greaterThan(y('alarm')));
    expect(y('appearance'), greaterThan(y('vault')));
    expect(y('backup'), greaterThan(y('appearance')));
    expect(find.byKey(const ValueKey('more-about-card')), findsOneWidget);
    expect(find.text('حول التطبيق'), findsOneWidget);
    expect(find.byKey(const ValueKey('more-about-share')), findsOneWidget);
    expect(find.byKey(const ValueKey('more-about-report')), findsOneWidget);
    expect(find.text('المطوّر'), findsOneWidget);
    expect(find.text('شارك'), findsOneWidget);
    expect(find.text('بلّغ'), findsOneWidget);

    // لا عنوان فاصل للملاحظات/المشاركة، ولا محذوفات، ولا تكرار
    // ملف/إعدادات أسفل الصفحة (نصوصهما ليست عناصر قائمة).
    expect(find.text('ملاحظات ومشاركة'), findsNothing);
    expect(find.text('حاسبة النسبة المئوية'), findsNothing);
    expect(find.text('فرق التواريخ'), findsNothing);
    expect(find.text('الإعدادات'), findsNothing);
    expect(find.text('الملف الشخصي'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('اختصار الشمس/القمر يبدّل الثيم فعليًا ويعكس الحالة', (
    tester,
  ) async {
    seedPreferences();
    await ThemeController.instance.setTheme(ThemeMode.light);
    await _pumpTall(tester, const MoreHubScreen());
    expect(find.byIcon(Icons.dark_mode_rounded), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('more-shortcut-theme')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ThemeController.instance.mode.value, ThemeMode.dark);
    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);

    await ThemeController.instance.setTheme(ThemeMode.light);
    await unmountScreen(tester);
  });

  group('صدقة جارية الموحّدة: منطق الاستمرارية وفكرة اليوم', () {
    final today = DateTime(2026, 12, 17);

    test('إتمام اليوم بعد أمس يزيد، وبعد انقطاع يبدأ من واحد', () {
      expect(
        sadaqahNextStreak(
          storedStreak: 4,
          lastDoneDate: '2026-12-16',
          now: today,
        ),
        5,
      );
      expect(
        sadaqahNextStreak(
          storedStreak: 4,
          lastDoneDate: '2026-12-14',
          now: today,
        ),
        1,
      );
    });

    test('السلسلة الفعلية تسقط بعد فوات يوم', () {
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 4,
          lastDoneDate: '2026-12-16',
          now: today,
        ),
        4,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 4,
          lastDoneDate: '2026-12-15',
          now: today,
        ),
        0,
      );
      expect(
        sadaqahEffectiveStreak(storedStreak: 4, lastDoneDate: null, now: today),
        0,
      );
    });

    test('فكرة اليوم تدور ولا تتكرر يومين متتاليين', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final ideas = sadaqahIdeas(ar);
      expect(ideas.length, sadaqahIdeaCount);
      expect(ideas.toSet().length, ideas.length);
      expect(
        sadaqahIdeaOfDay(ar, today),
        isNot(sadaqahIdeaOfDay(ar, DateTime(2026, 12, 18))),
      );
    });
  });

  testWidgets('شاشة الصدقة الموحّدة: تسجيل اليوم يحفظ بالمفاتيح الموحّدة', (
    tester,
  ) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    SharedPreferences.setMockInitialValues(<String, Object>{
      SadaqahPrefs.lastDoneDate: sadaqahDayKey(yesterday),
      SadaqahPrefs.streakDays: 2,
      SadaqahPrefs.totalDays: 7,
    });
    await renderScreen(tester, const SadaqahScreen());
    expect(find.text('فعلت خيرًا اليوم'), findsOneWidget);
    expect(find.text('2 يوم متتالٍ'), findsOneWidget);
    expect(find.text('إجمالي أيام الإتمام: 7'), findsOneWidget);

    await tester.ensureVisible(find.text('فعلت خيرًا اليوم'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('فعلت خيرًا اليوم'));
    await tester.pump(const Duration(milliseconds: 300));
    // البطاقة تقصر بعد الإتمام باختفاء البديلين، فيُمرَّر
    // لزر التراجع قبل التأكد منه.
    await tester.scrollUntilVisible(
      find.text('أتممت عمل اليوم ✓ — اضغط للتراجع'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أتممت عمل اليوم ✓ — اضغط للتراجع'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('3 يوم متتالٍ'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3 يوم متتالٍ'), findsOneWidget);
    expect(find.text('إجمالي أيام الإتمام: 8'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(SadaqahPrefs.lastDoneDate),
      sadaqahDayKey(DateTime.now()),
    );
    expect(prefs.getInt(SadaqahPrefs.streakDays), 3);
    expect(prefs.getInt(SadaqahPrefs.totalDays), 8);
    // لا أثر لمفاتيح النسخة البديلة المحذوفة.
    expect(prefs.getInt('sadaqah_streak'), isNull);
    expect(prefs.getInt('sadaqah_total'), isNull);
    expect(prefs.getString('sadaqah_last_done_date'), isNull);
    await unmountScreen(tester);
  });

  test(
    'مفاتيح الصدقة الموحّدة تسافر محصورة، والبديلة والدفتر محجوبان',
    () async {
      for (final key in [
        SadaqahPrefs.intention,
        SadaqahPrefs.streakDays,
        SadaqahPrefs.totalDays,
        SadaqahPrefs.lastDoneDate,
        SadaqahPrefs.reminderEnabled,
        SadaqahPrefs.reminderHour,
        SadaqahPrefs.reminderMinute,
        SadaqahPrefs.doneLog,
      ]) {
        expect(isBackupAllowedKey(key), isTrue, reason: key);
      }
      // مفاتيح النسخة البديلة المحذوفة لا تسافر ولا تُستورد.
      for (final key in [
        'sadaqah_streak',
        'sadaqah_total',
        'sadaqah_last_done_date',
        'sadaqah_reminder_enabled',
        'sadaqah_reminder_hour',
        'sadaqah_reminder_min',
        'sadaqah_dua_count',
        // دفتر الملاحظات محذوف نهائيًا: مفتاحه لا يُستعاد.
        'more_quick_notes_v1',
      ]) {
        expect(isBackupAllowedKey(key), isFalse, reason: key);
      }
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs(<String, dynamic>{
          SadaqahPrefs.reminderHour: 25,
          SadaqahPrefs.reminderMinute: 90,
          SadaqahPrefs.streakDays: -3,
          SadaqahPrefs.totalDays: 999999999,
          'sadaqah_streak': 50,
        }),
      );
      expect(prefs.getInt(SadaqahPrefs.reminderHour), 23);
      expect(prefs.getInt(SadaqahPrefs.reminderMinute), 59);
      expect(prefs.getInt(SadaqahPrefs.streakDays), 0);
      expect(prefs.getInt(SadaqahPrefs.totalDays), 10000000);
      expect(prefs.getInt('sadaqah_streak'), isNull);
    },
  );
}
