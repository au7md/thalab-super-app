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
    expect(all.length, 118); // 72 أصلية + 46 أذكار متنوعة موثقة
    for (final d in all) {
      expect(
        d.sourceStatus,
        isNot(DhikrSourceStatus.notApplicable),
        reason: d.text,
      );
      if (d.sourceStatus == DhikrSourceStatus.verified) {
        expect(d.source, isNotEmpty, reason: d.text);
        // عزو موثّق = رقم حديث/حصن أو موضع قرآني، لا اسم كتاب مجرد.
        expect(d.source, matches(RegExp(r'\d')), reason: d.source);
      } else {
        expect(
          d.source,
          isEmpty,
          reason: 'غير الموثّق لا يحمل عزوًا: ${d.text}',
        );
        // R-10: العزو المعروض في reference (رواه/متفق عليه/صححه)
        // لا يجوز إلا بمصدر موثّق برقمه؛ القارئ يطبع reference بلا شرط.
        expect(
          d.reference,
          isNot(matches(RegExp(r'رواه|متفق عليه|صححه|أخرجه'))),
          reason: 'عزو بلا مصدر موثّق: ${d.reference} — ${d.text}',
        );
      }
    }
    expect(AdhkarRepository.verifiedSourceCount, 116);
    expect(AdhkarRepository.unverifiedSourceCount, 2);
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
    // أذكار الاستيقاظ الأربعة كلها موثّقة بمصدرها ورقمه.
    expect(
      AdhkarRepository.wakingUpAdhkar.every((d) => d.hasVerifiedSource),
      isTrue,
    );
    expect(AdhkarRepository.wakingUpAdhkar[1].source, 'صحيح البخاري 1154');
    expect(AdhkarRepository.wakingUpAdhkar[2].source, 'جامع الترمذي 3401');
  });

  test('R-10: عزو الصلاة عشرًا حُذف وبقي النص بلا مصدر مختلق', () {
    final salawat = AdhkarRepository.allAdhkar.where(
      (d) => d.text.contains('صَلِّ وَسَلِّمْ وَبَارِكْ'),
    );
    expect(salawat.length, 2); // صباحًا ومساءً
    for (final d in salawat) {
      expect(d.reference, isEmpty);
      expect(d.source, isEmpty);
      expect(d.sourceStatus, DhikrSourceStatus.unverified);
    }
    // تصحيح عزو «عالم الغيب… وأن أقترف»: أبو داود وحده لا الترمذي.
    final alim = AdhkarRepository.morningAdhkar.firstWhere(
      (d) => d.text.contains('عَالِمَ الْغَيْبِ'),
    );
    expect(alim.reference, 'رواه أبو داود');
    expect(alim.source, contains('5083'));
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
    expect(find.text('المصدر:'), findsOneWidget);
    expect(find.text('صحيح مسلم 2723'), findsOneWidget);
    expect(find.bySemanticsLabel('المصدر: صحيح مسلم 2723'), findsOneWidget);
    await unmountScreen(t);
  });

  testWidgets('القارئ يصرّح بغير الموثّق ولا يختلق عزوًا', (t) async {
    seedPreferences();
    final item = AdhkarRepository.morningAdhkar.firstWhere(
      (d) => d.sourceStatus == DhikrSourceStatus.unverified,
    );
    await renderScreen(
      t,
      AdhkarReaderScreen(
        title: 'أذكار الصباح',
        categoryKey: 'sabah',
        items: [item],
        accent: const Color(0xFFD97706),
      ),
    );
    expect(find.text('المصدر:'), findsOneWidget);
    expect(find.text('لم يُوثق مصدره بعد'), findsOneWidget);
    expect(find.bySemanticsLabel('المصدر: لم يُوثق مصدره بعد'), findsOneWidget);
    expect(find.textContaining('رواه'), findsNothing);
    await unmountScreen(t);
  });
}
