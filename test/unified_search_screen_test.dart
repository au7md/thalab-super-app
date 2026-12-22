// شاشة البحث الشامل: الخانة، النتائج المجمّعة، «شوف الكل»، وحالة مفيش نتائج.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/search/unified_search_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> open(WidgetTester tester) async {
    await loadFonts();
    await renderScreen(tester, const UnifiedSearchScreen());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('الشاشة بتفتح بخانة بحث فاضية', (tester) async {
    await open(tester);
    expect(find.byType(TextField), findsOneWidget);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    expect(find.text(l10n.searchHint), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('الكتابة بتجيب نتائج أدوات', (tester) async {
    await open(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    // عنوان أداة حقيقي من السجل — مش نص مخترع.
    final toolTitle = MoreRegistry.all.first.titleFor(l10n);
    await tester.enterText(find.byType(TextField), toolTitle);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l10n.searchGroupTools), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('استعلام بلا نتيجة بيظهر حالة «مفيش نتائج»', (tester) async {
    await open(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await tester.enterText(find.byType(TextField), 'زبرجدقمر');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l10n.searchEmptyTitle), findsOneWidget);
    await unmountScreen(tester);
  });
}
