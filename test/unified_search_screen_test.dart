// شاشة بحث رفيق: بطاقات الأقسام السبعة، النتائج المجمّعة بتصنيفات
// رفيق الثلاثة، وحالة مفيش نتائج — بلا ملاحظات ولا أدوات ولا إعدادات.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/search/unified_search_feeds.dart';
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

  Future<void> type(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('الشاشة بتفتح ببحث رفيق وبطاقات أقسامه السبعة', (tester) async {
    await open(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(l10n.searchHint), findsOneWidget);
    expect(find.text(l10n.rafiqBannerSearch), findsOneWidget);
    // كل قسم حقيقي له بطاقة باسمه — لا بطاقة فارغة ولا بوابة تصنيف.
    for (final doc in rafiqSectionSearchDocs(l10n)) {
      expect(find.text(doc.title), findsOneWidget, reason: doc.id);
    }
    expect(find.text('الملاحظات'), findsNothing);
    expect(find.text('الأدوات والأقسام'), findsNothing);
    expect(find.text('البحث الشامل'), findsNothing);
    // الإذاعة والصدقة محذوفتان: لا بطاقة لهما في شاشة الدخول.
    expect(find.text('إذاعة القرآن الكريم'), findsNothing);
    expect(find.text('صدقة جارية'), findsNothing);
    await unmountScreen(tester);
  });

  testWidgets('الكتابة بتجيب قسم رفيق تحت تصنيفه', (tester) async {
    await open(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await type(tester, 'القبلة');
    expect(find.text(l10n.onboardingFeatureRafiqTitle), findsOneWidget);
    expect(find.text(l10n.rafiqHomeTileQibla), findsWidgets);
    expect(find.text('الملاحظات'), findsNothing);
    expect(find.text('الأدوات والأقسام'), findsNothing);
    await unmountScreen(tester);
  });

  testWidgets('كلمة الإعدادات لا تجيب قسمًا ولا أداة', (tester) async {
    await open(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await type(tester, 'الإعدادات');
    // قد تطابق آية/ذكرًا جزئيًا، لكن لا تصنيف أقسام ولا أدوات أبدًا.
    expect(find.text(l10n.onboardingFeatureRafiqTitle), findsNothing);
    expect(find.text('الأدوات والأقسام'), findsNothing);
    expect(find.text('الملاحظات'), findsNothing);
    await unmountScreen(tester);
  });

  testWidgets('استعلام بلا نتيجة بيظهر حالة «مفيش نتائج»', (tester) async {
    await open(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await type(tester, 'زبرجدقمر');
    expect(find.text(l10n.searchEmptyTitle), findsOneWidget);
    await unmountScreen(tester);
  });
}
