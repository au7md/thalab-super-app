import 'package:hijri/hijri_calendar.dart';

/// تحويلات التاريخ الهجري في الثعلب — مصدرها وحدودها بصراحة.
///
/// التحويل كله يمر بحزمة `hijri` (إصدار 3.x)، وهي ليست حسابًا فلكيًا
/// جدوليًا (arithmetic/tabular) ولا رصدًا للهلال: الحزمة تحمل جدول
/// تقويم أم القرى الرسمي (`ummAlquraDateArray` — بدايات الشهور مخزنة
/// كأرقام أيام يوليانية معدّلة، والكود مبني على عمل R. H. van Gent
/// المنشور عن تقويم أم القرى). لذلك قد يختلف التاريخ المعروض يومًا
/// عن إعلان رؤية الهلال في بلد المستخدم، ولهذا يوجد «تعديل فرق
/// الهلال» اليدوي (±يومان) في شاشة التقويم.
///
/// نطاق الجدول محدود: 1356–1500هـ، أي 14 مارس 1937م إلى
/// 16 نوفمبر 2077م. خارج هذا النطاق ترمي الحزمة `ArgumentError`،
/// ويوم غير موجود في الشهر (مثل 30 رمضان في شهر من 29 يومًا)
/// يتدحرج صامتًا للشهر التالي. هذه الطبقة تحرس الحالتين وتعيد
/// `null` بدل الانهيار أو تاريخ مختلق، وكل واجهة جديدة يجب أن تمر
/// من هنا لا أن تنادي الحزمة مباشرة.
abstract final class HijriDates {
  /// أول سنة هجرية في جدول أم القرى داخل الحزمة.
  static const int minHijriYear = 1356;

  /// آخر سنة هجرية في جدول أم القرى داخل الحزمة.
  static const int maxHijriYear = 1500;

  /// أول يوم ميلادي يقابله الجدول: 1 محرم 1356هـ.
  static final DateTime minGregorian = DateTime(1937, 3, 14);

  /// آخر يوم ميلادي يقابله الجدول: 30 ذو الحجة 1500هـ.
  static final DateTime maxGregorian = DateTime(2077, 11, 16);

  /// قصّ سنة هجرية داخل نطاق الجدول (1356–1500) حتى لا يصل أي
  /// تنقّل في الواجهة بسنة ترمي عندها الحزمة `ArgumentError`.
  static int clampYear(int year) => year.clamp(minHijriYear, maxHijriYear);

  /// إزاحة شهر معروض بمقدار [delta] شهرًا، مقصوصة عند أول شهر في
  /// الجدول (محرم 1356) وآخره (ذو الحجة 1500): الإزاحة بعد الطرف
  /// تبقى في مكانها، وسنة خارج النطاق أصلًا تُقصّ لأقرب طرف.
  static ({int year, int month}) shiftMonth(int year, int month, int delta) {
    final total = (year * 12 + (month - 1) + delta).clamp(
      minHijriYear * 12,
      maxHijriYear * 12 + 11,
    );
    return (year: total ~/ 12, month: total % 12 + 1);
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// فرق أيام تقويمي صرف، بلا تأثير توقيت صيفي.
  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  /// ميلادي ← هجري، أو `null` خارج نطاق الجدول.
  static ({int year, int month, int day})? gregorianToHijri(DateTime date) {
    final d = _dateOnly(date);
    if (d.isBefore(minGregorian) || d.isAfter(maxGregorian)) return null;
    final h = HijriCalendar.fromDate(d);
    return (year: h.hYear, month: h.hMonth, day: h.hDay);
  }

  /// عدد أيام الشهر الهجري (29 أو 30)، أو `null` لسنة/شهر خارج النطاق.
  static int? daysInMonth(int year, int month) {
    if (year < minHijriYear || year > maxHijriYear) return null;
    if (month < 1 || month > 12) return null;
    return HijriCalendar().getDaysInMonth(year, month);
  }

  /// هل التاريخ الهجري موجود فعلًا في الجدول؟
  static bool isValidHijriDate(int year, int month, int day) {
    final length = daysInMonth(year, month);
    return length != null && day >= 1 && day <= length;
  }

  /// هجري ← ميلادي، أو `null` لتاريخ غير موجود/خارج النطاق.
  /// لا يتدحرج ليوم من الشهر التالي أبدًا.
  static DateTime? hijriToGregorian(int year, int month, int day) {
    if (!isValidHijriDate(year, month, day)) return null;
    return _dateOnly(HijriCalendar().hijriToGregorian(year, month, day));
  }

  /// أقرب وقوع قادم (أو اليوم) لمناسبة هجرية ثابتة الشهر واليوم،
  /// مع احترام تعديل فرق الهلال اليدوي [offsetDays].
  ///
  /// نموذج الفرق في التطبيق كله: التاريخ الهجري المعروض اليوم هو
  /// تحويل (اليوم الميلادي + الفرق)، وبالتالي اليوم الميلادي الذي
  /// تقع فيه المناسبة عند المستخدم هو (تحويلها الميلادي − الفرق).
  /// العدّاد واليوم الميلادي المعروض يجب أن يخرجا من هنا معًا حتى
  /// لا يتناقضا عندما يكون الفرق غير صفر.
  static ({DateTime gregorian, int hijriYear, int daysUntil})? nextOccurrence({
    required DateTime today,
    required int offsetDays,
    required int month,
    required int day,
  }) {
    final adjustedToday = _dateOnly(today).add(Duration(days: offsetDays));
    final todayH = gregorianToHijri(adjustedToday);
    if (todayH == null) return null;
    var targetYear = todayH.year;
    if (month < todayH.month || (month == todayH.month && day < todayH.day)) {
      targetYear++;
    }
    final raw = hijriToGregorian(targetYear, month, day);
    if (raw == null) return null;
    final gregorian = raw.subtract(Duration(days: offsetDays));
    return (
      gregorian: gregorian,
      hijriYear: targetYear,
      daysUntil: _daysBetween(_dateOnly(today), gregorian),
    );
  }

  /// الأيام البيض (13–15 من كل شهر هجري): هل نحن فيها الآن، وكم
  /// يومًا حتى تبدأ، وفي أي شهر تقع البداية القادمة؟
  ///
  /// الحساب بطول الشهر الفعلي من الجدول؛ الصيغة القديمة افترضت
  /// شهرًا من 30 يومًا دائمًا فزادت العدّاد يومًا في الشهور
  /// الناقصة، وسمّت الشهر الحالي حتى عندما تكون البداية في التالي.
  static ({bool isNow, int daysUntilStart, int startMonth}) whiteDays({
    required int hijriYear,
    required int hijriMonth,
    required int hijriDay,
  }) {
    if (hijriDay >= 13 && hijriDay <= 15) {
      return (isNow: true, daysUntilStart: 0, startMonth: hijriMonth);
    }
    if (hijriDay < 13) {
      return (
        isNow: false,
        daysUntilStart: 13 - hijriDay,
        startMonth: hijriMonth,
      );
    }
    final length = daysInMonth(hijriYear, hijriMonth) ?? 30;
    return (
      isNow: false,
      daysUntilStart: (length - hijriDay) + 13,
      startMonth: hijriMonth == 12 ? 1 : hijriMonth + 1,
    );
  }
}
