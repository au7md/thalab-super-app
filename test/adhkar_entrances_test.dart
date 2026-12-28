// توحيد مداخل الأذكار: كل مدخل (مسار عام/المزيد/العادات) يصل
// لمركز الأذكار الواحد، والمفضلة المحفوظة
// بمفتاح الشاشة القديمة تظهر قسمًا في المركز.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/core/app_routes.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  test('المسار العام للأذكار يبني مركز الأذكار الموحّد', () {
    expect(AppRoutes.build(AppRoute.adhkar), isA<AdhkarHubScreen>());
  });

  test('المفضلة تُبنى من مفتاح الشاشة القديمة وبترتيبها', () {
    final morning = AdhkarRepository.morningAdhkar.first;
    // ذكر مسائي مختلف النص عن الصباحي: المشترك بين الأقسام يظهر
    // مرة واحدة في المفضلة (إزالة تكرار المراجعة النهائية).
    final evening = AdhkarRepository.eveningAdhkar.firstWhere(
      (e) => !AdhkarRepository.morningAdhkar.any((m) => m.text == e.text),
    );
    final items = favoriteAdhkarItems({
      evening.text.hashCode.toString(),
      morning.text.hashCode.toString(),
      'hash-غير-موجود',
    });
    expect(items, containsAll([morning, evening]));
    expect(items.first, morning); // ترتيب الشاشة القديمة لا ترتيب الحفظ
    final cats = adhkarCategories(favoriteItems: items);
    expect(cats.last.key, 'favorites');
    expect(cats.last.items, items);
    // بلا مفضلة لا يظهر قسمها حتى لا تتكرر النتائج.
    expect(adhkarCategories().map((c) => c.key), isNot(contains('favorites')));
  });

  testWidgets('فتح قسم بعينه داخل المركز والرجوع يعود للمركز', (t) async {
    seedPreferences();
    await renderScreen(t, const AdhkarHubScreen(initialCategoryKey: 'sabah'));
    expect(find.byType(AdhkarReaderScreen), findsOneWidget);
    expect(find.text('مختارات من حصن المسلم'), findsNothing);
    expect(t.takeException(), isNull);
    await t.tap(find.byType(BackButton).first);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(AdhkarReaderScreen), findsNothing);
    expect(find.byType(AdhkarHubScreen), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('مفتاح قسم غير معروف يبقى في المركز', (t) async {
    seedPreferences();
    await renderScreen(
      t,
      const AdhkarHubScreen(initialCategoryKey: 'غير-موجود'),
    );
    expect(find.byType(AdhkarHubScreen), findsOneWidget);
    expect(find.byType(AdhkarReaderScreen), findsNothing);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('قلب القارئ يحفظ بالمفتاح الثابت في قائمة المفضلة نفسها', (
    t,
  ) async {
    seedPreferences();
    final item = AdhkarRepository.morningAdhkar.first;
    await renderScreen(
      t,
      AdhkarReaderScreen(
        title: 'أذكار الصباح',
        categoryKey: 'sabah',
        items: AdhkarRepository.morningAdhkar,
        accent: const Color(0xFFD97706),
      ),
    );
    await t.tap(find.byTooltip('إضافة للمفضلة'));
    await t.pump(const Duration(milliseconds: 200));
    final prefs = await SharedPreferences.getInstance();
    // القائمة نفسها (`adhkar_favorites`) حتى لا تضيع مفضلة قديمة،
    // لكن العنصر الجديد بالمفتاح الثابت لا hashCode؛ والقديم يُقرأ
    // ويُرحَّل (مغطى في اختبارات الهجرة).
    expect(
      prefs.getStringList('adhkar_favorites'),
      contains(AdhkarProgress.stableDhikrKey(item.text)),
    );
    expect(
      prefs.getStringList('adhkar_favorites'),
      isNot(contains(item.text.hashCode.toString())),
    );
    expect(find.byTooltip('إزالة من المفضلة'), findsOneWidget);
    await unmountScreen(t);
  });
}
