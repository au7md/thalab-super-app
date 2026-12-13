// الشاشات الأساسية بمقياس خط النظام 1.3× و1.5×.
// أي نص بيتقطع أو Overflow يبان هنا قبل ما يشتكي منه مستخدم كبّر خط الموبايل.

import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/prayer_times_screen.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);
  setUp(seedPreferences);

  for (final scale in const [1.3, 1.5]) {
    final label = '${scale}x';

    testWidgets('المصحف عند خط $label', (t) async {
      await renderScreen(t, const QuranScreen(), textScale: scale);
      expect(find.byType(QuranScreen), findsOneWidget);
      _noError(t.takeException());
      await unmountScreen(t);
    });

    testWidgets('الأذكار عند خط $label', (t) async {
      await renderScreen(t, const AdhkarHubScreen(), textScale: scale);
      expect(find.byType(AdhkarHubScreen), findsOneWidget);
      _noError(t.takeException());
      await unmountScreen(t);
    });

    testWidgets('المواقيت عند خط $label', (t) async {
      await renderScreen(t, const PrayerTimesScreen(), textScale: scale);
      expect(find.byType(PrayerTimesScreen), findsOneWidget);
      _noError(t.takeException());
      await unmountScreen(t);
    });

    testWidgets('المزيد عند خط $label', (t) async {
      await renderScreen(t, const MoreHubScreen(), textScale: scale);
      expect(find.byType(MoreHubScreen), findsOneWidget);
      _noError(t.takeException());
      await unmountScreen(t);
    });
  }
}

/// يفشل الاختبار برسالة كاملة فيها الـ widget اللي سبّب الخطأ (مش رقم بس).
void _noError(Object? e) {
  if (e != null) throw Exception(e.toString());
}
