import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// ADH-11: بديل المنطقة الزمنية عند فشل اسم IANA الحقيقي كان يخمّن
/// Asia/Riyadh عند إزاحة +3، فيضيع شتاء مصر (+2) وتنزاح الجدولة
/// المستقبلية ساعة كاملة بعد انتهاء التوقيت الصيفي. القاعدة الصريحة:
/// +2 و+3 كلاهما Africa/Cairo (شتاء مصر وصيفها)، وغيرهما بلا تخمين.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('إزاحة +3 صيفًا تخمّن القاهرة لا الرياض', () {
    expect(
      fallbackTimeZoneNameForOffset(const Duration(hours: 3)),
      'Africa/Cairo',
    );
  });

  test('إزاحة +2 شتاءً تخمّن القاهرة', () {
    expect(
      fallbackTimeZoneNameForOffset(const Duration(hours: 2)),
      'Africa/Cairo',
    );
  });

  test('المنطقة المخمّنة تحفظ انتقال مصر بين الشتاء والصيف', () {
    final name = fallbackTimeZoneNameForOffset(const Duration(hours: 3))!;
    final loc = tz.getLocation(name);
    // صيف مصر +3 وشتاؤها +2؛ الرياض ثابتة +3 طوال العام.
    expect(
      tz.TZDateTime(loc, 2026, 7, 1, 12).timeZoneOffset,
      const Duration(hours: 3),
    );
    expect(
      tz.TZDateTime(loc, 2026, 1, 15, 12).timeZoneOffset,
      const Duration(hours: 2),
    );
  });

  test('إزاحات أخرى بلا تخمين، ومنها +3:30', () {
    expect(
      fallbackTimeZoneNameForOffset(const Duration(hours: 3, minutes: 30)),
      isNull,
    );
    expect(fallbackTimeZoneNameForOffset(const Duration(hours: 4)), isNull);
    expect(fallbackTimeZoneNameForOffset(Duration.zero), isNull);
    expect(fallbackTimeZoneNameForOffset(const Duration(hours: -5)), isNull);
  });
}
