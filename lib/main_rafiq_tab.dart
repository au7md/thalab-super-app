part of 'main.dart';

class RafiqTab extends StatefulWidget {
  const RafiqTab({super.key});

  @override
  State<RafiqTab> createState() => _RafiqTabState();
}

class _RafiqTabState extends State<RafiqTab> {
  int _khatmahRead = 0;
  int _hijriOffset = 0;
  String _locationName = 'القاهرة، مصر';
  PrayerTimes? _prayerTimes;
  Timer? _liveTimer;
  String _userName = '';
  int _tasbihRounds = 0;
  bool _adhkarMissed = false;
  bool _adhkarDone = false;
  int _verseMarksCount = 0;

  static const List<String> _hijriMonthsAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  @override
  void initState() {
    super.initState();
    _refreshWidgets();
    // آية اليوم للودجة (نفس آية الشاشة الرئيسية)
    final wv = _verseOfTheDay(DateTime.now());
    RafiqNotificationsService.pushWidgetVerse(
      wv.text,
      'سورة ${quran.getSurahNameArabic(wv.surah)} • آية ${wv.verse}',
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            AppLocalizations.of(context).rafiqHomeEnableNotificationsSnack),
      ));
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
    final locLabel = prefs.getString('saved_loc_name') ?? 'القاهرة، مصر';

    final params = prayerParamsFor(lat, lng);
    final pt = PrayerTimes(
        Coordinates(lat, lng), DateComponents.from(DateTime.now()), params);

    RafiqNotificationsService.instance.syncAllScheduledNotifications(
      lat: lat,
      lng: lng,
      params: params,
    );

    if (!mounted) return;
    setState(() {
      _khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
      _verseMarksCount =
          VerseLibraryStore.decode(prefs.getString(VerseLibraryStore.prefsKey))
              .length;
      _tasbihRounds = prefs.getInt('tasbih_rounds') ?? 0;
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
    final now = DateTime.now();
    final pt = _prayerTimes;

    if (pt != null) {
      final fardList = [
        ('الفجر', pt.fajr),
        ('الظهر', pt.dhuhr),
        ('العصر', pt.asr),
        ('المغرب', pt.maghrib),
        ('العشاء', pt.isha),
      ];
      for (final fard in fardList) {
        final diff = now.difference(fard.$2);
        if (diff.inMinutes >= 0 && diff.inMinutes <= 30) {
          return (
            title: 'أذكار بعد الصلاة',
            subtitle: 'دُبُر صلاة ${fard.$1} — استغفر الله ثلاثاً وسبّح',
            badge: 'وقت الفرض الآن',
            icon: Icons.verified_rounded,
            categoryKey: 'salah',
            gradient: const [Color(0xFF0F4C45), Color(0xFF1E7E6C)],
          );
        }
      }
    }

    final hour = now.hour;
    if (hour >= 4 && hour < 7) {
      return (
        title: 'أذكار الاستيقاظ',
        subtitle: 'الحمد لله الذي أحيانا بعد ما أماتنا وإليه النشور',
        badge: 'بداية اليوم',
        icon: Icons.wb_twilight_rounded,
        categoryKey: 'istiqaz',
        gradient: const [Color(0xFF2B5876), Color(0xFF4E4376)],
      );
    } else if (hour >= 7 && hour < 12) {
      return (
        title: 'أذكار الصباح',
        subtitle: 'أصبحنا وأصبح الملك لله — حصّن يومك بالذكر',
        badge: 'وِرد الصباح',
        icon: Icons.wb_sunny_rounded,
        categoryKey: 'sabah',
        gradient: const [Color(0xFFD97706), Color(0xFFF59E0B)],
      );
    } else if (hour >= 15 && hour < 20) {
      return (
        title: 'أذكار المساء',
        subtitle: 'أمسينا وأمسى الملك لله — طمأنينة وحفظ',
        badge: 'وِرد المساء',
        icon: Icons.nights_stay_rounded,
        categoryKey: 'masaa',
        gradient: const [Color(0xFF7C2D12), Color(0xFFC2410C)],
      );
    } else if (hour >= 20 || hour < 4) {
      return (
        title: 'أذكار النوم',
        subtitle: 'باسمك ربي وضعت جنبي وبك أرفعه — ختمة اليوم',
        badge: 'قبل المنام',
        icon: Icons.bedtime_rounded,
        categoryKey: 'nawm',
        gradient: const [Color(0xFF1E1B4B), Color(0xFF312E81)],
      );
    } else {
      return (
        title: 'أذكار وتسابيح الظهيرة',
        subtitle: 'ألا بذكر الله تطمئن القلوب — افتح باقة الأذكار',
        badge: 'ذكر مستمر',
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
            Color(0xFF1E3A5F),
            Color(0xFF3B6E9C),
            Color(0xFFD98236)
          ],
          skyIcon: Icons.wb_twilight_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodFajr,
          accentText: const Color(0xFFFFE4C4),
        );
      case Prayer.sunrise:
      case Prayer.dhuhr:
        return (
          gradient: const [
            Color(0xFF1976D2),
            Color(0xFF42A5F5),
            Color(0xFF64B5F6)
          ],
          skyIcon: Icons.wb_sunny_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodMidday,
          accentText: Colors.white,
        );
      case Prayer.asr:
        return (
          gradient: const [
            Color(0xFFD96B14),
            Color(0xFFF39237),
            Color(0xFFF7B267)
          ],
          skyIcon: Icons.wb_sunny_outlined,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodAsr,
          accentText: Colors.white,
        );
      case Prayer.maghrib:
        return (
          gradient: [
            Color(0xFF4A1D5C),
            Color(0xFFA8385D),
            ThalabTheme.foxOrange
          ],
          skyIcon: Icons.nights_stay_outlined,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodMaghrib,
          accentText: const Color(0xFFFFE8D6),
        );
      case Prayer.isha:
        return (
          gradient: const [
            Color(0xFF0F172A),
            Color(0xFF1E293B),
            Color(0xFF334155)
          ],
          skyIcon: Icons.bedtime_rounded,
          periodBadge: AppLocalizations.of(context).rafiqHomePeriodIsha,
          accentText: const Color(0xFFE2E8F0),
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
    final accent = ThalabTheme.foxOrange;
    final v = _verseOfTheDay(DateTime.now());
    final surah = quran.getSurahNameArabic(v.surah);
    final l10n = AppLocalizations.of(context);
    return FadeSlideIn(
      delay: const Duration(milliseconds: 420),
      child: PressableScale(
        semanticLabel:
            '${l10n.rafiqHomeVerseOfDay}، ${l10n.rafiqHomeSurahChip(surah)}، ${l10n.rafiqHomeVerseChip(v.verse)}',
        onTap: () => _open(QuranPageReaderScreen(
          initialPage: v.page,
          onDownloadAllRequested: () {},
        )),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accent.withValues(alpha: isDark ? 0.20 : 0.12),
                theme.cardColor
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -10,
                top: 40,
                child: Icon(Icons.menu_book_rounded,
                    size: 150, color: accent.withValues(alpha: 0.07)),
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
                        child: Icon(Icons.auto_stories_rounded,
                            size: 17, color: accent),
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
                        visualDensity: VisualDensity.compact,
                        icon:
                            Icon(Icons.share_rounded, size: 19, color: accent),
                        onPressed: () => Share.share(
                          '﴿${v.text}﴾\n— سورة $surah • آية ${v.verse}',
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
        style:
            TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent),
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
          Text(text,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    ThalabTheme.foxOrange.withValues(alpha: 0.35),
                    ThalabTheme.foxOrange.withValues(alpha: 0.0),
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
        DateTime.now().add(Duration(days: _hijriOffset)));
    final monthName = _hijriMonthsAr[(todayH.hMonth - 1).clamp(0, 11)];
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
        onTap: () => _open(VerseLibraryScreen(
          onOpenPage: (page) => _open(QuranPageReaderScreen(
            initialPage: page,
            onDownloadAllRequested: () {},
          )),
        )),
      ),
    ];

    // صفّان في كل صف؛ البلاطة الأخيرة الفردية تأخذ العرض الكامل بدل
    // ترك نصف صف فارغ.
    return Column(
      children: [
        for (var r = 0; r * 2 < tiles.length; r++) ...[
          if (r > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[r * 2]),
                if (r * 2 + 1 < tiles.length) ...[
                  const SizedBox(width: 12),
                  Expanded(child: tiles[r * 2 + 1]),
                ],
              ],
            ),
          ),
        ],
      ],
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
        DateTime.now().add(Duration(days: _hijriOffset)));
    final monthName = _hijriMonthsAr[(todayH.hMonth - 1).clamp(0, 11)];
    final hijriFullText =
        l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear);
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 130),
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
                            fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _phaseLine(),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: ThalabTheme.foxOrange,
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
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: ThalabTheme.foxOrange.withValues(alpha: 0.13),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.notifications_active_rounded,
                      color: ThalabTheme.foxOrange, size: 23),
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
                '${l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer))}، ${l10n.rafiqHomeAdhanAt(_formatTime(nextTime), pVisual.periodBadge)}، ${l10n.rafiqHomeRemainingToAdhan} $remHours:$remMins:$remSecs',
            onTap: () => _open(const PrayerTimesScreen(initialTab: 0)),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: pVisual.gradient,
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: pVisual.gradient.first.withValues(alpha: 0.28),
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
                            Icon(Icons.location_on_rounded,
                                color: pVisual.accentText, size: 14),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _locationName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: pVisual.accentText, fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            hijriFullText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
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
                                Icon(pVisual.skyIcon,
                                    color: Colors.white, size: 18),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    l10n.rafiqHomeNextPrayer(
                                        _prayerName(nextPrayer)),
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
                                  _formatTime(nextTime), pVisual.periodBadge),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: pVisual.accentText, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$remHours:$remMins:$remSecs',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                          Text(
                            l10n.rafiqHomeRemainingToAdhan,
                            style: TextStyle(
                                color: pVisual.accentText, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween:
                          Tween(begin: 0, end: _prayerProgress(pt, nextTime)),
                      duration: ThalabMotion.effective(
                          context, ThalabMotion.entrance),
                      curve: ThalabMotion.enter,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MiniPrayerSlot(
                            name: l10n.prayerFajr,
                            time: _formatTime(pt?.fajr, withPeriod: false),
                            isNext: nextPrayer == Prayer.fajr ||
                                nextPrayer == Prayer.none),
                        _MiniPrayerSlot(
                            name: l10n.prayerDhuhr,
                            time: _formatTime(pt?.dhuhr, withPeriod: false),
                            isNext: nextPrayer == Prayer.dhuhr),
                        _MiniPrayerSlot(
                            name: l10n.prayerAsr,
                            time: _formatTime(pt?.asr, withPeriod: false),
                            isNext: nextPrayer == Prayer.asr),
                        _MiniPrayerSlot(
                            name: l10n.prayerMaghrib,
                            time: _formatTime(pt?.maghrib, withPeriod: false),
                            isNext: nextPrayer == Prayer.maghrib),
                        _MiniPrayerSlot(
                            name: l10n.prayerIsha,
                            time: _formatTime(pt?.isha, withPeriod: false),
                            isNext: nextPrayer == Prayer.isha),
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
                '${timely.title}، ${_adhkarMissed ? l10n.rafiqHomeAdhkarNotStartedYet : timely.badge}، ${timely.subtitle}',
            onTap: () =>
                _open(AdhkarHubScreen(initialCategoryKey: timely.categoryKey)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: timely.gradient,
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: timely.gradient.first.withValues(alpha: 0.24),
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
                                    horizontal: 8, vertical: 2),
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
                  const Icon(Icons.arrow_forward_ios_rounded,
                      color: Colors.white70, size: 16),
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
        semanticLabel: '$title، $value، $subtitle',
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: isDark ? 0.30 : 0.18),
                theme.cardColor
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
            border:
                Border.all(color: color.withValues(alpha: 0.32), width: 1.2),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -18,
                bottom: -22,
                child:
                    Icon(icon, size: 130, color: color.withValues(alpha: 0.12)),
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
                              fontWeight: FontWeight.w800, fontSize: 15),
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
                          color: color),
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
                            context, ThalabMotion.entrance),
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

  const _RafiqGridTile({
    required this.index,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return FadeSlideIn(
      delay: Duration(milliseconds: 80 + index * 70),
      child: PressableScale(
        semanticLabel: '$title، $value، $subtitle',
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: isDark ? 0.30 : 0.20),
                theme.cardColor
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: color.withValues(alpha: 0.34), width: 1.2),
          ),
          child: Stack(
            children: [
              // الأيقونة الشفافة جمب العنوان في نفس السطر
              PositionedDirectional(
                end: -8,
                top: -10,
                child:
                    Icon(icon, size: 74, color: color.withValues(alpha: 0.14)),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: color, size: 16),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 3,
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              height: 1.2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // الرقم جمب الكلمة مش تحتها
                      Flexible(
                        flex: 2,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            value,
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: color),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: thalabMuted(context), fontSize: 10.5),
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
        color:
            isNext ? Colors.white.withValues(alpha: 0.22) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            name,
            style: TextStyle(
              color: isNext ? Colors.white : Colors.white70,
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
