import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// التذكير اليومي لازم يفضل على ساعة الحائط نفسها عبر انتقالات التوقيت
/// الصيفي المصري: الجمعة الأخيرة من أبريل تتقدم الساعة، والخميس الأخير
/// من أكتوبر ترجع. إضافة 24 ساعة مطلقة كانت تنزاح به ساعة كاملة.
void main() {
  late tz.Location cairo;

  setUpAll(() {
    tzdata.initializeTimeZones();
    cairo = tz.getLocation('Africa/Cairo');
  });

  test('عشية بدء الصيفي: موعد الغد 06:30 حائطيًا لا 07:30', () {
    // الخميس 23 أبريل 2026 بعد موعد أذكار الصباح؛ الغد يبدأ الصيفي (+03).
    final now = tz.TZDateTime(cairo, 2026, 4, 23, 7, 0);
    expect(now.timeZoneOffset, const Duration(hours: 2));

    final first = nextDailyOccurrence(cairo, now, 6, 30);

    expect(first.year, 2026);
    expect(first.month, 4);
    expect(first.day, 24);
    expect(first.hour, 6);
    expect(first.minute, 30);
    expect(first.timeZoneOffset, const Duration(hours: 3));
    // اليوم الانتقالي 23 ساعة: الفرق 22.5 لا 24.
    expect(first.difference(now), const Duration(hours: 22, minutes: 30));
  });

  test('عشية الرجوع للشتوي: موعد الغد 06:30 حائطيًا لا 05:30', () {
    // الخميس 29 أكتوبر 2026 بعد الموعد؛ الغد شتوي (+02).
    final now = tz.TZDateTime(cairo, 2026, 10, 29, 7, 0);
    expect(now.timeZoneOffset, const Duration(hours: 3));

    final first = nextDailyOccurrence(cairo, now, 6, 30);

    expect(first.day, 30);
    expect(first.hour, 6);
    expect(first.minute, 30);
    expect(first.timeZoneOffset, const Duration(hours: 2));
    expect(first.difference(now), const Duration(hours: 24, minutes: 30));
  });

  test('موعد لم يحن اليوم يبقى اليوم', () {
    final now = tz.TZDateTime(cairo, 2026, 6, 15, 5, 0);
    final first = nextDailyOccurrence(cairo, now, 6, 30);
    expect(first.day, 15);
    expect(first.hour, 6);
    expect(first.minute, 30);
  });

  test('التساوي التام مع الآن ينتقل للغد', () {
    final now = tz.TZDateTime(cairo, 2026, 6, 15, 6, 30);
    final first = nextDailyOccurrence(cairo, now, 6, 30);
    expect(first.day, 16);
    expect(first.hour, 6);
    expect(first.minute, 30);
  });

  test('عبور الشهر والسنة بالمكوّنات', () {
    final now = tz.TZDateTime(cairo, 2026, 12, 31, 23, 0);
    final first = nextDailyOccurrence(cairo, now, 6, 30);
    expect(first.year, 2027);
    expect(first.month, 1);
    expect(first.day, 1);
    expect(first.hour, 6);
    expect(first.minute, 30);
  });
}
