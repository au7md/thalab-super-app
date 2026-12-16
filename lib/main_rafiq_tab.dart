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
        title: l10n.rafiqHomeTimelyMiddayTitle,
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

  /// بطاقات «اختصارات حيّة» الست (٢ في الصف) كما اعتُمدت في v5 فكرة ٢:
  /// المصحف، الأذكار، القبلة، التقويم، رمضان، رفيقي (غصن مريمي).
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

    final doors = <_RafiqDoor>[
      _RafiqDoor(
        index: 0,
        title: l10n.rafiqHomeTileMushaf,
        value: '${l10n.rafiqHomeTileMushaf} • $_lastMushafPage',
        subtitle: l10n.rafiqHomeMushafSub,
        icon: Icons.menu_book_rounded,
        bg: const Color(0xFFE9F0DF),
        fg: const Color(0xFF4D6B3A),
        progress: mushafProgress,
        onTap: () => _open(const QuranScreen()),
      ),
      _RafiqDoor(
        index: 1,
        title: l10n.rafiqHomeTileAdhkar,
        value: l10n.rafiqHomeAdhkarAll,
        subtitle: l10n.rafiqHomeAdhkarSub,
        icon: Icons.layers_rounded,
        bg: const Color(0xFFFFE4D1),
        fg: const Color(0xFFC2410C),
        progress: adhkarProgress,
        onTap: () => _open(const AdhkarHubScreen()),
      ),
      _RafiqDoor(
        index: 2,
        title: l10n.rafiqHomeTileQibla,
        value: '${bearing.round()}° ${_cardinalArabic(bearing)}',
        subtitle: l10n.rafiqHomeQiblaReady,
        icon: Icons.explore_rounded,
        bg: const Color(0xFFE0F2F1),
        fg: const Color(0xFF0F766E),
        progress: (bearing % 360) / 360,
        onTap: () => _open(const QiblaScreen()),
      ),
      _RafiqDoor(
        index: 3,
        title: l10n.rafiqHomeTileCalendar,
        value: '${todayH.hDay} $monthName',
        subtitle: l10n.rafiqHomeCalendarSub,
        icon: Icons.calendar_month_rounded,
        bg: const Color(0xFFE8EEFC),
        fg: const Color(0xFF3157A4),
        progress: (todayH.hDay / 30).clamp(0.0, 1.0),
        onTap: () => _open(const HijriEventsScreen()),
      ),
      _RafiqDoor(
        index: 4,
        title: l10n.ramadanTitle,
        value: todayH.hMonth == ramadanMonth
            ? l10n.ramadanCardValueDay(todayH.hDay)
            : (ramadanDays == 0
                ? l10n.ramadanToday
                : l10n.ramadanCardDaysValue(ramadanDays)),
        subtitle: todayH.hMonth == ramadanMonth || ramadanDays == 0
            ? l10n.ramadanKareem
            : l10n.rafiqHomeRamadanSub,
        icon: Icons.nightlight_round,
        bg: const Color(0xFFFFF1CF),
        fg: const Color(0xFF9A6A12),
        progress: todayH.hMonth == ramadanMonth
            ? (todayH.hDay / 30).clamp(0.0, 1.0)
            : (1 - ramadanDays / 354).clamp(0.0, 1.0),
        onTap: () => _open(const RamadanModeScreen()),
      ),
      _RafiqDoor(
        index: 5,
        title: l10n.rafiqHomeTileRafiqi,
        value: l10n.rafiqHomeRafiqiValue,
        subtitle: l10n.rafiqHomeRafiqiSub,
        icon: Icons.eco_rounded,
        bg: const Color(0xFFE9F0DF),
        fg: const Color(0xFF4D6B3A),
        progress: (mushafProgress + adhkarProgress) / 2,
        onTap: () => _open(const RafiqiScreen()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 11) / 2;
        return Wrap(
          spacing: 11,
          runSpacing: 11,
          children: [
            for (final door in doors) SizedBox(width: width, child: door),
          ],
        );
      },
    );
  }

  /// ويدجتا الأذكار والسبحة (زجاج باستيل خفيف — فكرة ٢): نصوص تلتف
  /// ولا تُقصّ، وزر بعرض كامل بارتفاع لمس ٤٤ على الأقل.
  Widget _liveWidgets() {
    final l10n = AppLocalizations.of(context);
    final timely = _getTimelyDhikrVisual();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget widgetCard({
      required List<Color> gradient,
      required Color border,
      required Color iconBg,
      required String small,
      required String title,
      required String state,
      required Color stateColor,
      required double progress,
      required Color barBg,
      required String button,
      required Color buttonBg,
      required IconData icon,
      required VoidCallback onTap,
    }) {
      return PressableScale(
        semanticLabel: '$title${l10n.commonSemanticSeparator}$state',
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 15, 13, 13),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: gradient,
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: border),
          ),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration:
                    BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: Icon(icon, color: Colors.white, size: 23),
              ),
              const SizedBox(height: 5),
              Text(
                small,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: isDark ? Colors.white70 : const Color(0xFF8A6A4F),
                ),
              ),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16.5,
                  height: 1.45,
                  fontWeight: FontWeight.w900,
                  color: isDark ? FoxBrand.nightInk : const Color(0xFF241A12),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                state,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                  color: stateColor,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: barBg,
                  valueColor: AlwaysStoppedAnimation<Color>(stateColor),
                ),
              ),
              const SizedBox(height: 11),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: buttonBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  button,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: widgetCard(
              gradient: isDark
                  ? const [Color(0xFF3A2417), Color(0xFF2B1B12)]
                  : const [Color(0xFFFFF3E6), Color(0xFFFFE0C7)],
              border: const Color(0xFFF6CFAB),
              iconBg: const Color(0xFFF36B21),
              small: l10n.rafiqHomeNowTime,
              title: timely.title,
              state: l10n.rafiqHomeCountOf(
                '$_adhkarDoneCount',
                '$_adhkarTotal',
              ),
              stateColor: const Color(0xFFC2410C),
              progress: _adhkarTotal == 0 ? 0 : _adhkarDoneCount / _adhkarTotal,
              barBg: const Color(0xFFF6CFAB),
              button: l10n.rafiqHomeContinueNow,
              buttonBg: const Color(0xFFF36B21),
              icon: timely.icon,
              onTap: () => _open(
                AdhkarHubScreen(initialCategoryKey: timely.categoryKey),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: widgetCard(
              gradient: isDark
                  ? const [Color(0xFF2A2138), Color(0xFF211A2E)]
                  : const [Color(0xFFF7F0FF), Color(0xFFECE1FF)],
              border: const Color(0xFFDDD0FB),
              iconBg: const Color(0xFF8B5CF6),
              small: l10n.rafiqHomeQuickTasbih,
              title: l10n.rafiqHomeTileTasbeeh,
              state: l10n.rafiqHomeCountOf(
                '$_tasbihCurrent',
                '$_tasbihTarget',
              ),
              stateColor: const Color(0xFF6D4AC8),
              progress: _tasbihCurrent / _tasbihTarget,
              barBg: const Color(0xFFEADFCE),
              button: l10n.rafiqHomeOpenTasbih,
              buttonBg: const Color(0xFF241A12),
              icon: Icons.radio_button_checked_rounded,
              onTap: () => _open(const TasbihScreen()),
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B211B) : Colors.white,
        borderRadius: BorderRadius.circular(22),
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
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: e.$1 == nextPrayer
                      ? const Color(0xFFF36B21)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _prayerName(e.$1),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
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
                          fontSize: 13.5,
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
                : const [Color(0xFFFFF7ED), Color(0xFFFDEEDD)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 132),
          children: [
            // الرأس: الثعلب + التحية والموقع + جرس عام للإشعارات.
            FadeSlideIn(
              child: Row(
                children: [
                  FoxMascot(size: 52, mood: _foxMood(), showBadge: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greetingLine(),
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF8A6A4F),
                          ),
                        ),
                        Text(
                          resolveLocationLabel(l10n, _locationName),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color:
                                isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PressableScale(
                    semanticLabel: l10n.notifHubTitle,
                    onTap: () => _open(const NotificationsHubScreen()),
                    child: Container(
                      width: ThalabTouch.min,
                      height: ThalabTouch.min,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF2B211B) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            color: ThemeController.instance.accent.value
                                .primaryOnSurface(isDark),
                            size: 24,
                          ),
                          PositionedDirectional(
                            start: 12,
                            top: 10,
                            child: Container(
                              width: 9,
                              height: 9,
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
                ],
              ),
            ),
            const SizedBox(height: 14),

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
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF171126),
                        Color(0xFF2C1A2E),
                        Color(0xFF3B2417),
                      ],
                      stops: [0, 0.6, 1],
                    ),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Stack(
                    children: [
                      // نجوم هادئة لا تغطي العدّاد.
                      for (final star in const [
                        (18.0, 10.0),
                        (70.0, 26.0),
                        (150.0, 8.0),
                        (230.0, 30.0),
                        (300.0, 12.0),
                        (40.0, 90.0),
                        (320.0, 96.0),
                      ])
                        PositionedDirectional(
                          start: star.$1,
                          top: star.$2,
                          child: Container(
                            width: 2,
                            height: 2,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD9A8)
                                  .withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.wb_sunny_rounded,
                                    size: 20,
                                    color: Color(0xFFFFB26B),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    l10n.rafiqHomeNextPrayer(
                                      _prayerName(nextPrayer),
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      resolveLocationLabel(
                                        l10n,
                                        _locationName,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$remHours:$remMins:$remSecs',
                              textDirection: TextDirection.ltr,
                              maxLines: 1,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 52,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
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
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.nightlight_round,
                                      size: 14,
                                      color: Color(0xFFFFB26B),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      hijriFullText,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFFB26B),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Text(
                                  gregorianText,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _timesRail(pt, nextPrayer),
            const SizedBox(height: 12),
            _liveWidgets(),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    l10n.rafiqHomeLiveShortcuts,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                    ),
                  ),
                ),
                Text(
                  l10n.rafiqHomeStateNow,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFC2410C),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _doorsGrid(),
          ],
        ),
      ),
    );
  }
}

class _RafiqDoor extends StatelessWidget {
  final int index;
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color bg;
  final Color fg;
  final double progress;
  final VoidCallback onTap;
  const _RafiqDoor({
    required this.index,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pct = (progress.clamp(0.0, 1.0) * 100).round();
    return FadeSlideIn(
      delay: Duration(milliseconds: 80 + index * 45),
      child: PressableScale(
        semanticLabel:
            '$title${AppLocalizations.of(context).commonSemanticSeparator}'
            '$value${AppLocalizations.of(context).commonSemanticSeparator}'
            '$subtitle',
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 128),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B211B) : Colors.white,
            borderRadius: BorderRadius.circular(24),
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
          child: Stack(
            children: [
              PositionedDirectional(
                end: -46,
                top: -52,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    color: bg.withValues(alpha: isDark ? 0.25 : 1),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: bg.withValues(alpha: isDark ? 0.3 : 1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(icon, color: fg, size: 23),
                      ),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFFFFF7ED),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                          color: fg,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 19,
                      height: 1.4,
                      fontWeight: FontWeight.w900,
                      color: isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.55,
                      color: isDark ? Colors.white60 : const Color(0xFF8A6A4F),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: Colors.black.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(fg),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      AppLocalizations.of(context).percentValue('$pct'),
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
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
