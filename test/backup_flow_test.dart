// تدفق النسخ الاحتياطي المعتمد: رئيسية وإنشاء ومحتوى واستعادة،
// وقوة كلمة المرور وموعد التذكير الشهري.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/backup/backup_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({
    'last_backup_at_ms': DateTime(2026, 12, 25, 1, 10).millisecondsSinceEpoch,
    'last_backup_encrypted': true,
    'last_backup_size_kb': 42.0,
  });
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: ThalabTheme.lightTheme,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const BackupScreen(),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  test('قوة كلمة المرور تتدرج بالطول والتنوع', () {
    expect(backupPasswordStrength('short'), 0);
    expect(backupPasswordStrength('abcdefgh'), 1);
    expect(backupPasswordStrength('Abcdefgh12'), 2);
    expect(backupPasswordStrength('Abcdefgh12!x'), 3);
  });

  test('التذكير الشهري بعد 30 يومًا من آخر نسخة أو من الآن', () {
    final now = DateTime(2026, 12, 26, 12);
    expect(
      backupReminderNext(now, DateTime(2026, 12, 25, 1, 10)),
      DateTime(2027, 1, 24, 10),
    );
    expect(backupReminderNext(now, null), DateTime(2027, 1, 25, 10));
    // نسخة قديمة فات موعدها: غدًا 10 صباحًا، لا ترحيل شهر
    // كامل عند كل مزامنة متأخرة.
    expect(
      backupReminderNext(now, DateTime(2026, 1, 1)),
      DateTime(2026, 12, 27, 10),
    );
  });

  testWidgets('الرئيسية تعرض آخر نسخة وتتنقل للمحتوى والاستعادة', (t) async {
    await _pump(t);
    expect(find.text('بياناتك في أمان'), findsOneWidget);
    expect(find.textContaining('مشفّرة'), findsWidgets);
    expect(find.text('إنشاء نسخة جديدة'), findsOneWidget);
    expect(find.text('تذكير بالنسخ'), findsOneWidget);

    await t.tap(find.text('محتوى النسخة'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('جوه النسخة'), findsOneWidget);
    expect(find.text('برّه النسخة'), findsOneWidget);
    expect(find.text('خزنة الثعلب السرية'), findsWidgets);

    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('إنشاء نسخة جديدة'), findsOneWidget);

    await t.tap(find.text('استعادة نسخة').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('اختيار ملف النسخة'), findsOneWidget);
    expect(find.text('مش هنغيّر حاجة على طول'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
