// حول التطبيق المعتمد: بطل وصفوف مجمّعة، مشاركة برمز QR
// حقيقي لرابط التحميل، وتحديث وخصوصية بفحص تلقائي شهري.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/update_checker.dart';
import 'package:thalab_app/features/more/about_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  test('الفحص التلقائي شهري بقرار أحمد', () {
    expect(UpdateChecker.checkInterval, const Duration(days: 30));
  });

  testWidgets('حول التطبيق: بطل وكل الصفوف', (t) async {
    seedPreferences();
    await renderScreen(t, const AboutAppScreen());
    expect(find.text('حول التطبيق'), findsWidgets);
    expect(find.textContaining('الإصدار'), findsOneWidget);
    for (final key in const [
      'about-developer',
      'about-share',
      'about-sources',
      'about-licenses',
      'about-report',
      'about-error-log',
      'about-update',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(find.textContaining('مرة كل شهر'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('شارك التطبيق: QR ومشاركة ونسخ', (t) async {
    seedPreferences();
    await renderScreen(t, const ShareAppScreen());
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text('au7md.github.io/thalab'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-app-now')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-app-copy')), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('التحديث والخصوصية: حالة صادقة ومفتاح شهري', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'update_check_enabled_v1': true,
      'update_last_check_v1': '${DateTime.now().millisecondsSinceEpoch}',
      'update_latest_v1': '1.2.0',
    });
    await renderScreen(t, const UpdatePrivacyScreen());
    expect(find.textContaining('أحدث نسخة'), findsOneWidget);
    expect(find.byKey(const ValueKey('update-check-now')), findsOneWidget);
    final toggle = t.widget<Switch>(
      find.descendant(
        of: find.byKey(const ValueKey('update-auto-switch')),
        matching: find.byType(Switch),
      ),
    );
    expect(toggle.value, isTrue);
    expect(find.textContaining('مرة كل شهر'), findsOneWidget);
    expect(find.byKey(const ValueKey('about-privacy-policy')), findsOneWidget);
    await unmountScreen(t);
  });
}
