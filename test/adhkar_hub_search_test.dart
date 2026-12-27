// R-15: بحث مركز الأذكار كان مطابقة خام بلا تطبيع عربي، فمن يكتب
// بلا تشكيل أو بهمزة مختلفة لا يجد الذكر، والضغط على النتيجة كان
// يفتح القسم من أوله لا الذكر نفسه.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('بحث بلا تشكيل وهمزات يجد الذكر ويفتحه في موضعه', (t) async {
    seedPreferences();
    await renderScreen(t, const AdhkarHubScreen());
    // نص الذكر مشكّل وبه إ: «حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ»
    // وهو ذكر الصباح رقم 8 (بعد أول ذكر لم يُتمّ، فالموضع يفرق).
    await t.enterText(find.byType(TextField), 'حسبي الله لا اله الا هو');
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('ما فيش نتيجة للبحث'), findsNothing);
    final result = find.textContaining('حَسْبِيَ').first;
    expect(result, findsOneWidget);
    await t.tap(result);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final reader = t.widget<AdhkarReaderScreen>(
      find.byType(AdhkarReaderScreen),
    );
    expect(reader.categoryKey, 'sabah');
    expect(reader.initialIndex, 8);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('بحث بتاء مربوطة مكتوبة هاء يجد الذكر', (t) async {
    seedPreferences();
    await renderScreen(t, const AdhkarHubScreen());
    // «الْعَافِيَةَ» في أذكار الصباح، والمستخدم يكتبها بالهاء.
    await t.enterText(find.byType(TextField), 'العفو والعافيه');
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('ما فيش نتيجة للبحث'), findsNothing);
    expect(find.textContaining('الْعَافِيَةَ'), findsWidgets);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('بحث تشكيل فقط لا يعرض كل الأذكار', (t) async {
    seedPreferences();
    await renderScreen(t, const AdhkarHubScreen());
    await t.enterText(find.byType(TextField), 'ًٌٍ');
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('ما فيش نتيجة للبحث'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
