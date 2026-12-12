// اختبارات دخان: كل شاشة أساسية تفتح وتترسم من غير استثناء.
// الهدف حماية من الانحدار السريع — مش اختبار تفاصيل.
//
// التشغيل: flutter test test/smoke_test.dart

import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/prayer_times_screen.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);
  setUp(seedPreferences);

  testWidgets('شاشة المصحف تفتح وتترسم', (t) async {
    await renderScreen(t, const QuranScreen());
    expect(find.byType(QuranScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('شاشة الأذكار تفتح وتترسم', (t) async {
    await renderScreen(t, const AdhkarHubScreen());
    expect(find.byType(AdhkarHubScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('شاشة مواقيت الصلاة تفتح وتترسم', (t) async {
    await renderScreen(t, const PrayerTimesScreen());
    expect(find.byType(PrayerTimesScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('شاشة المزيد تفتح وتترسم', (t) async {
    await renderScreen(t, const MoreHubScreen());
    expect(find.byType(MoreHubScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
