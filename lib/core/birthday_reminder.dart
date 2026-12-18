import 'package:shared_preferences/shared_preferences.dart';

/// تذكير يوم الميلاد من حاسبة العمر: إشعار احتفالي سنوي على
/// الجهاز فقط، بلا أي بيانات خارجية. التفعيل والوقت يختارهما
/// المستخدم، والجدولة الفعلية في RafiqNotificationsService
/// (قناة إشعارات عادية تحترم الصامت وعدم الإزعاج كأي إشعار).
abstract final class BirthdayReminder {
  static const String enabledKey = 'age_birthday_reminder_enabled';
  static const String hourKey = 'age_birthday_reminder_hour';
  static const String minuteKey = 'age_birthday_reminder_min';
  static const String birthKey = 'age_birth_date_ms';
  static const int defaultHour = 9;
  static const int defaultMinute = 0;

  static bool enabled(SharedPreferences prefs) =>
      prefs.getBool(enabledKey) ?? false;
  static int hour(SharedPreferences prefs) =>
      (prefs.getInt(hourKey) ?? defaultHour).clamp(0, 23);
  static int minute(SharedPreferences prefs) =>
      (prefs.getInt(minuteKey) ?? defaultMinute).clamp(0, 59);

  /// الموعد القادم النقي القابل للاختبار: يوم الميلاد القادم
  /// في الوقت المختار؛ إن مرّ وقت اليوم نفسه انتقل للسنة
  /// التالية. 29 فبراير يُحتفل به 28 فبراير في غير الكبيسة.
  static DateTime nextOccurrence({
    required DateTime birth,
    required int hour,
    required int minute,
    required DateTime now,
  }) {
    DateTime at(int year) {
      var day = birth.day;
      if (birth.month == 2 && day == 29 && !_isLeap(year)) day = 28;
      return DateTime(year, birth.month, day, hour, minute);
    }

    var next = at(now.year);
    if (!next.isAfter(now)) next = at(now.year + 1);
    return next;
  }

  static bool _isLeap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

  /// العمر الذي سيُتمّه في ذلك الموعد.
  static int turningAge(DateTime birth, DateTime occurrence) =>
      occurrence.year - birth.year;
}
