// توثيق مصادر الأذكار (التخريج): كل ذكر له حالة مصدر صريحة،
// والموثّق فقط يحمل عزوًا (كتاب + رقم أو سورة/آية)، وغير الموثّق
// يُعرض صراحة «لم يُوثق مصدره بعد» بلا أي رقم مختلق.
import 'dart:ui' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  test('كل ذكر في المستودع له حالة مصدر صريحة ومتسقة', () {
    final all = AdhkarRepository.allAdhkar;
    expect(all.length, 96);
    for (final d in all) {
      expect(d.sourceStatus, isNot(DhikrSourceStatus.notApplicable),
          reason: d.text);
      if (d.sourceStatus == DhikrSourceStatus.verified) {
        expect(d.source, isNotEmpty, reason: d.text);
        // عزو موثّق = رقم حديث/حصن أو موضع قرآني، لا اسم كتاب مجرد.
        expect(d.source, matches(RegExp(r'\d')), reason: d.source);
      } else {
        expect(d.source, isEmpty,
            reason: 'غير الموثّق لا يحمل عزوًا: ${d.text}');
      }
    }
    expect(AdhkarRepository.verifiedSourceCount, 49);
    expect(AdhkarRepository.unverifiedSourceCount, 47);
    expect(
      AdhkarRepository.verifiedSourceCount +
          AdhkarRepository.unverifiedSourceCount,
      all.length,
    );
  });

  test('أمثلة موثّقة بأرقامها كما رُوجعت', () {
    expect(AdhkarRepository.morningAdhkar[2].source, 'صحيح مسلم 2723');
    expect(AdhkarRepository.morningAdhkar[4].source, 'صحيح البخاري 6306');
    expect(AdhkarRepository.afterPrayerAdhkar[0].source, 'صحيح مسلم 591');
    expect(AdhkarRepository.hisnAlMuslimAdhkar[3].source,
        'صحيح البخاري 142؛ صحيح مسلم 375');
    expect(unverifiedDhikrSourceLabelAr, 'لم يُوثق مصدره بعد');
    expect(AdhkarRepository.hisnAlMuslimAttributionAr,
        contains('سعيد بن علي بن وهف القحطاني'));
    expect(AdhkarRepository.hisnAlMuslimAttributionAr,
        contains('ليست الكتاب كاملًا'));
  });

  test('الأسماء الحسنى بلا حالة تخريج (ليست أذكارًا مروية)', () {
    final names = adhkarCategories().firstWhere((c) => c.key == 'asma').items;
    expect(names.length, 99);
    expect(
      names.every((d) => d.sourceStatus == DhikrSourceStatus.notApplicable),
      isTrue,
    );
  });

  testWidgets('القارئ يعرض مصدر الذكر الموثّق برقمه', (t) async {
    seedPreferences();
    await renderScreen(
      t,
      AdhkarReaderScreen(
        title: 'أذكار الصباح',
        categoryKey: 'sabah',
        items: [AdhkarRepository.morningAdhkar[2]],
        accent: const Color(0xFFD97706),
      ),
    );
    expect(find.text('المصدر: صحيح مسلم 2723'), findsOneWidget);
    expect(find.bySemanticsLabel('المصدر: صحيح مسلم 2723'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('القارئ يصرّح بغير الموثّق ولا يختلق عزوًا', (t) async {
    seedPreferences();
    final item = AdhkarRepository.morningAdhkar
        .firstWhere((d) => d.sourceStatus == DhikrSourceStatus.unverified);
    await renderScreen(
      t,
      AdhkarReaderScreen(
        title: 'أذكار الصباح',
        categoryKey: 'sabah',
        items: [item],
        accent: const Color(0xFFD97706),
      ),
    );
    expect(find.text('المصدر: لم يُوثق مصدره بعد'), findsOneWidget);
    expect(find.bySemanticsLabel('المصدر: لم يُوثق مصدره بعد'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('قسم الحصن يعرض عزو المختارات لمؤلفها', (t) async {
    seedPreferences();
    await renderScreen(
      t,
      AdhkarReaderScreen(
        title: 'مختارات من حصن المسلم',
        categoryKey: 'hisn',
        items: AdhkarRepository.hisnAlMuslimAdhkar,
        accent: const Color(0xFFB45309),
      ),
    );
    expect(
      find.text(AdhkarRepository.hisnAlMuslimAttributionAr),
      findsOneWidget,
    );
    await unmountScreen(t);
  });
}
