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
  int _tasbihRounds = 0;
  bool _adhkarDone = false;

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
        _adhkarDone = doneToday;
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

    if (!mounted) return;
    setState(() {
      _lastMushafPage = prefs.getInt('quran_last_page') ?? 1;
      _tasbihRounds = prefs.getInt('tasbih_rounds') ?? 0;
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
        title: l10n.rafiqHomeTimelyMiddayTitle,
        subtitle: l10n.rafiqHomeTimelyMiddaySubtitle,
        badge: l10n.rafiqHomeTimelyMiddayBadge,
        icon: Icons.self_improvement_rounded,
        categoryKey: 'sabah',
        gradient: [Color(0xFFB45309), ThalabTheme.foxOrange],
      );
    }
  }

  ({
    List<Color> gradient,
    IconData skyIcon,
    String periodBadge,
    Color accentText,
  }) _prayerTheme(Prayer p) {
    switch (p) {
      case Prayer.fajr:
      case Prayer.none:
        return (
          gradient: const [
            Color(0xFF211E1A),
            Color(0xFF2B211B),
            Color(0xFF8A2E14)
          ],
          skyIcon: Icons.wb_twilight_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodFajr,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.sunrise:
      case Prayer.dhuhr:
        return (
          gradient: const [
            Color(0xFF211E1A),
            Color(0xFF2B211B),
            Color(0xFF8A2E14)
          ],
          skyIcon: Icons.wb_sunny_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodMidday,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.asr:
        return (
          gradient: const [
            Color(0xFF211E1A),
            Color(0xFF2B211B),
            Color(0xFF8A2E14)
          ],
          skyIcon: Icons.wb_sunny_outlined,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodAsr,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.maghrib:
        return (
          gradient: const [
            Color(0xFF211E1A),
            Color(0xFF2B211B),
            Color(0xFF8A2E14),
          ],
          skyIcon: Icons.nights_stay_outlined,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodMaghrib,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.isha:
        return (
          gradient: const [
            Color(0xFF211E1A),
            Color(0xFF2B211B),
            Color(0xFF8A2E14)
          ],
          skyIcon: Icons.bedtime_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodIsha,
          accentText: const Color(0xFFE8CF8F),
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

  double _prayerProgress(PrayerTimes? pt, DateTime? nextTime) {
    if (pt == null || nextTime == null) return 0;
    final now = DateTime.now();
    final times = [pt.fajr, pt.sunrise, pt.dhuhr, pt.asr, pt.maghrib, pt.isha];
    DateTime prev = pt.isha.subtract(const Duration(days: 1));
    for (final t in times) {
      if (!t.isAfter(now)) prev = t;
    }
    final total = nextTime.difference(prev).inSeconds;
    if (total <= 0) return 0;
    return (now.difference(prev).inSeconds / total).clamp(0.0, 1.0);
  }

  String _greetingLine() {
    final l10n = AppLocalizations.of(context);
    return _userName.isEmpty
        ? l10n.rafiqHomeGreeting
        : l10n.rafiqHomeGreetingNamed(_userName);
  }

  String _phaseLine() {
    final l10n = AppLocalizations.of(context);
    final h = DateTime.now().hour;
    if (h >= 4 && h < 7) return l10n.rafiqHomePhaseFajr;
    if (h >= 7 && h < 12) return l10n.rafiqHomePhaseMorning;
    if (h >= 12 && h < 15) return l10n.rafiqHomePhaseMidday;
    if (h >= 15 && h < 18) return l10n.rafiqHomePhaseAfternoon;
    if (h >= 18 && h < 21) return l10n.rafiqHomePhaseEvening;
    return l10n.rafiqHomePhaseNight;
  }

  FoxMood _foxMood() {
    final h = DateTime.now().hour;
    return (h >= 22 || h < 4) ? FoxMood.sleepy : FoxMood.idle;
  }

  Widget _sectionTitle(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Row(
        children: [
          if (emoji.isNotEmpty) ...[
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
          ],
          Text(
            text,
            style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: ThemeController.instance.accent.value.primaryOnSurface(
                    Theme.of(context).brightness == Brightness.dark)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFD59A2A).withValues(alpha: 0.55),
                    const Color(0xFFD59A2A).withValues(alpha: 0.0),
                  ],
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// أبواب رفيق الستة فقط: مصحف، أذكار، سبحة، قبلة، تقويم، رمضان.
  Widget _tilesGrid() {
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
    final timely = _getTimelyDhikrVisual();
    final ramadanDays = ramadanDaysUntil(todayH, _hijriOffset);

    final tiles = <_RafiqGridTile>[
      _RafiqGridTile(
        index: 0,
        title: l10n.rafiqHomeTileMushaf,
        value: '$_lastMushafPage',
        subtitle: l10n.rafiqHomeOfPages(604),
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF5F6B52),
        onTap: () => _open(const QuranScreen()),
      ),
      _RafiqGridTile(
        index: 1,
        title: l10n.rafiqHomeTileAdhkar,
        value: _adhkarDone
            ? l10n.rafiqHomeAdhkarDone
            : l10n.rafiqHomeAdhkarNotStarted,
        subtitle: timely.title,
        icon: timely.icon,
        color: const Color(0xFFD59A2A),
        onTap: () => _open(const AdhkarHubScreen()),
      ),
      _RafiqGridTile(
        index: 2,
        title: l10n.rafiqHomeTileTasbeeh,
        value: '$_tasbihRounds',
        subtitle: _tasbihRounds == 0
            ? l10n.rafiqHomeTasbeehStartFirst
            : l10n.rafiqHomeTasbeehRoundsDone,
        icon: Icons.radio_button_checked_rounded,
        color: ThalabTheme.foxOrange,
        onTap: () => _open(const TasbihScreen()),
      ),
      _RafiqGridTile(
        index: 3,
        title: l10n.rafiqHomeTileQibla,
        value: '${bearing.round()}°',
        subtitle: _cardinalArabic(bearing),
        icon: Icons.explore_rounded,
        color: const Color(0xFFC65B3C),
        onTap: () => _open(const QiblaScreen()),
      ),
      _RafiqGridTile(
        index: 4,
        title: l10n.rafiqHomeTileCalendar,
        value: '${todayH.hDay}',
        subtitle: l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear),
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFF78836A),
        onTap: () => _open(const HijriEventsScreen()),
      ),
      _RafiqGridTile(
        index: 5,
        title: l10n.ramadanTitle,
        value: todayH.hMonth == ramadanMonth
            ? l10n.ramadanCardValueDay(todayH.hDay)
            : (ramadanDays == 0
                ? l10n.ramadanToday
                : l10n.ramadanCardDaysValue(ramadanDays)),
        subtitle: todayH.hMonth == ramadanMonth || ramadanDays == 0
            ? l10n.ramadanKareem
            : l10n.ramadanCardUntilStart,
        icon: Icons.nightlight_round,
        color: FoxBrand.ember,
        onTap: () => _open(const RamadanModeScreen()),
      ),
    ];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 10,
      childAspectRatio: 0.82,
      children: tiles,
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
    final todayH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: _hijriOffset)),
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
    final pt = _prayerTimes;
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = tomorrowFajr(pt, DateTime.now());
    }
    final remaining =
        nextTime != null ? nextTime.difference(DateTime.now()) : Duration.zero;
    final remHours = remaining.inHours.clamp(0, 23).toString().padLeft(2, '0');
    final remMins =
        (remaining.inMinutes % 60).clamp(0, 59).toString().padLeft(2, '0');
    final remSecs =
        (remaining.inSeconds % 60).clamp(0, 59).toString().padLeft(2, '0');
    final prayerProgress = _prayerProgress(pt, nextTime);

    return ColoredBox(
      color: palette.backgroundFor(isDark ? Brightness.dark : Brightness.light),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF17130F), Color(0xFF211912)]
                : const [Color(0xFFFFFAF4), Color(0xFFFFF2E6)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 132),
          children: [
            // رأس رفيق: الهوية والتاريخ والموقع فقط.
            FadeSlideIn(
              child: Row(
                children: [
                  FoxMascot(size: 48, mood: _foxMood(), showBadge: false),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greetingLine(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color:
                                isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _phaseLine(),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? const Color(0xFFE5A477)
                                : FoxBrand.ember,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Icon(Icons.calendar_today_rounded,
                    size: 13, color: isDark ? Colors.white60 : FoxBrand.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hijriFullText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white70 : FoxBrand.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.location_on_outlined,
                    size: 13, color: isDark ? Colors.white60 : FoxBrand.muted),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    resolveLocationLabel(l10n, _locationName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white70 : FoxBrand.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),

            // بطاقة الصلاة القادمة: اللون البرتقالي/النحاسي هو نقطة التركيز.
            FadeSlideIn(
              delay: const Duration(milliseconds: 60),
              child: PressableScale(
                semanticLabel:
                    '${l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer))}'
                    '${l10n.commonSemanticSeparator}'
                    '${l10n.rafiqHomeAdhanAt(_formatTime(nextTime), _prayerTheme(nextPrayer).periodBadge)}'
                    '${l10n.commonSemanticSeparator}'
                    '${l10n.rafiqHomeRemainingToAdhan} $remHours:$remMins:$remSecs',
                onTap: () => _open(const PrayerTimesScreen()),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color(0xFFB83A18),
                        Color(0xFFE85F20),
                        Color(0xFFF18A3C)
                      ],
                    ),
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: FoxBrand.ember
                            .withValues(alpha: isDark ? 0.20 : 0.24),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      PositionedDirectional(
                        start: -56,
                        top: -70,
                        child: Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                                width: 1.2),
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.rafiqHomeNextPrayer(
                                      _prayerName(nextPrayer)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFFFE8D8),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.17),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.18)),
                                  ),
                                  child: Text(
                                    l10n.rafiqHomeAdhanAt(_formatTime(nextTime),
                                        _prayerTheme(nextPrayer).periodBadge),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  _prayerName(nextPrayer),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 29,
                                    fontWeight: FontWeight.w900,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$remHours:$remMins:$remSecs',
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      color: Color(0xFFFFE9D7),
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  Text(
                                    l10n.rafiqHomeRemainingToAdhan,
                                    style: const TextStyle(
                                        color: Color(0xFFFFD8BF), fontSize: 10),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: prayerProgress),
                              duration: ThalabMotion.effective(
                                  context, ThalabMotion.entrance),
                              curve: ThalabMotion.enter,
                              builder: (_, value, __) =>
                                  LinearProgressIndicator(
                                value: value,
                                minHeight: 4,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.28),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFFFFE7D4)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 9),
                          Row(
                            children: [
                              Icon(Icons.touch_app_rounded,
                                  size: 13,
                                  color: Colors.white.withValues(alpha: 0.8)),
                              const SizedBox(width: 5),
                              Text(
                                resolveLocationLabel(l10n, _locationName),
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.82),
                                    fontSize: 10.5),
                              ),
                              const Spacer(),
                              const Icon(Icons.arrow_back_rounded,
                                  size: 15, color: Colors.white70),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 21),

            _sectionTitle('', l10n.rafiqHomeQuickAccess),
            _tilesGrid(),
          ],
        ),
      ),
    );
  }
}

class _RafiqGridTile extends StatelessWidget {
  final int index;
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _RafiqGridTile(
      {required this.index,
      required this.title,
      required this.value,
      required this.subtitle,
      required this.icon,
      required this.color,
      required this.onTap});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = FoxBrand.forSection(FoxSection.rafiq);
    return FadeSlideIn(
      delay: Duration(milliseconds: 80 + index * 45),
      child: PressableScale(
        semanticLabel:
            '$title${AppLocalizations.of(context).commonSemanticSeparator}$value${AppLocalizations.of(context).commonSemanticSeparator}$subtitle',
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 10, 5, 9),
          decoration: BoxDecoration(
            color: isDark ? palette.surfaceNight : palette.surface,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: isDark ? const Color(0xFF493629) : const Color(0xFFF0E2D5),
            ),
            boxShadow: isDark
                ? const []
                : [
                    BoxShadow(
                      color: FoxBrand.ember.withValues(alpha: 0.045),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: ThalabTouch.min,
                height: ThalabTouch.min,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 7),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? FoxBrand.nightInk : FoxBrand.ink,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? const Color(0xFFE5A477) : FoxBrand.ember,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نبض هادئ للعدّاد كل ثانية؛ يتوقف تمامًا مع تقليل الحركة.
class _CountdownPulse extends StatefulWidget {
  final Widget child;
  const _CountdownPulse({required this.child});
  @override
  State<_CountdownPulse> createState() => _CountdownPulseState();
}

class _CountdownPulseState extends State<_CountdownPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ThalabMotion.reduced(context)) return widget.child;
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1.045)
          .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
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
