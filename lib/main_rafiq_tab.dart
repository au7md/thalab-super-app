part of 'main.dart';

class RafiqTab extends StatefulWidget {
  const RafiqTab({super.key});

  @override
  State<RafiqTab> createState() => _RafiqTabState();
}

class _RafiqTabState extends State<RafiqTab> {
  int _khatmahRead = 0;
  int _hijriOffset = 0;
  String _locationName = offlineCityPresets.first.labelAr;
  PrayerTimes? _prayerTimes;
  Timer? _liveTimer;
  String _userName = '';
  int _tasbihRounds = 0;
  bool _adhkarMissed = false;
  bool _adhkarDone = false;
  int _verseMarksCount = 0;
  int _hifzDueCount = 0;
  int _hifzTotalCount = 0;
  String _hijriPersonalNext = '';
  int _prayerJournalToday = 0;
  String _travelNextStop = '';

  @override
  void initState() {
    super.initState();
    _refreshWidgets();
    // آية اليوم للودجة (نفس آية الشاشة الرئيسية)
    final wv = _verseOfTheDay(DateTime.now());
    final widgetL10n = lookupAppLocalizations(
      LocaleController.instance.locale.value,
    );
    RafiqNotificationsService.pushWidgetVerse(
      wv.text,
      '${widgetL10n.rafiqHomeSurahChip(quran.getSurahNameArabic(wv.surah))}'
      ' • ${widgetL10n.rafiqHomeVerseChip(wv.verse)}',
    );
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
        _adhkarMissed = now.hour >= 8 && !doneToday;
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
      _khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
      _verseMarksCount = VerseLibraryStore.decode(
        prefs.getString(VerseLibraryStore.prefsKey),
      ).length;
      final hifzItems = HifzStore.decode(prefs.getString(HifzStore.prefsKey));
      _hifzTotalCount = hifzItems.length;
      _hifzDueCount = HifzStore.dueCount(
        hifzItems,
        hifzDayNumber(DateTime.now()),
      );
      _tasbihRounds = prefs.getInt('tasbih_rounds') ?? 0;
      final personalEvents = HijriPersonalStore.decode(
        prefs.getString(HijriPersonalStore.prefsKey),
      );
      var nearestDays = 1 << 30;
      var nearestTitle = '';
      for (final e in personalEvents) {
        final next = nextPersonalOccurrence(
          e,
          today: DateTime.now(),
          offsetDays: prefs.getInt('hijri_day_offset') ?? 0,
        );
        if (next != null && next.daysUntil < nearestDays) {
          nearestDays = next.daysUntil;
          nearestTitle = e.title;
        }
      }
      _hijriPersonalNext = nearestTitle;
      _prayerJournalToday = PrayerJournal.decode(
        prefs.getString(PrayerJournalStore.prefsKey),
      ).markedCountOn(DateTime.now());
      final trips = TravelStore.decode(prefs.getString(TravelStore.prefsKey));
      _travelNextStop =
          trips.isEmpty ? '' : (trips.first.activeStop?.label ?? '');
      _hijriOffset = prefs.getInt('hijri_day_offset') ?? 0;
      _locationName = locLabel;
      _prayerTimes = pt;
    });
  }

  Future<void> _open(Widget screen, {bool isKhatmah = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('quran_is_khatmah_entry', isKhatmah);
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
            gradient: const [Color(0xFF0F4C45), Color(0xFF1E7E6C)],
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
        gradient: const [Color(0xFF2B5876), Color(0xFF4E4376)],
      );
    } else if (hour >= 7 && hour < 12) {
      return (
        title: l10n.adhkarCatSabahTitle,
        subtitle: l10n.rafiqHomeTimelyMorningSubtitle,
        badge: l10n.rafiqHomeTimelyMorningBadge,
        icon: Icons.wb_sunny_rounded,
        categoryKey: 'sabah',
        gradient: const [Color(0xFFD97706), Color(0xFFF59E0B)],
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
        gradient: const [Color(0xFF1E1B4B), Color(0xFF312E81)],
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
            Color(0xFF131E3A),
            Color(0xFF1D2B52),
            Color(0xFF3B2A6E)
          ],
          skyIcon: Icons.wb_twilight_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodFajr,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.sunrise:
      case Prayer.dhuhr:
        return (
          gradient: const [
            Color(0xFF131E3A),
            Color(0xFF1D2B52),
            Color(0xFF3B2A6E)
          ],
          skyIcon: Icons.wb_sunny_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodMidday,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.asr:
        return (
          gradient: const [
            Color(0xFF131E3A),
            Color(0xFF1D2B52),
            Color(0xFF3B2A6E)
          ],
          skyIcon: Icons.wb_sunny_outlined,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodAsr,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.maghrib:
        return (
          gradient: const [
            Color(0xFF131E3A),
            Color(0xFF1D2B52),
            Color(0xFF3B2A6E),
          ],
          skyIcon: Icons.nights_stay_outlined,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodMaghrib,
          accentText: const Color(0xFFE8CF8F),
        );
      case Prayer.isha:
        return (
          gradient: const [
            Color(0xFF131E3A),
            Color(0xFF1D2B52),
            Color(0xFF3B2A6E)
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

  Widget _verseOfDayCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = const Color(0xFF4B2A85);
    final v = _verseOfTheDay(DateTime.now());
    final surah = quran.getSurahNameArabic(v.surah);
    final l10n = AppLocalizations.of(context);
    return FadeSlideIn(
      delay: const Duration(milliseconds: 420),
      child: PressableScale(
        semanticLabel:
            '${l10n.rafiqHomeVerseOfDay}${l10n.commonSemanticSeparator}${l10n.rafiqHomeSurahChip(surah)}${l10n.commonSemanticSeparator}${l10n.rafiqHomeVerseChip(v.verse)}',
        onTap: () => _open(
          QuranPageReaderScreen(
            initialPage: v.page,
            onDownloadAllRequested: () {},
          ),
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accent.withValues(alpha: isDark ? 0.20 : 0.12),
                theme.cardColor,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFC9A24B), width: 1.5),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -10,
                top: 40,
                child: Icon(
                  Icons.menu_book_rounded,
                  size: 150,
                  color: accent.withValues(alpha: 0.07),
                ),
              ),
              Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.auto_stories_rounded,
                          size: 17,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.rafiqHomeVerseOfDay,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.rafiqHomeShareVerse,
                        icon: Icon(
                          Icons.share_rounded,
                          size: 19,
                          color: accent,
                        ),
                        onPressed: () => Share.share(
                          l10n.rafiqHomeVerseShareText(v.text, surah, v.verse),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '﴿${v.text}﴾',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.amiriQuran(
                      fontSize: isDark ? 22 : 20,
                      height: 2.0,
                      color:
                          isDark ? Colors.white : theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _verseChip(l10n.rafiqHomeSurahChip(surah), accent),
                      _verseChip(l10n.rafiqHomeVerseChip(v.verse), accent),
                      _verseChip(l10n.rafiqHomePageChip(v.page), accent),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _verseChip(String text, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: ThemeController.instance.accent.value.primaryOnSurface(
            Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    );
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
            style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4B2A85)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFC9A24B).withValues(alpha: 0.55),
                    const Color(0xFFC9A24B).withValues(alpha: 0.0),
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

  /// شبكة الوصول السريع: 3 بلاطات في كل صف، كل بلاطة تعرض حالتها الحالية.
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

    final tiles = <_RafiqGridTile>[
      _RafiqGridTile(
        index: 0,
        title: l10n.rafiqHomeTileMushaf,
        value: '$_khatmahRead',
        subtitle: l10n.rafiqHomeOfPages(604),
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF1E7E6C),
        onTap: () => _open(const QuranScreen(), isKhatmah: false),
      ),
      _RafiqGridTile(
        index: 1,
        title: l10n.rafiqHomeTileAdhkar,
        value: _adhkarDone
            ? l10n.rafiqHomeAdhkarDone
            : l10n.rafiqHomeAdhkarNotStarted,
        subtitle: timely.title,
        icon: timely.icon,
        color: const Color(0xFFF59E0B),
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
        color: const Color(0xFF2563EB),
        onTap: () => _open(const QiblaScreen()),
      ),
      _RafiqGridTile(
        index: 4,
        title: l10n.rafiqHomeTileHisn,
        value: l10n.rafiqHomeHisnValue,
        subtitle: l10n.rafiqHomeHisnSubtitle,
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFF7C3AED),
        onTap: () => _open(const AdhkarHubScreen(initialCategoryKey: 'hisn')),
      ),
      _RafiqGridTile(
        index: 5,
        title: l10n.rafiqHomeTileCalendar,
        value: '${todayH.hDay}',
        subtitle: l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear),
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _open(const HijriEventsScreen(initialTab: 0)),
      ),
      // «آياتي» كانت مدفونة داخل المصحف فقط؛ اختصار من الرئيسية بعدّاد
      // العلامات الفعلي (محفوظة/مظللة/ملاحظات)، وفتح الآية يذهب لصفحتها.
      _RafiqGridTile(
        index: 6,
        title: l10n.rafiqHomeTileMyVerses,
        value: '$_verseMarksCount',
        subtitle: l10n.rafiqHomeMyVersesSubtitle,
        icon: Icons.bookmark_rounded,
        color: const Color(0xFFBE123C),
        onTap: () => _open(
          VerseLibraryScreen(
            onOpenPage: (page) => _open(
              QuranPageReaderScreen(
                initialPage: page,
                onDownloadAllRequested: () {},
              ),
            ),
          ),
        ),
      ),
      // «حفظي» (R2): بلاطة بعدّاد مستحق اليوم الفعلي من خطة الحفظ.
      _RafiqGridTile(
        index: 7,
        title: l10n.rafiqHomeTileHifz,
        value: '$_hifzDueCount',
        subtitle: _hifzTotalCount == 0
            ? l10n.rafiqHomeHifzStart
            : l10n.rafiqHomeHifzDue,
        icon: Icons.record_voice_over_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _open(const HifzScreen()),
      ),
      // «تقويمي الهجري الشخصي» (R4): أقرب مناسبة شخصية باسمها.
      _RafiqGridTile(
        index: 8,
        title: l10n.rafiqHomeTileHijriPersonal,
        value: _hijriPersonalNext.isEmpty ? '—' : _hijriPersonalNext,
        subtitle: _hijriPersonalNext.isEmpty
            ? l10n.rafiqHomeHijriPersonalNone
            : l10n.hijriPersonalTitle,
        icon: Icons.event_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _open(const HijriPersonalScreen()),
      ),
      // «سجلّ صلاتي» (R1): عدّاد ما سجّله اليوم فعلًا من الخمس.
      _RafiqGridTile(
        index: 9,
        title: l10n.rafiqHomeTilePrayerJournal,
        value: '$_prayerJournalToday/5',
        subtitle: _prayerJournalToday == 0
            ? l10n.rafiqHomePrayerJournalStart
            : l10n.rafiqHomePrayerJournalToday,
        icon: Icons.fact_check_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _open(const PrayerJournalScreen()),
      ),
      // «رفيق السفر» (R3): المحطة النشطة لأول رحلة كما اختارها.
      _RafiqGridTile(
        index: 10,
        title: l10n.rafiqHomeTileTravel,
        value: _travelNextStop.isEmpty ? '—' : _travelNextStop,
        subtitle: _travelNextStop.isEmpty
            ? l10n.rafiqHomeTravelNone
            : l10n.travelActiveStop,
        icon: Icons.flight_rounded,
        color: const Color(0xFF0369A1),
        onTap: () => _open(const TravelCompanionScreen()),
      ),
      _RafiqGridTile(
        index: 11,
        title: l10n.rafiqTileTafsir,
        value: l10n.contentOfflineBadge,
        subtitle: l10n.rafiqTileTafsirSub,
        icon: Icons.menu_book_rounded,
        color: RafiqV6.purple,
        onTap: () => _open(const RafiqContentScreen(initialTab: 0)),
      ),
      _RafiqGridTile(
        index: 12,
        title: l10n.rafiqTileReciters,
        value: l10n.contentStreamingBadge,
        subtitle: l10n.rafiqTileRecitersSub,
        icon: Icons.headphones_rounded,
        color: RafiqV6.purpleLight,
        onTap: () => _open(const RafiqContentScreen(initialTab: 1)),
      ),
      _RafiqGridTile(
        index: 13,
        title: l10n.rafiqTileHadith,
        value: l10n.contentOfflineBadge,
        subtitle: l10n.rafiqTileHadithSub,
        icon: Icons.auto_stories_rounded,
        color: RafiqV6.gold,
        onTap: () => _open(const RafiqContentScreen(initialTab: 2)),
      ),
    ];

    // شبكة V3: ٤ أعمدة، أيقونة 58×58، كل الأبواب الحالية محفوظة.
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 10,
      childAspectRatio: 0.72,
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
    final int khatmahPctInt =
        ((_khatmahRead / 604) * 100).clamp(0, 100).round();
    final timely = _getTimelyDhikrVisual();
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
    final inRamadan = todayH.hMonth == ramadanMonth;
    final ramadanDays = ramadanDaysUntil(todayH, _hijriOffset);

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
    final pVisual = _prayerTheme(nextPrayer);

    return ColoredBox(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF100C1E)
          : const Color(0xFFFBF6EC),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          FadeSlideIn(
            child: Row(
              children: [
                FoxMascot(size: 60, mood: _foxMood()),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          _greetingLine(),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _phaseLine(),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: const Color(0xFF4B2A85),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // مدخل البحث الشامل من رفيق نفسه (نفس شاشة مدخل «المزيد»)؛
                // _open تحدّث الودجات عند الرجوع، فلو وصل لصفحة مصحف من
                // نتيجة بحث انعكس تقدّم الختمة فورًا.
                GlobalSearchEntryButton(
                  onPressed: () => _open(const GlobalSearchScreen()),
                ),
                const SizedBox(width: 8),
                PressableScale(
                  semanticLabel: l10n.rafiqHomeNotifications,
                  onTap: () => _open(const NotificationsHubScreen()),
                  child: Container(
                    width: ThalabTouch.min,
                    height: ThalabTouch.min,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFE9FB),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.notifications_active_rounded,
                      color: const Color(0xFF4B2A85),
                      size: 23,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: PressableScale(
              semanticLabel:
                  '${l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer))}${l10n.commonSemanticSeparator}${l10n.rafiqHomeAdhanAt(_formatTime(nextTime), pVisual.periodBadge)}${l10n.commonSemanticSeparator}${l10n.rafiqHomeRemainingToAdhan} $remHours:$remMins:$remSecs',
              onTap: () => _open(const PrayerTimesScreen(initialTab: 0)),
              child: Container(
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.all(18),
                foregroundDecoration: const _MosqueSkyDecoration(),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: pVisual.gradient,
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4B2A85).withValues(alpha: 0.30),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                color: pVisual.accentText,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  resolveLocationLabel(l10n, _locationName),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: pVisual.accentText,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                hijriFullText,
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    pVisual.skyIcon,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      l10n.rafiqHomeNextPrayer(
                                        _prayerName(nextPrayer),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.rafiqHomeAdhanAt(
                                  _formatTime(nextTime),
                                  pVisual.periodBadge,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: pVisual.accentText,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _CountdownPulse(
                              child: Text(
                                '$remHours:$remMins:$remSecs',
                                style: const TextStyle(
                                  color: Color(0xFFE8CF8F),
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            Text(
                              l10n.rafiqHomeRemainingToAdhan,
                              style: TextStyle(
                                color: pVisual.accentText,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: _prayerProgress(pt, nextTime),
                        ),
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.entrance,
                        ),
                        curve: ThalabMotion.enter,
                        builder: (_, v, __) => LinearProgressIndicator(
                          value: v,
                          minHeight: 5,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFFC9A24B),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _MiniPrayerSlot(
                            name: l10n.prayerFajr,
                            time: _formatTime(pt?.fajr, withPeriod: false),
                            isNext: nextPrayer == Prayer.fajr ||
                                nextPrayer == Prayer.none,
                          ),
                          _MiniPrayerSlot(
                            name: l10n.prayerSunrise,
                            time: _formatTime(pt?.sunrise, withPeriod: false),
                            isNext: nextPrayer == Prayer.sunrise,
                          ),
                          _MiniPrayerSlot(
                            name: l10n.prayerDhuhr,
                            time: _formatTime(pt?.dhuhr, withPeriod: false),
                            isNext: nextPrayer == Prayer.dhuhr,
                          ),
                          _MiniPrayerSlot(
                            name: l10n.prayerAsr,
                            time: _formatTime(pt?.asr, withPeriod: false),
                            isNext: nextPrayer == Prayer.asr,
                          ),
                          _MiniPrayerSlot(
                            name: l10n.prayerMaghrib,
                            time: _formatTime(pt?.maghrib, withPeriod: false),
                            isNext: nextPrayer == Prayer.maghrib,
                          ),
                          _MiniPrayerSlot(
                            name: l10n.prayerIsha,
                            time: _formatTime(pt?.isha, withPeriod: false),
                            isNext: nextPrayer == Prayer.isha,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle('', l10n.rafiqHomeQuickAccess),
          _tilesGrid(),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 240),
            child: PressableScale(
              semanticLabel:
                  '${timely.title}${l10n.commonSemanticSeparator}${_adhkarMissed ? l10n.rafiqHomeAdhkarNotStartedYet : timely.badge}${l10n.commonSemanticSeparator}${timely.subtitle}',
              onTap: () => _open(
                  AdhkarHubScreen(initialCategoryKey: timely.categoryKey)),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: const [Color(0xFF4B2A85), Color(0xFF6D4AC8)],
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4B2A85).withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(timely.icon, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  timely.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _adhkarMissed
                                        ? l10n.rafiqHomeAdhkarNotStartedYet
                                        : timely.badge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            timely.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white70,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle('', l10n.rafiqHomeJourney),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _RafiqHeroCard(
                    index: 0,
                    title: l10n.rafiqHomeMyKhatma,
                    value: '$khatmahPctInt%',
                    subtitle: _khatmahRead > 0
                        ? l10n.rafiqHomeKhatmaRead(_khatmahRead, 604)
                        : l10n.rafiqHomeKhatmaStart,
                    icon: Icons.menu_book_rounded,
                    color: const Color(0xFF1E7E6C),
                    progress: khatmahPctInt / 100,
                    onTap: () => _open(const QuranScreen(), isKhatmah: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RafiqHeroCard(
                    index: 1,
                    title: AppLocalizations.of(context).ramadanTitle,
                    // داخل رمضان لا تُعرض أيام رمضان العام التالي (~330).
                    value: inRamadan
                        ? AppLocalizations.of(context)
                            .ramadanCardValueDay(todayH.hDay)
                        : (ramadanDays == 0
                            ? AppLocalizations.of(context).ramadanToday
                            : AppLocalizations.of(context)
                                .ramadanCardDaysValue(ramadanDays)),
                    subtitle: inRamadan || ramadanDays == 0
                        ? AppLocalizations.of(context).ramadanKareem
                        : AppLocalizations.of(context).ramadanCardUntilStart,
                    icon: Icons.nightlight_round,
                    color: const Color(0xFFB45309),
                    onTap: () => _open(const HijriEventsScreen(initialTab: 1)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _verseOfDayCard(),
        ],
      ),
    );
  }
}

class _RafiqHeroCard extends StatelessWidget {
  final int index;
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final double? progress;
  final VoidCallback onTap;

  const _RafiqHeroCard({
    required this.index,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return FadeSlideIn(
      delay: Duration(milliseconds: 160 + index * 90),
      child: PressableScale(
        semanticLabel:
            '$title${AppLocalizations.of(context).commonSemanticSeparator}$value${AppLocalizations.of(context).commonSemanticSeparator}$subtitle',
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: isDark ? 0.30 : 0.18),
                theme.cardColor,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFEDE3D3),
              width: 1.2,
            ),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -18,
                bottom: -22,
                child: Icon(
                  icon,
                  size: 130,
                  color: color.withValues(alpha: 0.12),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: thalabMuted(context), fontSize: 12),
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: progress!.clamp(0.0, 1.0)),
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.entrance,
                        ),
                        curve: ThalabMotion.enter,
                        builder: (_, v, __) => LinearProgressIndicator(
                          value: v,
                          minHeight: 6,
                          backgroundColor: color.withValues(alpha: 0.16),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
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
    return FadeSlideIn(
      delay: Duration(milliseconds: 80 + index * 55),
      child: PressableScale(
        semanticLabel:
            '$title${AppLocalizations.of(context).commonSemanticSeparator}$value${AppLocalizations.of(context).commonSemanticSeparator}$subtitle',
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.28 : 0.14),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, color: color, size: 27),
            ),
            const SizedBox(height: 6),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: color))),
          ],
        ),
      ),
    );
  }
}

class _MiniPrayerSlot extends StatelessWidget {
  final String name;
  final String time;
  final bool isNext;

  const _MiniPrayerSlot({
    required this.name,
    required this.time,
    required this.isNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isNext
            ? const Color(0xFFC9A24B).withValues(alpha: 0.30)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            name,
            style: TextStyle(
              color: isNext ? const Color(0xFFE8CF8F) : Colors.white70,
              fontSize: 10.5,
              fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            time,
            style: TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: isNext ? FontWeight.w900 : FontWeight.bold,
            ),
          ),
        ],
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

/// سماء البطل: هلال ذهبي ونجوم وصورة مسجد داكنة أسفل (رسم أصلي).
class _MosqueSkyDecoration extends Decoration {
  const _MosqueSkyDecoration();
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _MosqueSkyPainter();
}

class _MosqueSkyPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size ?? Size.zero;
    final rect = offset & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(28)));
    final gold = Paint()..color = const Color(0xFFE8CF8F);
    // هلال: دائرتان
    final c = Offset(rect.right - 44, rect.top + 34);
    canvas.drawCircle(c, 13, gold);
    canvas.drawCircle(
        c + const Offset(6, -4), 11, Paint()..color = const Color(0xFF1D2B52));
    // نجوم
    for (final f in const [
      Offset(0.18, 0.14),
      Offset(0.38, 0.08),
      Offset(0.62, 0.16),
      Offset(0.80, 0.30)
    ]) {
      canvas.drawCircle(
          Offset(rect.left + size.width * f.dx, rect.top + size.height * f.dy),
          1.6,
          Paint()..color = Colors.white.withValues(alpha: 0.75));
    }
    // مسجد: قبة ومئذنتان أسفل
    final dark = Paint()..color = Colors.black.withValues(alpha: 0.28);
    final base = rect.bottom;
    canvas.drawRect(Rect.fromLTWH(rect.left, base - 16, size.width, 16), dark);
    final dome = Path()
      ..moveTo(rect.center.dx - 34, base - 16)
      ..quadraticBezierTo(
          rect.center.dx, base - 58, rect.center.dx + 34, base - 16)
      ..close();
    canvas.drawPath(dome, dark);
    for (final x in [rect.left + 26, rect.right - 32]) {
      canvas.drawRect(Rect.fromLTWH(x, base - 62, 6, 62), dark);
      final tip = Path()
        ..moveTo(x - 3, base - 62)
        ..lineTo(x + 3, base - 76)
        ..lineTo(x + 9, base - 62)
        ..close();
      canvas.drawPath(tip, dark);
    }
    canvas.restore();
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
