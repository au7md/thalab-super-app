part of 'main.dart';

class RafiqTab extends StatefulWidget {
  const RafiqTab({super.key});

  @override
  State<RafiqTab> createState() => _RafiqTabState();
}

class _RafiqTabState extends State<RafiqTab> {
  int _lastMushafPage = 1;
  int _hijriOffset = 0;
  String _locationName = offlineCityPresets.first.labelAr;
  PrayerTimes? _prayerTimes;
  Timer? _liveTimer;
  String _userName = '';
  int _tasbihCurrent = 0;
  int _tasbihTarget = 33;
  int _adhkarDoneCount = 0;
  int _adhkarTotal = 0;

  @override
  void initState() {
    super.initState();
    _refreshWidgets();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      final now = DateTime.now();
      final todayDash = '${now.year}-${now.month}-${now.day}';
      final adhkarDate = p.getString('adhkar_progress_date');
      final doneToday = adhkarDate == todayDash &&
          (p.getInt('adhkar_completed_today') ?? 0) > 0;
      setState(() {
        _userName = (p.getString('user_name') ?? '').trim();
        // حالة أذكار اليوم تُقرأ في _refreshWidgets بعدّاد القسم الحالي.
        if (doneToday) _refreshWidgets();
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(OnboardingState.permFlowKey) ?? false)) {
        _askNotificationPermissions();
      }
    });
    _startTimer();
    MainShellScreen.tabIndex.addListener(_onShellTab);
  }

  /// عدّاد الصلاة القادمة: يتحدّث كل ثانية فقط عندما يكون تبويب رفيق ظاهراً وغير مغطّى بشاشة أخرى.
  void _startTimer() {
    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      setState(() {});
    });
  }

  void _onShellTab() {
    if (MainShellScreen.tabIndex.value == 0) {
      _startTimer();
      if (mounted) setState(() {});
    } else {
      _liveTimer?.cancel();
      _liveTimer = null;
    }
  }

  @override
  void dispose() {
    MainShellScreen.tabIndex.removeListener(_onShellTab);
    _liveTimer?.cancel();
    super.dispose();
  }

  Future<void> _askNotificationPermissions() async {
    final svc = RafiqNotificationsService.instance;
    final granted = await svc.requestPermissionsFromUi();
    if (!mounted) return;
    if (!granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).rafiqHomeEnableNotificationsSnack,
          ),
        ),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('exact_alarm_asked_v1') ?? false)) {
      await prefs.setBool('exact_alarm_asked_v1', true);
      if (!await svc.canScheduleExactAlarms()) {
        await svc.requestExactAlarmPermission();
      }
    }
  }

  Future<void> _refreshWidgets() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng = prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final locLabel =
        prefs.getString('saved_loc_name') ?? offlineCityPresets.first.labelAr;

    final params = prayerParamsFor(lat, lng);
    final pt = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(DateTime.now()),
      params,
    );

    RafiqNotificationsService.instance.syncAllScheduledNotifications(
      lat: lat,
      lng: lng,
      params: params,
    );

    final timelyKey = _timelyCategoryKey(pt);
    final timelyCat =
        adhkarCategories().where((c) => c.key == timelyKey).firstOrNull;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    if (!mounted) return;
    setState(() {
      _lastMushafPage = prefs.getInt('quran_last_page') ?? 1;
      _tasbihTarget =
          (prefs.getInt('tasbih_custom_target') ?? 33).clamp(1, 100000);
      final savedCurrent = prefs.getInt('tasbih_current') ?? 0;
      _tasbihCurrent = (savedCurrent < 0 || savedCurrent >= _tasbihTarget)
          ? 0
          : savedCurrent;
      _adhkarTotal = timelyCat?.items.length ?? 0;
      _adhkarDoneCount = (prefs.getInt('adhkar_v2_${timelyKey}_$dateKey') ?? 0)
          .clamp(0, _adhkarTotal);
      _hijriOffset = prefs.getInt('hijri_day_offset') ?? 0;
      _locationName = locLabel;
      _prayerTimes = pt;
    });
  }

  Future<void> _open(Widget screen) async {
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _refreshWidgets();
  }

  String _timelyCategoryKey(PrayerTimes? pt) {
    final now = DateTime.now();
    if (pt != null) {
      for (final time in [pt.fajr, pt.dhuhr, pt.asr, pt.maghrib, pt.isha]) {
        final diff = now.difference(time);
        if (diff.inMinutes >= 0 && diff.inMinutes <= 30) return 'salah';
      }
    }
    final hour = now.hour;
    if (hour >= 4 && hour < 7) return 'istiqaz';
    if (hour >= 7 && hour < 15) return 'sabah';
    if (hour >= 15 && hour < 20) return 'masaa';
    return 'nawm';
  }

  ({
    String title,
    String subtitle,
    String badge,
    IconData icon,
    String categoryKey,
    List<Color> gradient,
  }) _getTimelyDhikrVisual() {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final pt = _prayerTimes;

    if (pt != null) {
      final fardList = [
        (Prayer.fajr, pt.fajr),
        (Prayer.dhuhr, pt.dhuhr),
        (Prayer.asr, pt.asr),
        (Prayer.maghrib, pt.maghrib),
        (Prayer.isha, pt.isha),
      ];
      for (final fard in fardList) {
        final diff = now.difference(fard.$2);
        if (diff.inMinutes >= 0 && diff.inMinutes <= 30) {
          return (
            title: l10n.rafiqHomeTimelyAfterPrayerTitle,
            subtitle: l10n.rafiqHomeTimelyAfterPrayerSubtitle(
              _prayerName(fard.$1),
            ),
            badge: l10n.rafiqHomeTimelyAfterPrayerBadge,
            icon: Icons.verified_rounded,
            categoryKey: 'salah',
            gradient: const [Color(0xFF3E4636), Color(0xFF5F6B52)],
          );
        }
      }
    }

    // العناوين عناوين أقسام الأذكار نفسها؛ الأذكار المقتبسة في
    // الأوصاف تبقى عربية في الواجهتين (نص ديني لا واجهة).
    final hour = now.hour;
    if (hour >= 4 && hour < 7) {
      return (
        title: l10n.adhkarCatIstiqazTitle,
        subtitle: l10n.rafiqHomeTimelyWakingSubtitle,
        badge: l10n.rafiqHomeTimelyWakingBadge,
        icon: Icons.wb_twilight_rounded,
        categoryKey: 'istiqaz',
        gradient: const [Color(0xFF8A2E14), Color(0xFFC65B3C)],
      );
    } else if (hour >= 7 && hour < 12) {
      return (
        title: l10n.adhkarCatSabahTitle,
        subtitle: l10n.rafiqHomeTimelyMorningSubtitle,
        badge: l10n.rafiqHomeTimelyMorningBadge,
        icon: Icons.wb_sunny_rounded,
        categoryKey: 'sabah',
        gradient: const [Color(0xFFD97706), Color(0xFFD59A2A)],
      );
    } else if (hour >= 15 && hour < 20) {
      return (
        title: l10n.adhkarCatMasaaTitle,
        subtitle: l10n.rafiqHomeTimelyEveningSubtitle,
        badge: l10n.rafiqHomeTimelyEveningBadge,
        icon: Icons.nights_stay_rounded,
        categoryKey: 'masaa',
        gradient: const [Color(0xFF7C2D12), Color(0xFFC2410C)],
      );
    } else if (hour >= 20 || hour < 4) {
      return (
        title: l10n.adhkarCatNawmTitle,
        subtitle: l10n.rafiqHomeTimelySleepSubtitle,
        badge: l10n.rafiqHomeTimelySleepBadge,
        icon: Icons.bedtime_rounded,
        categoryKey: 'nawm',
        gradient: const [Color(0xFF211E1A), Color(0xFF493629)],
      );
    } else {
      return (
        title: l10n.rafiqHomeTimelyMiddayShort,
        subtitle: l10n.rafiqHomeTimelyMiddaySubtitle,
        badge: l10n.rafiqHomeTimelyMiddayBadge,
        icon: Icons.self_improvement_rounded,
        categoryKey: 'sabah',
        gradient: [Color(0xFFB45309), ThalabTheme.foxOrange],
      );
    }
  }

  String _prayerName(Prayer p) {
    final l10n = AppLocalizations.of(context);
    switch (p) {
      case Prayer.fajr:
      case Prayer.none:
        return l10n.prayerFajr;
      case Prayer.sunrise:
        return l10n.prayerSunrise;
      case Prayer.dhuhr:
        return l10n.prayerDhuhr;
      case Prayer.asr:
        return l10n.prayerAsr;
      case Prayer.maghrib:
        return l10n.prayerMaghrib;
      case Prayer.isha:
        return l10n.prayerIsha;
    }
  }

  String _formatTime(DateTime? dt, {bool withPeriod = true}) {
    if (dt == null) return '--:--';
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final l10n = AppLocalizations.of(context);
    final period = dt.hour >= 12 ? l10n.rafiqHomePm : l10n.rafiqHomeAm;
    return withPeriod ? '$h:$m $period' : '$h:$m';
  }

  String _greetingLine() {
    final l10n = AppLocalizations.of(context);
    return _userName.isEmpty
        ? l10n.rafiqHomeGreeting
        : l10n.rafiqHomeGreetingNamed(_userName);
  }

  FoxMood _foxMood() {
    final h = DateTime.now().hour;
    return (h >= 22 || h < 4) ? FoxMood.sleepy : FoxMood.idle;
  }

  /// قسم «أركانك» كما اعتُمد في v11 درجة ب (ورق أبيض وشريط جانبي
  /// ملوّن): المصحف عريض، الأذكار والقبلة زوج، التقويم ورمضان زوج،
  /// رفيقي عريض. ارتفاعات ثابتة ومسافات موحدة، وكل بطاقة بمشهدها.
  Widget _doorsGrid() {
    final l10n = AppLocalizations.of(context);
    final todayH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final coords = _prayerTimes?.coordinates;
    final bearing = coords == null ? 0.0 : Qibla(coords).direction;
    final ramadanDays = ramadanDaysUntil(todayH, _hijriOffset);
    final mushafProgress = (_lastMushafPage / 604).clamp(0.0, 1.0);
    final adhkarProgress = _adhkarTotal == 0
        ? 0.0
        : (_adhkarDoneCount / _adhkarTotal).clamp(0.0, 1.0);
    final surahNum =
        quran.getPageData(_lastMushafPage.clamp(1, 604)).first['surah'] as int;
    final surahName = Localizations.localeOf(context).languageCode == 'ar'
        ? quran.getSurahNameArabic(surahNum)
        : quran.getSurahName(surahNum);
    final timely = _getTimelyDhikrVisual();

    final mushaf = _RafiqDoor(
      index: 0,
      kind: _DoorKind.mushaf,
      title: l10n.rafiqHomeTileMushaf,
      subtitle: l10n.rafiqHomeMushafSurahSub(surahName),
      accent: const Color(0xFF7A9A63),
      icon: Icons.menu_book_rounded,
      iconColor: const Color(0xFF5D7A4E),
      progress: mushafProgress,
      trailing: l10n.rafiqHomePageLabel('$_lastMushafPage'),
      wide: true,
      onTap: () => _open(const QuranScreen()),
    );
    final adhkar = _RafiqDoor(
      index: 1,
      kind: _DoorKind.adhkar,
      title: l10n.rafiqHomeTileAdhkar,
      subtitle: timely.title,
      accent: const Color(0xFFF36B21),
      icon: Icons.layers_rounded,
      iconColor: const Color(0xFFF36B21),
      progress: adhkarProgress,
      ringDone: _adhkarDoneCount,
      ringTotal: _adhkarTotal,
      onTap: () => _open(const AdhkarHubScreen()),
    );
    final qibla = _RafiqDoor(
      index: 2,
      kind: _DoorKind.qibla,
      title: l10n.rafiqHomeTileQibla,
      subtitle: '${bearing.round()}° ${_cardinalArabic(bearing)}',
      accent: const Color(0xFF2E7D74),
      icon: Icons.explore_rounded,
      iconColor: const Color(0xFF2E7D74),
      progress: (bearing % 360) / 360,
      bearing: bearing,
      onTap: () => _open(const QiblaScreen()),
    );
    final calendar = _RafiqDoor(
      index: 3,
      kind: _DoorKind.calendar,
      title: l10n.rafiqHomeTileCalendar,
      subtitle: l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear),
      accent: const Color(0xFF4A68A8),
      icon: Icons.calendar_month_rounded,
      iconColor: const Color(0xFF4A68A8),
      progress: (todayH.hDay / 30).clamp(0.0, 1.0),
      hijriDay: todayH.hDay,
      onTap: () => _open(const HijriEventsScreen()),
    );
    final ramadan = _RafiqDoor(
      index: 4,
      kind: _DoorKind.ramadan,
      title: l10n.moreToolRamadanTitle,
      subtitle: todayH.hMonth == ramadanMonth
          ? l10n.ramadanCardValueDay(todayH.hDay)
          : (ramadanDays == 0
              ? l10n.ramadanToday
              : l10n.rafiqHomeRamadanRemaining(ramadanDays)),
      accent: const Color(0xFFC9A24B),
      icon: Icons.nightlight_round,
      iconColor: const Color(0xFF9A7414),
      progress: todayH.hMonth == ramadanMonth
          ? (todayH.hDay / 30).clamp(0.0, 1.0)
          : (1 - ramadanDays / 354).clamp(0.0, 1.0),
      onTap: () => _open(const RamadanModeScreen()),
    );
    final rafiqi = _RafiqDoor(
      index: 5,
      kind: _DoorKind.rafiqi,
      title: l10n.rafiqHomeTileRafiqi,
      subtitle: l10n.rafiqHomeRafiqiValue,
      accent: const Color(0xFF8A6A4A),
      icon: Icons.eco_rounded,
      iconColor: const Color(0xFF5D7A4E),
      progress: (mushafProgress + adhkarProgress) / 2,
      trailing: l10n.rafiqHomeYourDay,
      wide: true,
      onTap: () => _open(const RafiqiScreen()),
    );

    return Column(
      children: [
        mushaf,
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: adhkar),
            const SizedBox(width: 9),
            Expanded(child: qibla),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: calendar),
            const SizedBox(width: 9),
            Expanded(child: ramadan),
          ],
        ),
        const SizedBox(height: 9),
        rafiqi,
      ],
    );
  }

  /// ويدجتا الأذكار والسبحة كما اعتُمدتا في v11: ٥٦ ارتفاعًا، مقاس
  /// واحد جنب بعض وباينتان بالكامل في الشاشة.
  Widget _liveWidgets() {
    final l10n = AppLocalizations.of(context);
    final timely = _getTimelyDhikrVisual();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget mini({
      required Color bg,
      required Color iconBg,
      required String small,
      required String title,
      required String state,
      required Color stateColor,
      required String button,
      required Color buttonBg,
      required VoidCallback onTap,
    }) {
      return PressableScale(
        semanticLabel: '$title${l10n.commonSemanticSeparator}$state',
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration:
                    BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: const Icon(
                  Icons.radio_button_checked_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      small,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.3,
                        color:
                            isDark ? Colors.white60 : const Color(0xFF8A6A4A),
                      ),
                    ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                        color: isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    state,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      color: stateColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: buttonBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      button,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: mini(
            bg: isDark ? const Color(0xFF3A2417) : const Color(0xFFFDE9D8),
            iconBg: const Color(0xFFF36B21),
            small: l10n.rafiqHomeNowTime,
            title: timely.title,
            state: l10n.rafiqHomeCountOf('$_adhkarDoneCount', '$_adhkarTotal'),
            stateColor: const Color(0xFFB83A18),
            button: l10n.rafiqHomeContinueShort,
            buttonBg: const Color(0xFFF36B21),
            onTap: () => _open(
              AdhkarHubScreen(initialCategoryKey: timely.categoryKey),
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: mini(
            bg: isDark ? const Color(0xFF2A2138) : const Color(0xFFE9E2FB),
            iconBg: const Color(0xFF7A5AF5),
            small: l10n.rafiqHomeQuickTasbih,
            title: l10n.rafiqHomeTileTasbeeh,
            state: l10n.rafiqHomeCountOf('$_tasbihCurrent', '$_tasbihTarget'),
            stateColor: const Color(0xFF5B45B8),
            button: l10n.rafiqHomeOpenShort,
            buttonBg: const Color(0xFF211A14),
            onTap: () => _open(const TasbihScreen()),
          ),
        ),
      ],
    );
  }

  /// شريط المواقيت الستة تحت ويدجت الصلاة، والقادمة مميزة برتقاليًا.
  Widget _timesRail(PrayerTimes? pt, Prayer nextPrayer) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final entries = <(Prayer, DateTime?)>[
      (Prayer.fajr, pt?.fajr),
      (Prayer.sunrise, pt?.sunrise),
      (Prayer.dhuhr, pt?.dhuhr),
      (Prayer.asr, pt?.asr),
      (Prayer.maghrib, pt?.maghrib),
      (Prayer.isha, pt?.isha),
    ];
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B211B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: const Color(0xFFB83A18).withValues(alpha: 0.06),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: Row(
        children: [
          for (final e in entries)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
                decoration: BoxDecoration(
                  color: e.$1 == nextPrayer
                      ? const Color(0xFFF36B21)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _prayerName(e.$1),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.35,
                          color: e.$1 == nextPrayer
                              ? const Color(0xFFFFE3C2)
                              : const Color(0xFF8A6A4F),
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _formatTime(e.$2, withPeriod: false),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          fontWeight: FontWeight.w900,
                          color: e.$1 == nextPrayer
                              ? Colors.white
                              : (isDark
                                  ? FoxBrand.nightInk
                                  : const Color(0xFF241A12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// اتجاه القبلة بالعربي (8 جهات) من الزاوية بالدرجات عن الشمال.
  String _cardinalArabic(double deg) {
    final l10n = AppLocalizations.of(context);
    final names = [
      l10n.rafiqHomeDirN,
      l10n.rafiqHomeDirNE,
      l10n.rafiqHomeDirE,
      l10n.rafiqHomeDirSE,
      l10n.rafiqHomeDirS,
      l10n.rafiqHomeDirSW,
      l10n.rafiqHomeDirW,
      l10n.rafiqHomeDirNW,
    ];
    final norm = ((deg % 360) + 360) % 360;
    return names[((norm + 22.5) / 45).floor() % 8];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = FoxBrand.forSection(FoxSection.rafiq);
    final now = DateTime.now();
    final todayH = HijriCalendar.fromDate(
      now.add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final hijriFullText = l10n.rafiqHomeHijriDate(
      todayH.hDay,
      monthName,
      todayH.hYear,
    );
    final gregorianText =
        '${LocaleFormat.weekdayName(l10n, now.weekday)} ${now.day} '
        '${LocaleFormat.monthName(l10n, now.month)} ${now.year}';
    final pt = _prayerTimes;
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = tomorrowFajr(pt, now);
    }
    final remaining =
        nextTime != null ? nextTime.difference(now) : Duration.zero;
    final remHours = remaining.inHours.clamp(0, 23).toString();
    final remMins =
        (remaining.inMinutes % 60).clamp(0, 59).toString().padLeft(2, '0');
    final remSecs =
        (remaining.inSeconds % 60).clamp(0, 59).toString().padLeft(2, '0');

    return ColoredBox(
      color: palette.backgroundFor(isDark ? Brightness.dark : Brightness.light),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF17130F), Color(0xFF211912)]
                : const [Color(0xFFFFF9F1), Color(0xFFFBF2E4)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
          children: [
            // الرأس كما في v11 ب: جرس، تحية في النص وتحتها جملة
            // «صباحك عطر بذكر الله» بدل تكرار الموقع، ثم الثعلب.
            FadeSlideIn(
              child: SizedBox(
                height: 42,
                child: Row(
                  children: [
                    SizedBox(
                      width: ThalabTouch.min,
                      height: 42,
                      child: Center(
                        child: FoxMascot(
                          size: 42,
                          mood: _foxMood(),
                          showBadge: false,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _greetingLine(),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.35,
                                fontWeight: FontWeight.w900,
                                color: isDark
                                    ? FoxBrand.nightInk
                                    : FoxBrand.charcoal,
                              ),
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              l10n.rafiqHomeGreetingSub,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.35,
                                color: isDark
                                    ? Colors.white60
                                    : const Color(0xFF8A6A4A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    PressableScale(
                      semanticLabel: l10n.notifHubTitle,
                      onTap: () => _open(const NotificationsHubScreen()),
                      child: SizedBox(
                        width: ThalabTouch.min,
                        height: 42,
                        child: Center(
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF2B211B)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(13),
                              boxShadow: isDark
                                  ? const []
                                  : [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.06),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: ThemeController.instance.accent.value
                                      .primaryOnSurface(isDark),
                                  size: 20,
                                ),
                                PositionedDirectional(
                                  start: 8,
                                  top: 7,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF36B21),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),

            // ويدجت الصلاة الليلية المضغوطة: عدّاد حي والتاريخان،
            // بلا جرس وبلا خط مواقيت داخلي وبلا تنبيه قبلي.
            FadeSlideIn(
              delay: const Duration(milliseconds: 60),
              child: PressableScale(
                semanticLabel:
                    '${l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer))}'
                    '${l10n.commonSemanticSeparator}'
                    '${l10n.rafiqHomeRemainingToAdhan} '
                    '$remHours:$remMins:$remSecs',
                onTap: () => _open(const PrayerTimesScreen()),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color(0xFF17122B),
                        Color(0xFF2B1B4D),
                        Color(0xFF4A2418),
                      ],
                      stops: [0, 0.55, 1],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2B1B4D).withValues(alpha: 0.24),
                        blurRadius: 26,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      const PositionedDirectional(
                        start: 15,
                        top: 2,
                        child: _AlivePulse(
                          phase: 0.2,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.star_rounded,
                                  size: 10, color: Color(0xFFFFD98A)),
                              SizedBox(width: 5),
                              Icon(Icons.circle,
                                  size: 3, color: Color(0xFFFFD98A)),
                              SizedBox(width: 5),
                              Icon(Icons.star_rounded,
                                  size: 10, color: Color(0xFFFFD98A)),
                            ],
                          ),
                        ),
                      ),
                      const PositionedDirectional(
                        end: 15,
                        top: -6,
                        child: _AlivePulse(
                          phase: 0.65,
                          float: 2.5,
                          child: Icon(
                            Icons.nightlight_round,
                            size: 22,
                            color: Color(0xFFFFD98A),
                          ),
                        ),
                      ),
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 12,
                                  color: Color(0xFFFFD98A),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    resolveLocationLabel(l10n, _locationName),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer)),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              height: 1.35,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$remHours:$remMins:$remSecs',
                              textDirection: TextDirection.ltr,
                              maxLines: 1,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 31,
                                height: 1.12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          Text(
                            l10n.rafiqHomeUntilAdhan(
                              _prayerName(nextPrayer),
                              _formatTime(nextTime),
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFFFE2C4),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.11),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$hijriFullText  •  $gregorianText',
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            _timesRail(pt, nextPrayer),
            const SizedBox(height: 7),
            _liveWidgets(),
            const SizedBox(height: 9),
            // خط هامش خفيف بمعيّنة ذهبية صغيرة كما في v11.
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 1,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Color(0xFFD9C3A5),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Transform.rotate(
                  angle: 0.7853981633974483,
                  child: Container(
                    width: 5,
                    height: 5,
                    color: const Color(0xFFC9A24B),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 1,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Color(0xFFD9C3A5),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    l10n.rafiqHomeArkanak,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                    ),
                  ),
                ),
                Text(
                  l10n.rafiqHomeArkanakSub,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isDark ? Colors.white60 : const Color(0xFF8A6A4A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            _doorsGrid(),
          ],
        ),
      ),
    );
  }
}

enum _DoorKind { mushaf, adhkar, qibla, calendar, ramadan, rafiqi }

/// بطاقة «أركانك» درجة ب: ورق أبيض، شريط جانبي ملوّن، ومشهد خاص
/// بكل ركن. العريضة ٦٤ ارتفاعًا والزوجية ٧٢ كما في التصميم المعتمد.
class _RafiqDoor extends StatelessWidget {
  final int index;
  final _DoorKind kind;
  final String title;
  final String subtitle;
  final Color accent;
  final IconData icon;
  final Color iconColor;
  final double progress;
  final String? trailing;
  final bool wide;
  final int ringDone;
  final int ringTotal;
  final int hijriDay;
  final double bearing;
  final VoidCallback onTap;
  const _RafiqDoor({
    required this.index,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.icon,
    required this.iconColor,
    required this.progress,
    required this.onTap,
    this.trailing,
    this.wide = false,
    this.ringDone = 0,
    this.ringTotal = 0,
    this.hijriDay = 1,
    this.bearing = 0,
  });

  Widget _scene(BuildContext context, bool isDark) {
    final sceneBg = isDark ? const Color(0xFF3A2C20) : const Color(0xFFF7EFE2);
    switch (kind) {
      case _DoorKind.adhkar:
        return SizedBox(
          width: 42,
          height: 42,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: CircularProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  strokeWidth: 4.5,
                  backgroundColor: const Color(0xFFF3D9C2),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFF36B21),
                  ),
                ),
              ),
              Container(
                width: 33,
                height: 33,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2B211B)
                      : const Color(0xFFFFFAF3),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      text: '$ringDone',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFB83A18),
                      ),
                      children: [
                        TextSpan(
                          text: '/$ringTotal',
                          style: const TextStyle(
                            fontSize: 8,
                            color: Color(0xFF8A6A4A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case _DoorKind.calendar:
        final todayCell = (hijriDay - 1).clamp(0, 11);
        return Container(
          width: 44,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: sceneBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [
              for (var i = 0; i < 12; i++)
                Container(
                  width: 5.75,
                  height: i == todayCell ? 11 : 7,
                  margin: EdgeInsets.only(top: i == todayCell ? 0 : 2),
                  decoration: BoxDecoration(
                    color: i == todayCell
                        ? const Color(0xFF4A68A8)
                        : const Color(0xFFC7D4EE),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  alignment: Alignment.center,
                  child: i == todayCell
                      ? FittedBox(
                          child: Text(
                            '$hijriDay',
                            style: const TextStyle(
                              fontSize: 7,
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : null,
                ),
            ],
          ),
        );
      case _DoorKind.rafiqi:
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 5; i++) ...[
                  if (i > 0)
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) => Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (var d = 0; d < (c.maxWidth / 7).floor(); d++)
                              Container(
                                width: 3,
                                height: 2,
                                color: const Color(0xFFCBB894),
                              ),
                          ],
                        ),
                      ),
                    ),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: i < 2
                          ? const Color(0xFF7A9A63)
                          : i == 2
                              ? const Color(0xFFF36B21)
                              : const Color(0xFFD8CBB4),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: i == 2
                          ? [
                              BoxShadow(
                                color: const Color(0xFFF36B21)
                                    .withValues(alpha: 0.18),
                                blurRadius: 0,
                                spreadRadius: 4,
                              ),
                            ]
                          : const [],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      case _DoorKind.qibla:
        return Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const RadialGradient(
              colors: [Color(0xFFFFFDF8), Color(0xFFE3EFE9)],
            ),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFBFD8CF)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2E7D74).withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: CustomPaint(painter: _QiblaCompassPainter(bearing)),
        );
      case _DoorKind.mushaf:
      case _DoorKind.ramadan:
        return Container(
          width: kind == _DoorKind.mushaf ? 46 : 42,
          height: 42,
          decoration: BoxDecoration(
            color: sceneBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, color: iconColor, size: 24),
              if (kind == _DoorKind.ramadan) ...[
                const PositionedDirectional(
                  end: 6,
                  top: 4,
                  child: Icon(Icons.star_rounded,
                      size: 8, color: Color(0xFFC9A24B)),
                ),
                const PositionedDirectional(
                  start: 5,
                  bottom: 5,
                  child: Icon(Icons.star_rounded,
                      size: 8, color: Color(0xFFC9A24B)),
                ),
              ],
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    return FadeSlideIn(
      delay: Duration(milliseconds: 80 + index * 45),
      child: PressableScale(
        semanticLabel: '$title${l10n.commonSemanticSeparator}$subtitle',
        onTap: onTap,
        child: Container(
          height: wide ? 58 : 64,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: isDark
                  ? const [Color(0xFF2B211B), Color(0xFF33261C)]
                  : [const Color(0xFFFFFDF8), accent.withValues(alpha: 0.07)],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: isDark
                ? const []
                : [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.10),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : const Color(0xFFEADFCE),
            ),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: 0,
                top: 10,
                bottom: 10,
                child: Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadiusDirectional.only(
                      topEnd: Radius.circular(4),
                      bottomEnd: Radius.circular(4),
                    ),
                  ),
                ),
              ),
              if (kind == _DoorKind.mushaf)
                PositionedDirectional(
                  end: 26,
                  top: 0,
                  child: ClipPath(
                    clipper: _RibbonClipper(),
                    child: Container(
                      width: 10,
                      height: 30,
                      color: const Color(0xFFC9A24B).withValues(alpha: 0.85),
                    ),
                  ),
                ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                child: Row(
                  children: [
                    if (kind != _DoorKind.rafiqi) ...[
                      _AlivePulse(
                        phase: index * 0.17,
                        float: 1.6,
                        child: _scene(context, isDark),
                      ),
                      const SizedBox(width: 9),
                    ],
                    Expanded(
                      flex: kind == _DoorKind.rafiqi ? 0 : 1,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? FoxBrand.nightInk
                                  : FoxBrand.charcoal,
                            ),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.4,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF6F5A44),
                            ),
                          ),
                          if (kind == _DoorKind.mushaf) ...[
                            const SizedBox(height: 3),
                            SizedBox(
                              width: 150,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: progress.clamp(0.0, 1.0),
                                  minHeight: 4,
                                  backgroundColor:
                                      Colors.black.withValues(alpha: 0.08),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF7A9A63),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (kind == _DoorKind.rafiqi) _scene(context, isDark),
                    if (trailing != null)
                      Text(
                        trailing!,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF5D7A4E),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RibbonClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height * 0.78)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_RibbonClipper oldClipper) => false;
}

/// نبض حي هادئ: طفو ولمعان خفيفان يجعلان الشاشة تتنفس بدل
/// الجمود، ويقف تمامًا مع تقليل الحركة من النظام.
class _AlivePulse extends StatefulWidget {
  final Widget child;
  final double phase;
  final double float;
  const _AlivePulse({
    required this.child,
    this.phase = 0,
    this.float = 1.2,
  });
  @override
  State<_AlivePulse> createState() => _AlivePulseState();
}

class _AlivePulseState extends State<_AlivePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
      value: widget.phase % 1,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, (t - 0.5) * 2 * widget.float),
          child: Transform.scale(
            scale: 1 + (t - 0.5) * 0.045,
            child: Opacity(opacity: 0.92 + t * 0.08, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// بوصلة قبلة مرسومة: حلقة بدرجات وجهات وإبرة برتقالية على
/// اتجاه القبلة الحقيقي ومربع كعبة صغير عند طرفها.
class _QiblaCompassPainter extends CustomPainter {
  final double bearing;
  const _QiblaCompassPainter(this.bearing);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 3;
    final tick = Paint()
      ..color = const Color(0xFF2E7D74).withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i * 3.141592653589793 / 6;
      final inner = i % 3 == 0 ? radius - 5 : radius - 3;
      canvas.drawLine(
        center + Offset(inner * _cos(a), inner * _sin(a)),
        center + Offset(radius * _cos(a), radius * _sin(a)),
        tick,
      );
    }
    // شمال: نقطة حمراء صغيرة أعلى الحلقة.
    canvas.drawCircle(
      center + const Offset(0, -1) * (radius - 1),
      2.2,
      Paint()..color = const Color(0xFFC0392B),
    );
    final rad = (bearing - 90) * 3.141592653589793 / 180;
    final dir = Offset(_cos(rad), _sin(rad));
    final needle = Path()
      ..moveTo(
          center.dx + dir.dx * (radius - 6), center.dy + dir.dy * (radius - 6))
      ..lineTo(center.dx - dir.dy * 4, center.dy + dir.dx * 4)
      ..lineTo(center.dx - dir.dx * 7, center.dy - dir.dy * 7)
      ..lineTo(center.dx + dir.dy * 4, center.dy - dir.dx * 4)
      ..close();
    canvas.drawPath(needle, Paint()..color = const Color(0xFFF36B21));
    canvas.drawCircle(center, 3, Paint()..color = const Color(0xFF211A14));
    canvas.drawCircle(center, 1.4, Paint()..color = Colors.white);
    // الكعبة: مربع داكن بشريط ذهبي عند طرف الإبرة.
    final kaaba = center + dir * (radius - 7);
    canvas.save();
    canvas.translate(kaaba.dx, kaaba.dy);
    canvas.rotate(rad + 3.141592653589793 / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4, -3.5, 8, 7),
        const Radius.circular(1),
      ),
      Paint()..color = const Color(0xFF211A14),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-4, -2.2, 8, 1.6),
      Paint()..color = const Color(0xFFC9A24B),
    );
    canvas.restore();
  }

  double _cos(double a) => _trig(a, true);
  double _sin(double a) => _trig(a, false);
  double _trig(double a, bool cos) {
    // تجنب استيراد dart:math في ملف part: متسلسلة تايلور بعد
    // اختزال الزاوية تكفي لدقة رسم أيقونة صغيرة.
    var x = a % (2 * 3.141592653589793);
    if (x > 3.141592653589793) x -= 2 * 3.141592653589793;
    if (!cos) x = 3.141592653589793 / 2 - x;
    var term = 1.0;
    var sum = 1.0;
    for (var i = 1; i <= 8; i++) {
      term *= -x * x / ((2 * i - 1) * (2 * i));
      sum += term;
    }
    return sum;
  }

  @override
  bool shouldRepaint(_QiblaCompassPainter old) => old.bearing != bearing;
}

class MediaTab extends StatelessWidget {
  const MediaTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const GalleryScreen();
  }
}

class MusicTab extends StatelessWidget {
  const MusicTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const MusicStudioScreen();
  }
}

class MoreToolsTab extends StatelessWidget {
  const MoreToolsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const MoreHubScreen();
  }
}
