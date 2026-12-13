import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/prayer_calc.dart';
import 'package:thalab_app/core/prayer_settings.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    PrayerSettings.methodOverride = '';
    PrayerSettings.asrMadhab = 'shafi';
    PrayerSettings.fajrOffset = 0;
    PrayerSettings.sunriseOffset = 0;
    PrayerSettings.dhuhrOffset = 0;
    PrayerSettings.asrOffset = 0;
    PrayerSettings.maghribOffset = 0;
    PrayerSettings.ishaOffset = 0;
  });

  PrayerTimes timesAt(DateTime day) => PrayerTimes(
        Coordinates(30.0444, 31.2357), // القاهرة
        DateComponents.from(day),
        prayerParamsFor(30.0444, 31.2357),
      );

  test('تعديل الفجر +5 دقايق بيأخّر الوقت المحسوب 5 دقايق بالظبط', () {
    final day = DateTime(2026, 1, 15);
    final before = timesAt(day).fajr;
    PrayerSettings.fajrOffset = 5;
    final after = timesAt(day).fajr;
    expect(after.difference(before).inMinutes, 5);
  });

  test('تعديل سالب بيقدّم الوقت', () {
    final day = DateTime(2026, 3, 10);
    final before = timesAt(day).maghrib;
    PrayerSettings.maghribOffset = -3;
    final after = timesAt(day).maghrib;
    expect(before.difference(after).inMinutes, 3);
  });

  test('كل صلاة بتتأثر بتعديلها هي بس', () {
    final day = DateTime(2026, 6, 1);
    final before = timesAt(day);
    PrayerSettings.ishaOffset = 7;
    final after = timesAt(day);
    expect(after.isha.difference(before.isha).inMinutes, 7);
    expect(after.fajr, before.fajr);
    expect(after.dhuhr, before.dhuhr);
  });

  test('اختيار طريقة الحساب اليدوي بيتجاوز الموقع', () {
    PrayerSettings.methodOverride = 'ummalqura';
    final params = prayerParamsFor(30.0444, 31.2357); // القاهرة: تلقائيًا مصرية
    expect(params.method, CalculationMethod.umm_al_qura);
  });

  test('التلقائي حسب الموقع لسه شغّال لما مفيش اختيار', () {
    final params = prayerParamsFor(30.0444, 31.2357);
    expect(params.method, CalculationMethod.egyptian);
    final params2 = prayerParamsFor(21.4225, 39.8262); // مكة
    expect(params2.method, CalculationMethod.umm_al_qura);
  });

  test('الحفظ والتحميل من التخزين', () async {
    await PrayerSettings.setOffset('asr', 4);
    await PrayerSettings.setMethod('karachi');
    // نصفّر الذاكرة ونعيد التحميل من التخزين
    PrayerSettings.asrOffset = 0;
    PrayerSettings.methodOverride = '';
    await PrayerSettings.load();
    expect(PrayerSettings.asrOffset, 4);
    expect(PrayerSettings.methodOverride, 'karachi');
    expect(PrayerSettings.hasCustomisation, isTrue);
    await PrayerSettings.resetAll();
    await PrayerSettings.load();
    expect(PrayerSettings.asrOffset, 0);
    expect(PrayerSettings.hasCustomisation, isFalse);
  });

  test('مذهب العصر: حفظ وتحميل وإعادة افتراضي', () async {
    expect(PrayerSettings.hasCustomisation, isFalse);
    await PrayerSettings.setAsrMadhab('hanafi');
    expect(PrayerSettings.madhab, Madhab.hanafi);
    expect(PrayerSettings.hasCustomisation, isTrue);
    PrayerSettings.asrMadhab = 'shafi';
    await PrayerSettings.load();
    expect(PrayerSettings.asrMadhab, 'hanafi');
    await PrayerSettings.resetAll();
    await PrayerSettings.load();
    expect(PrayerSettings.asrMadhab, 'shafi');
    expect(PrayerSettings.hasCustomisation, isFalse);
  });

  test('قيمة مذهب غير معروفة تُخزّن كجمهور', () async {
    await PrayerSettings.setAsrMadhab('bogus');
    expect(PrayerSettings.asrMadhab, 'shafi');
  });

  test('التعديل محدود بـ±30 دقيقة', () async {
    await PrayerSettings.setOffset('dhuhr', 99);
    expect(PrayerSettings.dhuhrOffset, 30);
    await PrayerSettings.setOffset('dhuhr', -99);
    expect(PrayerSettings.dhuhrOffset, -30);
  });
}
