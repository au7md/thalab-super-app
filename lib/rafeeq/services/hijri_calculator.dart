class IslamicEvent {
  final String title;
  final String subtitle;
  final int hijriMonth;
  final int hijriDay;
  final DateTime gregorianDate;
  final bool isMajor;

  const IslamicEvent({
    required this.title,
    required this.subtitle,
    required this.hijriMonth,
    required this.hijriDay,
    required this.gregorianDate,
    this.isMajor = false,
  });

  /// حساب دقيق لعدد الأيام المتبقية دون أي تكرار أو تضارب
  int remainingDaysFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(gregorianDate.year, gregorianDate.month, gregorianDate.day);
    final diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  String formattedCountdown(DateTime now) {
    final days = remainingDaysFrom(now);
    if (days == 0) return 'اليوم';
    if (days == 1) return 'غداً';
    if (days == 2) return 'بعد يومين';
    if (days <= 10) return 'متبقي $days أيام';
    return 'متبقي $days يوماً';
  }
}

class HijriEventsService {
  static List<IslamicEvent> getUpcomingEvents(DateTime now, {int moonOffsetDays = 0}) {
    final rawEvents = [
      IslamicEvent(
        title: 'الأيام البيض (جمادى الآخرة)',
        subtitle: 'صيام ثلاثة أيام من كل شهر يعدل صيام الدهر كله',
        hijriMonth: 6,
        hijriDay: 13,
        gregorianDate: DateTime(2026, 11, 23).add(Duration(days: moonOffsetDays)),
      ),
      IslamicEvent(
        title: 'ليلة النصف من شعبان',
        subtitle: 'ليلة مباركة يُستحب فيها الدعاء والاستغفار وصيام الأيام البيض',
        hijriMonth: 8,
        hijriDay: 15,
        gregorianDate: DateTime(2027, 1, 23).add(Duration(days: moonOffsetDays)),
      ),
      IslamicEvent(
        title: 'بداية شهر رمضان المبارك',
        subtitle: 'شهر القرآن والرحمة والمغفرة والعتق من النار',
        hijriMonth: 9,
        hijriDay: 1,
        gregorianDate: DateTime(2027, 2, 8).add(Duration(days: moonOffsetDays)),
        isMajor: true,
      ),
      IslamicEvent(
        title: 'ليلة القدر (العشر الأواخر)',
        subtitle: 'خير من ألف شهر — تحروها في الوتر من العشر الأواخر',
        hijriMonth: 9,
        hijriDay: 27,
        gregorianDate: DateTime(2027, 3, 6).add(Duration(days: moonOffsetDays)),
        isMajor: true,
      ),
      IslamicEvent(
        title: 'عيد الفطر المبارك',
        subtitle: 'تقبّل الله طاعاتكم وكل عام وأنتم بخير',
        hijriMonth: 10,
        hijriDay: 1,
        gregorianDate: DateTime(2027, 3, 10).add(Duration(days: moonOffsetDays)),
        isMajor: true,
      ),
    ];

    return rawEvents.where((e) => e.remainingDaysFrom(now) >= 0).toList();
  }
}
