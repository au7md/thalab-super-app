// ignore_for_file: deprecated_member_use
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/prayer_calc.dart';
import 'package:thalab_app/core/prayer_settings.dart';
import 'package:thalab_app/features/rafiq/prayer_times_ui.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// اختيار طريقة حساب المواقيت حسب الموقع (bounding boxes في prayer_calc).
///
/// الخطر هنا صامت: ترتيب فحص الحدود لو اتغيّر، مدينة كاملة تاخد طريقة
/// حساب دولة تانية (الكويت وقطر والإمارات جوه حدود السعودية، والدوحة
/// جوه حدود دبي كمان)، والمواقيت تطلع غلط بدقايق من غير أي خطأ ظاهر.
/// الاختبارات دي بتثبّت السلوك الحالي عند المدن والحدود الفاصلة.
void main() {
  setUp(() {
    PrayerSettings.methodOverride = '';
    PrayerSettings.asrMadhab = 'shafi';
    PrayerSettings.fajrOffset = 0;
    PrayerSettings.sunriseOffset = 0;
    PrayerSettings.dhuhrOffset = 0;
    PrayerSettings.asrOffset = 0;
    PrayerSettings.maghribOffset = 0;
    PrayerSettings.ishaOffset = 0;
  });

  CalculationMethod methodAt(double lat, double lng) =>
      prayerParamsFor(lat, lng).method;

  group('الدول الصغيرة جوه حدود السعودية تُفحص أولاً', () {
    test('مدينة الكويت تاخد طريقة الكويت مش أم القرى', () {
      expect(methodAt(29.3759, 47.9774), CalculationMethod.kuwait);
    });

    test('الدوحة تاخد طريقة قطر رغم وقوعها جوه حدود دبي كمان', () {
      // الدوحة (25.2854, 51.5310) جوه صندوق دبي (lng 51.0–56.4)؛
      // قطر لازم تتفحص قبل دبي.
      expect(methodAt(25.2854, 51.5310), CalculationMethod.qatar);
    });

    test('دبي وأبوظبي تاخد طريقة دبي', () {
      expect(methodAt(25.2048, 55.2708), CalculationMethod.dubai);
      expect(methodAt(24.4539, 54.3773), CalculationMethod.dubai);
    });

    test('الرياض وجدة تاخد أم القرى', () {
      expect(methodAt(24.7136, 46.6753), CalculationMethod.umm_al_qura);
      expect(methodAt(21.4858, 39.1925), CalculationMethod.umm_al_qura);
    });
  });

  group('مصر قبل السعودية (تداخل سيناء)', () {
    test('القاهرة والإسكندرية وشرم الشيخ تاخد الطريقة المصرية', () {
      expect(methodAt(30.0444, 31.2357), CalculationMethod.egyptian);
      expect(methodAt(31.2001, 29.9187), CalculationMethod.egyptian);
      expect(methodAt(27.9158, 34.3310), CalculationMethod.egyptian);
    });

    test('خط الطول الفاصل 34.9 نفسه مصري، وشرقه مباشرة أم القرى', () {
      // الحدود شاملة الطرفين (<=) ومصر تُفحص أولاً.
      expect(methodAt(25.0, 34.9), CalculationMethod.egyptian);
      expect(methodAt(25.0, 34.9001), CalculationMethod.umm_al_qura);
    });

    test('شرق سيناء والعقبة وعمّان حالياً أم القرى (تثبيت سلوك)', () {
      // صناديق تقريبية معروفة: الأردن مالهاش صندوق خاص فبتقع في
      // صندوق السعودية. لو اتضافت طريقة للأردن يوماً، الاختبار ده
      // هو اللي هيتعدّل بوعي.
      expect(methodAt(28.0, 34.95), CalculationMethod.umm_al_qura);
      expect(methodAt(29.5321, 35.0063), CalculationMethod.umm_al_qura);
      expect(methodAt(31.9539, 35.9106), CalculationMethod.umm_al_qura);
    });
  });

  group('حدود الصناديق شاملة الطرفين', () {
    test('ركن صندوق الكويت بالظبط يبقى كويت، وجنوبه مباشرة أم القرى', () {
      expect(methodAt(28.5, 46.5), CalculationMethod.kuwait);
      expect(methodAt(28.49, 47.0), CalculationMethod.umm_al_qura);
    });
  });

  group('خارج كل الصناديق: رابطة العالم الإسلامي', () {
    test('إسطنبول ولندن ونيويورك وجاكرتا والخرطوم', () {
      // إسطنبول مابتاخدش طريقة تركيا تلقائياً (متاحة يدوياً بس)،
      // والخرطوم جنوب صندوق مصر (lat < 22).
      expect(methodAt(41.0082, 28.9784), CalculationMethod.muslim_world_league);
      expect(methodAt(51.5074, -0.1278), CalculationMethod.muslim_world_league);
      expect(
        methodAt(40.7128, -74.0060),
        CalculationMethod.muslim_world_league,
      );
      expect(
        methodAt(-6.2088, 106.8456),
        CalculationMethod.muslim_world_league,
      );
      expect(methodAt(15.5007, 32.5599), CalculationMethod.muslim_world_league);
    });
  });

  group('التجاوز اليدوي من الإعدادات', () {
    test('كل مفتاح معروض في الإعدادات يتحل لطريقته فعلاً', () {
      // لو مفتاح اتكتب غلط أو اسم enum اتغيّر في حزمة adhan،
      // prayerParamsFor بيرجع للمصرية بصمت — الاختبار ده بيكشفه.
      for (final key in PrayerSettings.methods) {
        if (key.isEmpty) continue; // '' = تلقائي
        PrayerSettings.methodOverride = key;
        final resolved = prayerParamsFor(0, 0).method;
        expect(
          resolved.name.toLowerCase().replaceAll('_', ''),
          key,
          reason: 'المفتاح "$key" لم يتحل لطريقته (رجع لـ $resolved)',
        );
      }
    });

    test('مفتاح غير معروف يرجع للمصرية بصمت (سلوك موثّق)', () {
      // لا يحدث من الواجهة (المفاتيح من قائمة ثابتة)، لكنه ما يحدث
      // لو التفضيلات اتلفت أو مفتاح قديم فضل محفوظ بعد تحديث.
      PrayerSettings.methodOverride = 'bogus';
      expect(methodAt(21.4225, 39.8262), CalculationMethod.egyptian);
      expect(
        activeMethodLabel(
          lookupAppLocalizations(const Locale('ar')),
          21.4225,
          39.8262,
        ),
        'bogus',
      );
    });

    test('المفتاح حساس لحالة الأحرف: "Kuwait" لا تُطابق', () {
      PrayerSettings.methodOverride = 'Kuwait';
      expect(methodAt(29.3759, 47.9774), CalculationMethod.egyptian);
    });
  });

  group('اسم الطريقة الفعلية للعرض', () {
    test('تلقائي حسب الموقع', () {
      expect(
        activeMethodLabel(
          lookupAppLocalizations(const Locale('ar')),
          30.0444,
          31.2357,
        ),
        'الهيئة المصرية العامة للمساحة',
      );
      expect(
        activeMethodLabel(
          lookupAppLocalizations(const Locale('ar')),
          29.3759,
          47.9774,
        ),
        'الكويت',
      );
      expect(
        activeMethodLabel(
          lookupAppLocalizations(const Locale('ar')),
          51.5074,
          -0.1278,
        ),
        'رابطة العالم الإسلامي',
      );
    });

    test('التجاوز اليدوي يغيّر الاسم المعروض كمان', () {
      PrayerSettings.methodOverride = 'turkey';
      expect(
        activeMethodLabel(
          lookupAppLocalizations(const Locale('ar')),
          30.0444,
          31.2357,
        ),
        'تركيا',
      );
    });
  });

  test('المذهب الافتراضي جمهور (شافعي) وتعديلات المستخدم تسري على الطريقة أياً كانت', () {
    PrayerSettings.methodOverride = 'karachi';
    PrayerSettings.fajrOffset = 2;
    PrayerSettings.sunriseOffset = -1;
    PrayerSettings.dhuhrOffset = 3;
    PrayerSettings.asrOffset = 4;
    PrayerSettings.maghribOffset = -2;
    PrayerSettings.ishaOffset = 5;
    final params = prayerParamsFor(30.0444, 31.2357);
    expect(params.madhab, Madhab.shafi);
    expect(params.adjustments.fajr, 2);
    expect(params.adjustments.sunrise, -1);
    expect(params.adjustments.dhuhr, 3);
    expect(params.adjustments.asr, 4);
    expect(params.adjustments.maghrib, -2);
    expect(params.adjustments.isha, 5);
  });

  group('مذهب حساب العصر', () {
    test('اختيار الحنفي يصل لبارامترات الحساب ويؤخّر العصر فقط', () {
      final day = DateTime(2026, 6, 1);
      PrayerTimes at() => PrayerTimes(
        Coordinates(30.0444, 31.2357),
        DateComponents.from(day),
        prayerParamsFor(30.0444, 31.2357),
      );
      final majority = at();
      PrayerSettings.asrMadhab = 'hanafi';
      expect(prayerParamsFor(30.0444, 31.2357).madhab, Madhab.hanafi);
      final hanafi = at();
      expect(
        hanafi.asr.isAfter(majority.asr),
        isTrue,
        reason: 'عصر الحنفي (مثلا الظل) بعد عصر الجمهور (مثل الظل)',
      );
      expect(hanafi.fajr, majority.fajr);
      expect(hanafi.dhuhr, majority.dhuhr);
      expect(hanafi.maghrib, majority.maghrib);
      expect(hanafi.isha, majority.isha);
    });

    test('قيمة غير معروفة ترجع للجمهور لا تنكسر', () {
      PrayerSettings.asrMadhab = 'bogus';
      expect(PrayerSettings.madhab, Madhab.shafi);
    });
  });

  group('formatCountdown', () {
    test('ساعات ودقائق وثوانٍ بصفر بادئ', () {
      expect(
        formatCountdown(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '01:02:03',
      );
      expect(formatCountdown(Duration.zero), '00:00:00');
      expect(
        formatCountdown(const Duration(hours: 12, minutes: 59, seconds: 59)),
        '12:59:59',
      );
    });

    test('السالب يُثبّت عند الصفر لا يلتفّ لدقائق', () {
      expect(formatCountdown(const Duration(seconds: -90)), '00:00:00');
      expect(formatCountdown(const Duration(minutes: -5)), '00:00:00');
    });
  });
}
