part of 'hijri_events_screen.dart';

// جزء من نفس مكتبة hijri_events_screen.dart، فالدوال دي أعضاء في
// _HijriEventsScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// التفضيلات، إزاحة الهجري، مزامنة الإشعارات، وحساب الأيام المتبقية.
/// اتقصّ من hijri_events_screen.dart زي ما هو، بلا أي تغيير.

extension _HijriLogic on _HijriEventsScreenState {
  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final offset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final adjustedH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: offset)),
    );

    setState(() {
      _showWhite = prefs.getBool('calendar_show_white') ?? true;
      _showEvents = prefs.getBool('calendar_show_events') ?? true;
      // بداية الأسبوع سبت/أحد فقط؛ قيمة مستعادة غريبة ترجع للسبت
      // بدل كسر منتقي الشرائح/محاذاة الشبكة.
      _weekStart = switch (prefs.getInt('calendar_week_start')) {
        DateTime.sunday => DateTime.sunday,
        _ => DateTime.saturday,
      };
      _hijriOffset = offset;
      _viewHijriYear = adjustedH.hYear;
      _viewHijriMonth = adjustedH.hMonth;
      _selectedHijriDay = adjustedH.hDay;
    });
  }

  Future<void> _updateHijriOffset(int newOffset) async {
    Haptics.selectionClick();
    final clamped = newOffset.clamp(-2, 2);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('hijri_day_offset', clamped);
    final adjustedH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: clamped)),
    );

    if (!mounted) return;
    setState(() {
      _hijriOffset = clamped;
      _viewHijriYear = adjustedH.hYear;
      _viewHijriMonth = adjustedH.hMonth;
      _selectedHijriDay = adjustedH.hDay;
    });
    await _resyncAllNotifications();
  }

  Future<void> _resyncAllNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    // نفس سلسلة البدائل في باقي الشاشات (saved ثم prayer القديم
    // ثم القاهرة) حتى لا تُعاد الجدولة على موقع غير المعروض.
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final params = prayerParamsFor(lat, lng);
    RafiqNotificationsService.instance.requestSyncInBackground(
      lat: lat,
      lng: lng,
      params: params,
    );
  }

  /// أقرب وقوع للمناسبة: العدّاد واليوم الميلادي المعروض من حساب
  /// واحد يحترم فرق الهلال، حتى لا يتناقضا عندما يكون الفرق غير صفر
  /// (كان العدّاد يقارن بيوم معدّل والعرض يعرض اليوم غير المعدّل).
  ({DateTime gregorian, int hijriYear, int daysUntil}) _nextOccurrence(
    HijriEvent event,
  ) {
    return HijriDates.nextOccurrence(
          today: DateTime.now(),
          offsetDays: _hijriOffset,
          month: event.month,
          day: event.day,
        ) ??
        (gregorian: DateTime.now(), hijriYear: 0, daysUntil: 0);
  }

  int _daysUntil(HijriEvent event) => _nextOccurrence(event).daysUntil;

  String _formatGregorian(AppLocalizations l10n, DateTime dt) =>
      l10n.hijriGregorianDate(
        dt.day,
        LocaleFormat.monthName(l10n, dt.month),
        dt.year,
      );

  Future<void> _saveCalendarPref(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is int) await prefs.setInt(key, value);
  }
}
