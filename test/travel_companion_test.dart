import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/travel_companion.dart';
import 'package:thalab_app/features/rafiq/travel_companion_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final cairo = TravelStop(label: 'القاهرة، مصر', lat: 30.04444, lng: 31.23571);
  final makkah =
      TravelStop(label: 'مكة المكرمة، السعودية', lat: 21.4225, lng: 39.8262);
  final madinah = TravelStop(
      label: 'المدينة المنورة، السعودية', lat: 24.4672, lng: 39.6111);

  group('محطات ورحلة', () {
    test('الإحداثيات مدوّرة دائمًا والمكرر لا يدخل', () {
      expect(cairo.lat, 30.044);
      expect(cairo.lng, 31.236);
      var trip = const TravelTrip(id: 't', name: 'عمرة');
      trip = trip.withStop(cairo).withStop(cairo);
      expect(trip.stops, hasLength(1));
    });

    test('حذف ونقل يحفظان المحطة النشطة نفسها', () {
      var trip = const TravelTrip(id: 't', name: 'رحلة')
          .withStop(cairo)
          .withStop(makkah)
          .withStop(madinah)
          .copyWith(activeStopIndex: 1);
      expect(trip.activeStop?.label, makkah.label);
      trip = trip.moveStop(madinah.id, -1);
      expect(trip.stops.map((s) => s.label),
          [cairo.label, madinah.label, makkah.label]);
      expect(trip.activeStop?.label, makkah.label);
      trip = trip.withoutStop(cairo.id);
      expect(trip.activeStop?.label, makkah.label);
      trip = trip.withoutStop(makkah.id);
      expect(trip.activeStop?.label, madinah.label);
    });

    test('قبلة مكة من القاهرة جنوب شرق تقريبًا، ومن مكة نفسها ثابتة', () {
      // اتجاه معروف جغرافيًا: القاهرة→مكة نحو 136°.
      expect(cairo.qiblaBearing, closeTo(136, 3));
      expect(makkah.qiblaBearing, inInclusiveRange(0, 360));
    });
  });

  group('مواقيت وعدّاد', () {
    test('الصلاة القادمة بعد لحظة فجر اليوم هي الظهر', () {
      final day = DateTime(2026, 12, 13);
      final times = travelStopTimes(cairo, day);
      final next =
          nextTravelPrayer(cairo, times.fajr.add(const Duration(minutes: 1)));
      expect(next.prayerKey, 'dhuhr');
      expect(next.at, times.dhuhr);
      expect(next.remaining.isNegative, isFalse);
    });

    test('بعد العشاء فجر الغد محسوب فعليًا لا +24 ساعة', () {
      final day = DateTime(2026, 12, 13);
      final times = travelStopTimes(cairo, day);
      final next =
          nextTravelPrayer(cairo, times.isha.add(const Duration(minutes: 5)));
      expect(next.prayerKey, 'fajr');
      expect(next.at.day, 14);
      final tomorrow = travelStopTimes(cairo, DateTime(2026, 12, 14));
      expect(next.at, tomorrow.fajr);
    });

    test('محطتان مختلفتان مواقيتهما مختلفة فعلًا', () {
      final day = DateTime(2026, 12, 13);
      expect(travelStopTimes(cairo, day).maghrib,
          isNot(travelStopTimes(makkah, day).maghrib));
    });
  });

  group('مخزن محصّن وقرار النسخة', () {
    test('قيم مشوّهة تُتخطى ويوم وصول مشوّه يُسقط وحده', () {
      final trips = TravelStore.decode(
        '[{"i":"a","n":"عمرة","s":[{"label":"مكة","lat":21.4225,"lng":39.8262,"day":"غدًا"},'
        '{"label":"","lat":1,"lng":2},{"label":"x","lat":999,"lng":2}],"a":9},'
        '{"i":"","n":"بلا معرّف"}]',
      );
      expect(trips, hasLength(1));
      expect(trips.single.stops, hasLength(1));
      expect(trips.single.stops.single.arrivalDay, isNull);
      expect(trips.single.activeStopIndex, 0);
      expect(TravelStore.decode('لا'), isEmpty);
    });

    test('تدخل النسخة بإحداثيات مدوّرة فقط', () async {
      final trip = const TravelTrip(id: 't', name: 'عمرة').withStop(cairo);
      SharedPreferences.setMockInitialValues({
        TravelStore.prefsKey: TravelStore.encode([trip]),
      });
      final prefs = await SharedPreferences.getInstance();
      expect(isBackupSecretKey(TravelStore.prefsKey), isFalse);
      final snapshot = backupSnapshotPrefs(prefs);
      expect(snapshot, contains(TravelStore.prefsKey));
      expect('${snapshot[TravelStore.prefsKey]}', contains('30.044'));
      expect('${snapshot[TravelStore.prefsKey]}', isNot(contains('30.04444')));
    });
  });

  group('اكتشاف وبحث ومفضلة', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('travel');
      expect(tool, isNotNull);
      expect(tool!.matches('رفيق السفر'), isTrue);
      expect(tool.matches('رحلة'), isTrue);
      expect(tool.matches('travel'), isTrue);
      expect(tool.matches('trip'), isTrue);
    });
  });

  group('شاشة بلغتين', () {
    Future<void> pump(WidgetTester tester, Locale locale) async {
      final trip = const TravelTrip(id: 't', name: 'عمرة الشتاء')
          .withStop(cairo)
          .withStop(makkah)
          .copyWith(activeStopIndex: 1);
      SharedPreferences.setMockInitialValues({
        TravelStore.prefsKey: TravelStore.encode([trip]),
      });
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const TravelCompanionScreen(),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('عربي: بطاقة يوم سفر وتنبيه أهل العلم', (tester) async {
      await pump(tester, const Locale('ar'));
      expect(find.text('رفيق السفر'), findsWidgets);
      expect(find.textContaining('بطاقة يوم السفر'), findsOneWidget);
      expect(find.textContaining('الصلاة القادمة في'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('لأحكام السفر اسأل أهل العلم'),
        300,
      );
      expect(
          find.textContaining('لأحكام السفر اسأل أهل العلم'), findsOneWidget);
      expect(find.textContaining('بتوقيت جهازك الحالي'), findsOneWidget);
    });

    testWidgets('إنجليزي: بطاقة وتنبيه موطّنان', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.text('Travel Companion'), findsWidgets);
      expect(find.textContaining('Travel day card'), findsOneWidget);
      expect(find.textContaining('Next prayer in'), findsOneWidget);
    });
  });
}
