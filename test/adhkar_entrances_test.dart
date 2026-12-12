// توحيد مداخل الأذكار: كل مدخل قديم (مسار عام/المزيد/العادات، بلاطة
// الحصن، البانر الوقتي) يصل لمركز الأذكار الواحد، والمفضلة المحفوظة
// بمفتاح الشاشة القديمة تظهر قسمًا في المركز.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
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
    final hisn = AdhkarRepository.hisnAlMuslimAdhkar.first;
    final items = favoriteAdhkarItems({
      hisn.text.hashCode.toString(),
      morning.text.hashCode.toString(),
      'hash-غير-موجود',
    });
    expect(items, containsAll([morning, hisn]));
    expect(items.first, morning); // ترتيب الشاشة القديمة لا ترتيب الحفظ
    final cats = adhkarCategories(favoriteItems: items);
    expect(cats.last.key, 'favorites');
    expect(cats.last.items, items);
    // البحث الشامل بلا مفضلة حتى لا تتكرر النتائج.
    expect(adhkarCategories().map((c) => c.key), isNot(contains('favorites')));
  });

  testWidgets('مدخل الحصن يفتح قسمه داخل المركز والرجوع يعود للمركز', (
    t,
  ) async {
    seedPreferences();
    await renderScreen(t, const AdhkarHubScreen(initialCategoryKey: 'hisn'));
    expect(find.byType(AdhkarReaderScreen), findsOneWidget);
    expect(find.text('مختارات من حصن المسلم'), findsWidgets);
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

  testWidgets('قلب القارئ يحفظ في مفتاح المفضلة القديم نفسه', (t) async {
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
    expect(
      prefs.getStringList('adhkar_favorites'),
      contains(item.text.hashCode.toString()),
    );
    expect(find.byTooltip('إزالة من المفضلة'), findsOneWidget);
    await unmountScreen(t);
  });
}
