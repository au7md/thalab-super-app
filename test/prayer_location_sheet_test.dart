// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/location_places.dart';
import 'package:thalab_app/features/rafiq/prayer_location_sheet.dart';

import 'support/screen_harness.dart';

/// ورقة اختيار الموقع: بحث بلا همزات، إفصاح مصدر، خطأ GPS داخل
/// الورقة، ونجمة حفظ مدينة تصل للتخزين.
void main() {
  setUpAll(loadFonts);

  Future<void> openSheet(
    WidgetTester tester, {
    GpsOutcome gpsOutcome = GpsOutcome.permissionDeniedForever,
    LocationSource source = LocationSource.manual,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      appFor(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showPrayerLocationSheet(
                  context: context,
                  currentLabel: 'القاهرة، مصر',
                  currentSource: source,
                  currentLat: 30.0444,
                  currentLng: 31.2357,
                  cardBg: Colors.white,
                  innerBg: Colors.grey.shade100,
                  textColor: Colors.black,
                  onUseGps: () async => gpsOutcome,
                  onPickCity: (_) async {},
                  onPickSavedPlace: (_) async {},
                ),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('إفصاح المصدر اليدوي ظاهر، والبحث بلا همزات يجد الإسكندرية', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await openSheet(tester);
    expect(find.textContaining('مدينة مختارة يدويًا'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'الاسكندريه');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('الإسكندرية، مصر'), findsOneWidget);
    expect(find.text('القاهرة، مصر'), findsNothing);
    await unmountScreen(tester);
  });

  testWidgets('بحث بلا نتائج يعرض حالة فارغة صادقة عن حدود القائمة', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await openSheet(tester);
    await tester.enterText(find.byType(TextField), 'باريس');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('لا نتائج'), findsOneWidget);
    expect(find.textContaining('القائمة الأوفلاين محدودة'), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('رفض GPS النهائي يظهر داخل الورقة مع زر إعدادات التطبيق', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await openSheet(tester);
    await tester.tap(find.textContaining('عبر GPS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('مرفوض نهائيًا'), findsOneWidget);
    expect(find.text('فتح إعدادات التطبيق'), findsOneWidget);
    // الورقة ما زالت مفتوحة ليختار مدينة يدويًا.
    expect(find.byType(TextField), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('نجمة مدينة تحفظها في أماكني وتصل للتخزين', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await openSheet(tester);
    await tester.tap(find.byTooltip('حفظ القاهرة، مصر في أماكني'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('أماكني المحفوظة'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = decodeSavedPlaces(prefs.getString(savedPlacesKey));
    expect(saved.map((p) => p.label), ['القاهرة، مصر']);
    expect(saved.single.lat, 30.044);
    await unmountScreen(tester);
  });
}
