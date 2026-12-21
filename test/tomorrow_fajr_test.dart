import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/prayer_calc.dart';
import 'package:thalab_app/core/prayer_settings.dart';

void main() {
  setUp(() {
    PrayerSettings.methodOverride = '';
    PrayerSettings.fajrOffset = 0;
  });

  PrayerTimes cairoOn(DateTime date) {
    final coords = Coordinates(30.0444, 31.2357);
    return PrayerTimes(
      coords,
      DateComponents.from(date),
      prayerParamsFor(30.0444, 31.2357),
    );
  }

  test('فجر الغد يساوي حساب الغد الفعلي لا فجر اليوم + 24 ساعة', () {
    final now = DateTime(2026, 6, 15, 22, 0);
    final today = cairoOn(now);
    final expected = cairoOn(DateTime(2026, 6, 16)).fajr;

    expect(tomorrowFajr(today, now), expected);
    expect(tomorrowFajr(today, now).day, 16);
  });

  test('عبور نهاية السنة', () {
    final now = DateTime(2026, 12, 31, 23, 30);
    final result = tomorrowFajr(cairoOn(now), now);
    expect(result.year, 2027);
    expect(result.month, 1);
    expect(result.day, 1);
  });
}
