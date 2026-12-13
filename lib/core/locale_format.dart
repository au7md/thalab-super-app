import '../l10n/app_localizations.dart';

/// مساعدات لغة مشتركة (أساس التوطين U0): أسماء الأيام والشهور
/// الميلادية والهجرية والتحية، من ARB مباشرة بدل مصفوفات عربية
/// صلبة مكررة في الشاشات. النصوص العربية في ARB مطابقة حرفيًا
/// لما كان صلبًا، فلا يتغير أي عرض عربي قائم.
///
/// الأرقام تبقى غربية (0-9) في اللغتين كما هي اليوم في كل
/// الشاشات؛ قرار الأرقام المشرقية في العربية لأحمد ولم يُتخذ بعد.
class LocaleFormat {
  LocaleFormat._();

  /// اسم يوم الأسبوع (1=الإثنين .. 7=الأحد، كـ [DateTime.weekday]).
  static String weekdayName(AppLocalizations l10n, int weekday) =>
      switch (weekday) {
        DateTime.monday => l10n.commonWeekdayMon,
        DateTime.tuesday => l10n.commonWeekdayTue,
        DateTime.wednesday => l10n.commonWeekdayWed,
        DateTime.thursday => l10n.commonWeekdayThu,
        DateTime.friday => l10n.commonWeekdayFri,
        DateTime.saturday => l10n.commonWeekdaySat,
        _ => l10n.commonWeekdaySun,
      };

  /// حرف يوم الأسبوع المختصر لرسوم الالتزام الأسبوعية.
  static String weekdayLetter(AppLocalizations l10n, int weekday) =>
      switch (weekday) {
        DateTime.monday => l10n.commonDayLetterMon,
        DateTime.tuesday => l10n.commonDayLetterTue,
        DateTime.wednesday => l10n.commonDayLetterWed,
        DateTime.thursday => l10n.commonDayLetterThu,
        DateTime.friday => l10n.commonDayLetterFri,
        DateTime.saturday => l10n.commonDayLetterSat,
        _ => l10n.commonDayLetterSun,
      };

  /// اسم الشهر الميلادي (1..12).
  static String monthName(AppLocalizations l10n, int month) => switch (month) {
        1 => l10n.commonMonthJan,
        2 => l10n.commonMonthFeb,
        3 => l10n.commonMonthMar,
        4 => l10n.commonMonthApr,
        5 => l10n.commonMonthMay,
        6 => l10n.commonMonthJun,
        7 => l10n.commonMonthJul,
        8 => l10n.commonMonthAug,
        9 => l10n.commonMonthSep,
        10 => l10n.commonMonthOct,
        11 => l10n.commonMonthNov,
        _ => l10n.commonMonthDec,
      };

  /// اسم الشهر الهجري (1..12). أسماء الشهور أسماء عرض، لا نصوص
  /// دينية، فتُترجم صوتيًا في الإنجليزية.
  static String hijriMonthName(AppLocalizations l10n, int month) =>
      switch (month) {
        1 => l10n.commonHijriMonthMuharram,
        2 => l10n.commonHijriMonthSafar,
        3 => l10n.commonHijriMonthRabiAlAwwal,
        4 => l10n.commonHijriMonthRabiAlAkhir,
        5 => l10n.commonHijriMonthJumadaAlUla,
        6 => l10n.commonHijriMonthJumadaAlAkhirah,
        7 => l10n.commonHijriMonthRajab,
        8 => l10n.commonHijriMonthShaban,
        9 => l10n.commonHijriMonthRamadan,
        10 => l10n.commonHijriMonthShawwal,
        11 => l10n.commonHijriMonthDhuAlQadah,
        _ => l10n.commonHijriMonthDhuAlHijjah,
      };

  /// تحية حسب ساعة اليوم (نفس حدود «المزيد» الأصلية).
  static String greeting(AppLocalizations l10n, int hour) {
    if (hour < 5) return l10n.commonGreetingNight;
    if (hour < 12) return l10n.commonGreetingMorning;
    if (hour < 17) return l10n.commonGreetingDay;
    return l10n.commonGreetingEvening;
  }

  /// سطر التاريخ الميلادي + الهجري كما في لوحة «المزيد».
  static String dateLine(
    AppLocalizations l10n, {
    required DateTime date,
    required int hijriDay,
    required int hijriMonth,
    required int hijriYear,
  }) =>
      l10n.commonDateLine(
        weekdayName(l10n, date.weekday),
        date.day,
        monthName(l10n, date.month),
        hijriDay,
        hijriMonthName(l10n, hijriMonth),
        hijriYear,
      );
}
