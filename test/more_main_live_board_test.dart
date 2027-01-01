// رئيسية «المزيد» المتكاملة: زرّا وضع/إعدادات وملف وثلاثة
// أقسام وبطاقة حول التطبيق، بلا بحث وبلا سطر «يومك».
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';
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

    // هوية وجيب — وصدقة جارية محذوفة نهائيًا فلا بطاقة ولا اسم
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

  test('مفاتيح الصدقة المحذوفة والبديلة والدفتر محجوبون من النسخة', () async {
    for (final key in [
      'more_sadaqah_intention',
      'more_sadaqah_streak_days',
      'more_sadaqah_total_days',
      'more_sadaqah_last_done_date',
      'more_sadaqah_reminder_enabled',
      'more_sadaqah_reminder_hour',
      'more_sadaqah_reminder_minute',
      'more_sadaqah_done_log',
      'more_sadaqah_selected_idea',
      'more_sadaqah_selected_day',
      // مفاتيح النسخة البديلة المحذوفة لا تسافر ولا تُستورد.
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
    // استعادة نسخة عتيقة تحمل مفاتيح الصدقة لا تزرع شيئًا منها.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await applyPlannedPrefs(
      prefs,
      planRestoreBackupPrefs(<String, dynamic>{
        'more_sadaqah_reminder_hour': 25,
        'more_sadaqah_reminder_minute': 90,
        'more_sadaqah_streak_days': -3,
        'more_sadaqah_total_days': 999999999,
        'more_sadaqah_intention': 'نية قديمة',
        'sadaqah_streak': 50,
      }),
    );
    expect(prefs.getInt('more_sadaqah_reminder_hour'), isNull);
    expect(prefs.getInt('more_sadaqah_reminder_minute'), isNull);
    expect(prefs.getInt('more_sadaqah_streak_days'), isNull);
    expect(prefs.getInt('more_sadaqah_total_days'), isNull);
    expect(prefs.getString('more_sadaqah_intention'), isNull);
    expect(prefs.getInt('sadaqah_streak'), isNull);
  });

  // منقولة من ملف اختبار الصدقة المحذوف: سجل المزيد باقٍ.
  group('سجل المزيد', () {
    test('الدفتر والنسبة وفرق التواريخ والصدقة محذوفون من السجل', () {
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
}
