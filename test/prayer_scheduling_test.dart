import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:thalab_app/core/prayer_calc.dart';
import 'package:thalab_app/core/prayer_settings.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// دلالات الجدولة اللي الشاشات وخدمة الإشعارات مبنية عليها:
///
/// - «الصلاة القادمة» والعدّاد (prayer_times_screen وmain_rafiq_tab)
///   يعتمدوا على nextPrayer/timeForPrayer، وعلى إن بعد العشاء النتيجة
///   Prayer.none ووقتها null، فبيتحسب فجر بكرة لوحده.
/// - جدولة 30 يوم أذان و30 يومًا ويدجت (rafiq_notifications_service)
///   تعتمد على ترتيب المواقيت الستة كل يوم وعلى تحويل اللحظة لمنطقة
///   الجهاز (TZDateTime.from) من غير ما اللحظة نفسها تتغيّر.
/// - التذكيرات اليومية تُبنى كوقت حائطي (TZDateTime بالساعة والدقيقة)
///   فلازم تحترم التوقيت الصيفي المصري.
/// - المناسبات الهجرية تعتمد على hijriToGregorian/fromDate رايح جاي.
///
/// الاختبارات دي بتثبّت العقود دي عند الحالات الحدّية: لحظة الأذان
/// بالظبط، منتصف الليل، بعد العشاء، أيام التوقيت الصيفي، السنة
/// الكبيسة، وحدود السنة.
void main() {
  setUp(() {
    PrayerSettings.methodOverride = '';
    PrayerSettings.fajrOffset = 0;
    PrayerSettings.sunriseOffset = 0;
    PrayerSettings.dhuhrOffset = 0;
    PrayerSettings.asrOffset = 0;
    PrayerSettings.maghribOffset = 0;
    PrayerSettings.ishaOffset = 0;
  });

  const cairo = (30.0444, 31.2357);

  PrayerTimes timesAt((double, double) at, DateTime day) => PrayerTimes(
    Coordinates(at.$1, at.$2),
    DateComponents.from(day),
    prayerParamsFor(at.$1, at.$2),
  );

  group('الصلاة القادمة عند الحالات الحدّية', () {
    final day = DateTime(2026, 1, 15);
    late PrayerTimes pt;
    setUp(() => pt = timesAt(cairo, day));

    test('قبل الفجر (منتصف الليل) القادمة هي الفجر', () {
      final midnight = DateTime(day.year, day.month, day.day);
      expect(pt.nextPrayerByDateTime(midnight), Prayer.fajr);
      expect(pt.currentPrayerByDateTime(midnight), Prayer.none);
    });

    test('قبل الفجر بدقيقة لسه الفجر، وعند لحظة الفجر بالظبط الشروق', () {
      // دلالة <= : عند لحظة الأذان نفسها الصلاة بقت «الحالية»
      // والقادمة اللي بعدها — العدّاد مايقفش عند صفر لصلاة عدّت.
      expect(
        pt.nextPrayerByDateTime(pt.fajr.subtract(const Duration(minutes: 1))),
        Prayer.fajr,
      );
      expect(pt.nextPrayerByDateTime(pt.fajr), Prayer.sunrise);
      expect(pt.currentPrayerByDateTime(pt.fajr), Prayer.fajr);
    });

    test('عند لحظة المغرب بالظبط القادمة العشاء', () {
      expect(pt.nextPrayerByDateTime(pt.maghrib), Prayer.isha);
      expect(
        pt.nextPrayerByDateTime(
          pt.maghrib.subtract(const Duration(seconds: 1)),
        ),
        Prayer.maghrib,
      );
    });

    test('عند لحظة العشاء وبعدها: none ووقتها null (إشارة فجر بكرة)', () {
      expect(pt.nextPrayerByDateTime(pt.isha), Prayer.none);
      expect(pt.timeForPrayer(Prayer.none), isNull);
      final lateNight = DateTime(day.year, day.month, day.day, 23, 59);
      expect(pt.nextPrayerByDateTime(lateNight), Prayer.none);
      expect(pt.currentPrayerByDateTime(lateNight), Prayer.isha);
    });

    test('فجر بكرة المحسوب فعلياً بعد عشاء النهاردة وفي حدود يوم', () {
      // ده النمط الصح في main_rafiq_tab: إعادة حساب بكرة بدل
      // إضافة 24 ساعة لفجر النهاردة (الفرق بيوصل لدقيقة).
      final tomorrow = timesAt(cairo, day.add(const Duration(days: 1)));
      expect(tomorrow.fajr.isAfter(pt.isha), isTrue);
      expect(tomorrow.fajr.difference(pt.isha).inHours, lessThan(24));
      expect(
        tomorrow.fajr
            .difference(pt.fajr.add(const Duration(days: 1)))
            .inMinutes
            .abs(),
        lessThanOrEqualTo(2),
        reason: 'تقريب «فجر النهاردة + يوم» المفروض يفضل قريب من الحقيقي',
      );
    });
  });

  group('ترتيب المواقيت الستة صارم كل يوم', () {
    // لو الترتيب اتكسر في يوم/مكان، الجدولة والعدّاد يتلخبطوا بصمت.
    final spots = <String, (double, double)>{
      'القاهرة': cairo,
      'مكة': (21.4225, 39.8262),
      'الكويت': (29.3759, 47.9774),
      'الدوحة': (25.2854, 51.5310),
      'دبي': (25.2048, 55.2708),
    };
    final days = <String, DateTime>{
      'شتاء': DateTime(2026, 1, 15),
      'بدء التوقيت الصيفي المصري': DateTime(2026, 4, 24),
      'الانقلاب الصيفي': DateTime(2026, 6, 21),
      'نهاية التوقيت الصيفي المصري': DateTime(2026, 10, 29),
      'الانقلاب الشتوي': DateTime(2026, 12, 21),
      'يوم كبيس': DateTime(2028, 2, 29),
      'آخر السنة': DateTime(2026, 12, 31),
      'أول السنة': DateTime(2027, 1, 1),
    };

    for (final spot in spots.entries) {
      for (final day in days.entries) {
        test('${spot.key} — ${day.key}', () {
          final pt = timesAt(spot.value, day.value);
          final ordered = [
            pt.fajr,
            pt.sunrise,
            pt.dhuhr,
            pt.asr,
            pt.maghrib,
            pt.isha,
          ];
          for (var i = 1; i < ordered.length; i++) {
            expect(
              ordered[i].isAfter(ordered[i - 1]),
              isTrue,
              reason: 'الترتيب اتكسر عند العنصر $i: $ordered',
            );
          }
        });
      }
    }

    test('خطوط عرض عالية صيفاً: العشاء قد تتجاوز منتصف الليل ولسه مرتبة', () {
      // لندن بطريقة رابطة العالم: عشاء 21 يونيو بعد منتصف الليل.
      // الشاشة لازم تتعامل مع «القادمة عشاء» وهي بتاعة بكرة فجراً.
      final pt = timesAt((51.5074, -0.1278), DateTime(2026, 6, 21));
      expect(pt.isha.isAfter(pt.maghrib), isTrue);
      expect(pt.isha.day, 22);
      expect(
        pt.nextPrayerByDateTime(DateTime(2026, 6, 21, 23, 0)),
        Prayer.isha,
      );
    });
  });

  group('المنطقة الزمنية والتوقيت الصيفي المصري', () {
    setUpAll(tzdata.initializeTimeZones);

    test('تحويل لحظة الأذان لمنطقة الجهاز لا يغيّر اللحظة نفسها', () {
      // _toTz في خدمة الإشعارات: TZDateTime.from(d, tz.local).
      // الخطر: لو التحويل فسّر الوقت الحائطي من جديد بدل نقل اللحظة،
      // الأذان يتحرك ساعة كاملة عند السفر/تغيّر المنطقة.
      final cairoTz = tz.getLocation('Africa/Cairo');
      final pt = timesAt(cairo, DateTime(2026, 4, 24)); // يوم بدء الصيفي
      for (final t in [pt.fajr, pt.dhuhr, pt.maghrib, pt.isha]) {
        final converted = tz.TZDateTime.from(t, cairoTz);
        expect(converted.millisecondsSinceEpoch, t.millisecondsSinceEpoch);
      }
    });

    test('وقت حائطي ثابت (أذكار 06:30) يحترم التوقيت الصيفي', () {
      // scheduleDailyAzkar يبني TZDateTime بالساعة والدقيقة؛
      // الإزاحة لازم تبقى +2 شتاءً و+3 صيفاً في القاهرة.
      final cairoTz = tz.getLocation('Africa/Cairo');
      tz.TZDateTime azkar(int y, int m, int d) =>
          tz.TZDateTime(cairoTz, y, m, d, 6, 30);

      expect(azkar(2026, 4, 23).timeZoneOffset, const Duration(hours: 2));
      expect(azkar(2026, 4, 24).timeZoneOffset, const Duration(hours: 3));
      expect(azkar(2026, 10, 29).timeZoneOffset, const Duration(hours: 3));
      expect(azkar(2026, 10, 30).timeZoneOffset, const Duration(hours: 2));
      // نفس الوقت الحائطي، لحظة UTC أبكر بساعة في الصيف.
      expect(
        azkar(2026, 4, 24).toUtc().hour,
        azkar(2026, 4, 23).toUtc().hour - 1,
      );
    });

    test('ساعة غير موجودة فجر بدء التوقيت الصيفي لا تنهار', () {
      // مصر تقفز 00:00 ← 01:00 آخر جمعة في أبريل؛ 00:30 مش موجودة.
      // البناء لازم يطلع لحظة صالحة (تتقدّم) مش استثناء يكسر الجدولة.
      final cairoTz = tz.getLocation('Africa/Cairo');
      final gap = tz.TZDateTime(cairoTz, 2026, 4, 24, 0, 30);
      expect(gap.timeZoneOffset, const Duration(hours: 3));
      expect(gap.hour, 1);
    });
  });

  group('التحويل الهجري اللي المناسبات مبنية عليه', () {
    // نفس مناسبات rafiq_notifications_service: (شهر، يوم).
    const events = <(int, int)>[
      (1, 1), // رأس السنة
      (1, 9), // تاسوعاء
      (1, 10), // عاشوراء
      (8, 15), // النصف من شعبان
      (9, 1), // رمضان
      (9, 21), // العشر الأواخر
      (10, 1), // عيد الفطر
      (12, 8), // التروية
      (12, 9), // عرفة
      (12, 10), // عيد الأضحى
    ];

    test('كل مناسبة تتحول لميلادي وترجع لنفس التاريخ الهجري', () {
      for (final year in [1447, 1448, 1449, 1450, 1451]) {
        for (final (month, day) in events) {
          final g = HijriCalendar().hijriToGregorian(year, month, day);
          final back = HijriCalendar.fromDate(g);
          expect(
            (back.hYear, back.hMonth, back.hDay),
            (year, month, day),
            reason: 'المناسبة $day/$month/$year رجعت $back',
          );
        }
      }
    });

    test('رمضان يتقدّم 354 أو 355 يوم كل سنة هجرية', () {
      // لو التقدّم اتغيّر، عدّاد «متبقي على رمضان» وتذكيره يغلطوا.
      for (var year = 1447; year < 1452; year++) {
        final thisYear = HijriCalendar().hijriToGregorian(year, 9, 1);
        final nextYear = HijriCalendar().hijriToGregorian(year + 1, 9, 1);
        expect(
          nextYear.difference(thisYear).inDays,
          inInclusiveRange(354, 355),
        );
      }
    });

    test('إزاحة اليوم الهجري ±1 تحرّك التاريخ يوماً واحداً بالظبط', () {
      // hijri_day_offset يُطبَّق بإضافة أيام للميلادي قبل التحويل
      // في كل الشاشات والخدمة؛ لازم يفضل تحريكاً بيوم واحد لا أكثر.
      final base = DateTime(2026, 12, 12);
      final h0 = HijriCalendar.fromDate(base);
      final hPlus = HijriCalendar.fromDate(base.add(const Duration(days: 1)));
      final backToGregorian = HijriCalendar().hijriToGregorian(
        hPlus.hYear,
        hPlus.hMonth,
        hPlus.hDay,
      );
      final h0Gregorian = HijriCalendar().hijriToGregorian(
        h0.hYear,
        h0.hMonth,
        h0.hDay,
      );
      expect(backToGregorian.difference(h0Gregorian).inDays, 1);
    });
  });
}
