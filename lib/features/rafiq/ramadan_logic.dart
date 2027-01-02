part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// حساب الهجري ومفتاح اليوم، تحميل البيانات، التنسيقات، ألوان الكارت، وحفظ التنبيهات.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanLogic on _RamadanModeScreenState {
  HijriCalendar _hijriNow(int offset) =>
      HijriCalendar.fromDate(_now().add(Duration(days: offset)));

  String _dayKey(HijriCalendar h) => 'ramadan_${h.hYear}_${h.hMonth}_${h.hDay}';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    // نفس حصر بقية الشاشات (-2..2): قيمة تالفة/مستعادة كبيرة
    // كانت تنقل حساب رمضان بعيدًا عن أي شهر حقيقي.
    final offset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final savedLat =
        prefs.getDouble('saved_lat') ?? prefs.getDouble('prayer_lat');
    final savedLng =
        prefs.getDouble('saved_lng') ?? prefs.getDouble('prayer_lng');
    final lat = savedLat ?? 30.0444;
    final lng = savedLng ?? 31.2357;
    final params = prayerParamsFor(lat, lng);

    final h = _hijriNow(offset);
    final targetYear = ramadanTargetYear(h);
    final monthLength = ramadanMonthLength(targetYear);
    final start = ramadanStartGregorian(targetYear, offset);
    final coords = Coordinates(lat, lng);
    final timetable = <RamadanDayRow>[
      for (var d = 1; d <= monthLength; d++)
        () {
          final date = DateTime(start.year, start.month, start.day + d - 1);
          final pt = PrayerTimes(coords, DateComponents.from(date), params);
          return (day: d, date: date, imsak: pt.fajr, iftar: pt.maghrib);
        }(),
    ];

    final juzDone =
        (prefs.getStringList('ramadan_juz_done_$targetYear') ??
                const <String>[])
            .map(int.tryParse)
            .whereType<int>()
            .where((j) => j >= 1 && j <= 30)
            .toSet();
    final plan = (prefs.getInt('ramadan_khatma_plan') ?? 1).clamp(1, 2);
    final programByNight = <int, Set<String>>{
      for (var night = 21; night <= 30; night++)
        night:
            (prefs.getStringList('ramadan_program_${targetYear}_$night') ??
                    const <String>[])
                .toSet(),
    };
    if (!mounted) return;
    setState(() {
      _hijriOffset = offset;
      _lat = lat;
      _lng = lng;
      _usingDefaultLocation = savedLat == null || savedLng == null;
      _params = params;
      _timetable = timetable;
      _loadedDayKey = _dayKey(h);
      _juzDone = juzDone;
      _planPerDay = plan;
      _alertWeek = prefs.getBool('ramadan_alert_week') ?? true;
      _alertSighting = prefs.getBool('ramadan_alert_sighting') ?? true;
      _alertSuhoor = prefs.getBool('ramadan_alert_suhoor') ?? true;
      _alertIftar = prefs.getBool('ramadan_alert_iftar') ?? true;
      _alertTaraweeh = prefs.getBool('ramadan_alert_taraweeh') ?? true;
      _wirdReminder = prefs.getBool('notif_quran_wird') ?? true;
      _wirdHour = (prefs.getInt('notif_wird_hour') ?? 20).clamp(0, 23);
      _wirdMin = (prefs.getInt('notif_wird_min') ?? 0).clamp(0, 59);
      _sadaqaReminder = prefs.getBool('ramadan_sadaqa_reminder') ?? true;
      _programByNight = programByNight;
      _programYear = targetYear;
      if (h.hMonth == ramadanMonth && h.hDay >= 21) {
        _selectedNight = h.hDay;
      }
      _loaded = true;
    });
  }

  String _fmt(DateTime t) =>
      MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay.fromDateTime(t));

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  String _fmtFullDate(DateTime d) =>
      MaterialLocalizations.of(context).formatFullDate(d);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _cardBg =>
      _isDark ? ThalabPalette.nightCard : const Color(0xFFFFFDF7);

  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : const Color(0xFFF0DCB8);

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: _cardBg,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: _borderColor),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF965F19).withValues(alpha: 0.08),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );

  String _methodLabel(AppLocalizations l10n) =>
      switch (activeMethodKey(_lat, _lng)) {
        'egyptian' => l10n.methodEgyptian,
        'ummalqura' => l10n.methodUmmAlQura,
        'muslimworldleague' => l10n.methodMuslimWorldLeague,
        'karachi' => l10n.methodKarachi,
        'dubai' => l10n.methodDubai,
        'kuwait' => l10n.methodKuwait,
        'qatar' => l10n.methodQatar,
        'turkey' => l10n.methodTurkey,
        'northamerica' => l10n.methodNorthAmerica,
        _ => activeMethodLabel(l10n, _lat, _lng),
      };

  Future<void> _saveAlert(
    String key,
    bool value,
    void Function(bool) apply,
  ) async {
    setState(() => apply(value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    // الجدولة الفعلية في خدمة الإشعارات، لا مجرد حفظ المفتاح.
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }
}
