import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/arabic_text.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/search/global_search_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Widget _entryApp({Locale locale = const Locale('ar')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const Scaffold(body: Center(child: GlobalSearchEntryButton())),
  );
}

void main() {
  group('normalizeArabic', () {
    test('يتجاهل التشكيل والهمزات والتاء المربوطة', () {
      expect(normalizeArabic('سُورَةُ الْكَهْف'), 'سوره الكهف');
      expect(arabicContains('أذكار الصباح', 'اذكار'), isTrue);
      expect(arabicContains('مختارات من حصن المسلم', 'حصن'), isTrue);
      expect(arabicContains('الزكاة', 'صلاة'), isFalse);
    });
  });

  test('مصادر البحث الشامل موجودة: أدوات وأقسام أذكار', () {
    expect(MoreRegistry.all.length, greaterThan(4));
    expect(
      MoreRegistry.all.any((t) => t.matches('كلمات المرور')),
      isTrue,
    );
    expect(
      adhkarCategories().any((c) => arabicContains(
          c.titleFor(lookupAppLocalizations(const Locale('ar'))), 'حصن')),
      isTrue,
    );
  });

  group('مدخل البحث الشامل (رفيق)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('زر معلن بالتسمية العربية ويفتح البحث الشامل', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(_entryApp());
      await t.pump();

      expect(find.byTooltip('بحث شامل في التطبيق'), findsOneWidget);
      final node = t.getSemantics(find.bySemanticsLabel('بحث شامل في التطبيق'));
      expect(node.flagsCollection.isButton, isTrue);

      await t.tap(find.byType(GlobalSearchEntryButton));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));

      expect(find.byType(GlobalSearchScreen), findsOneWidget);
      expect(find.text('بحث شامل'), findsOneWidget);

      // البحث من هذا المدخل يصل لنتائج السور (روابط عميقة على نفس الملّاح).
      await t.enterText(find.byType(TextField), 'الكهف');
      await t.pump();
      expect(find.text('سورة الكهف'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('التسمية بالإنجليزية عند اختيارها', (t) async {
      await t.pumpWidget(_entryApp(locale: const Locale('en')));
      await t.pump();
      expect(find.byTooltip('Search the whole app'), findsOneWidget);
    });
  });
}
