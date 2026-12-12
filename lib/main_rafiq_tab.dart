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
      if (!(prefs.getBool('perm_flow_done_v2') ?? false)) {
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('فعّل الإشعارات من إعدادات الهاتف حتى يصلك الأذان في وقته'),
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
    params.madhab = Madhab.shafi;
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
    int tabIndex,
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
            tabIndex: 2,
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
        tabIndex: 4,
        gradient: const [Color(0xFF2B5876), Color(0xFF4E4376)],
      );
    } else if (hour >= 7 && hour < 12) {
      return (
        title: 'أذكار الصباح',
        subtitle: 'أصبحنا وأصبح الملك لله — حصّن يومك بالذكر',
        badge: 'وِرد الصباح',
        icon: Icons.wb_sunny_rounded,
        tabIndex: 0,
        gradient: const [Color(0xFFD97706), Color(0xFFF59E0B)],
      );
    } else if (hour >= 15 && hour < 20) {
      return (
        title: 'أذكار المساء',
        subtitle: 'أمسينا وأمسى الملك لله — طمأنينة وحفظ',
        badge: 'وِرد المساء',
        icon: Icons.nights_stay_rounded,
        tabIndex: 1,
        gradient: const [Color(0xFF7C2D12), Color(0xFFC2410C)],
      );
    } else if (hour >= 20 || hour < 4) {
      return (
        title: 'أذكار النوم',
        subtitle: 'باسمك ربي وضعت جنبي وبك أرفعه — ختمة اليوم',
        badge: 'قبل المنام',
        icon: Icons.bedtime_rounded,
        tabIndex: 3,
        gradient: const [Color(0xFF1E1B4B), Color(0xFF312E81)],
      );
    } else {
      return (
        title: 'أذكار وتسابيح الظهيرة',
        subtitle: 'ألا بذكر الله تطمئن القلوب — افتح باقة الأذكار',
        badge: 'ذكر مستمر',
        icon: Icons.self_improvement_rounded,
        tabIndex: 0,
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
          periodBadge: 'نسائم الفجر',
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
          periodBadge: 'ضياء الظهيرة',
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
          periodBadge: 'أصيل العصر',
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
          periodBadge: 'شفق المغرب',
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
          periodBadge: 'سكون العشاء',
          accentText: const Color(0xFFE2E8F0),
        );
    }
  }

  String _arabicPrayerName(Prayer p) {
    switch (p) {
      case Prayer.fajr:
        return 'الفجر';
      case Prayer.sunrise:
        return 'الشروق';
      case Prayer.dhuhr:
        return 'الظهر';
      case Prayer.asr:
        return 'العصر';
      case Prayer.maghrib:
        return 'المغرب';
      case Prayer.isha:
        return 'العشاء';
      case Prayer.none:
        return 'الفجر';
    }
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '--:--';
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'م' : 'ص';
    return '$h:$m $period';
  }

  int _daysUntilRamadan() {
    final now = DateTime.now().add(Duration(days: _hijriOffset));
    final todayH = HijriCalendar.fromDate(now);
    int targetYear = todayH.hYear;
    if (9 < todayH.hMonth || (9 == todayH.hMonth && 1 < todayH.hDay)) {
      targetYear++;
    }
    final ramadanG = HijriCalendar().hijriToGregorian(targetYear, 9, 1);
    final todayClean = DateTime(now.year, now.month, now.day);
    final targetClean = DateTime(ramadanG.year, ramadanG.month, ramadanG.day);
    return (targetClean.difference(todayClean).inHours / 24).round();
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
    return FadeSlideIn(
      child: PressableScale(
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
                          'آية اليوم',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'مشاركة الآية',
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
                      _verseChip('سورة $surah', accent),
                      _verseChip('آية ${v.verse}', accent),
                      _verseChip('صفحة ${v.page}', accent),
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

  String _greetingLine() => _userName.isEmpty
      ? 'السلام عليكم ورحمة الله وبركاته'
      : 'السلام عليكم يا $_userName';

  String _phaseLine() {
    final h = DateTime.now().hour;
    if (h >= 4 && h < 7) return 'بارك الله في فجرك';
    if (h >= 7 && h < 12) return 'صباحك نور وبركة';
    if (h >= 12 && h < 15) return 'ظهيرة هادئة وذكر دائم';
    if (h >= 15 && h < 18) return 'عصرك طيّب ومبارك';
    if (h >= 18 && h < 21) return 'مساؤك طمأنينة';
    return 'ليلتك سكينة';
  }

  /// أيقونة سطر الحالة، بدل الإيموجي اللي كان في النص.
  IconData _phaseIcon() {
    final h = DateTime.now().hour;
    if (h >= 4 && h < 7) return Icons.wb_twilight_rounded;
    if (h >= 7 && h < 12) return Icons.wb_sunny_rounded;
    if (h >= 12 && h < 15) return Icons.light_mode_rounded;
    if (h >= 15 && h < 18) return Icons.wb_sunny_outlined;
    if (h >= 18 && h < 21) return Icons.wb_twilight_rounded;
    return Icons.nightlight_round;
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
    final todayH = HijriCalendar.fromDate(
        DateTime.now().add(Duration(days: _hijriOffset)));
    final monthName = _hijriMonthsAr[(todayH.hMonth - 1).clamp(0, 11)];
    final coords = _prayerTimes?.coordinates;
    final bearing = coords == null ? 0.0 : Qibla(coords).direction;
    final timely = _getTimelyDhikrVisual();

    final tiles = <_RafiqGridTile>[
      _RafiqGridTile(
        index: 0,
        title: 'المصحف',
        value: '$_khatmahRead',
        subtitle: 'من 604 صفحة',
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF1E7E6C),
        onTap: () => _open(const QuranScreen(), isKhatmah: false),
      ),
      _RafiqGridTile(
        index: 1,
        title: 'الأذكار',
        value: _adhkarDone ? 'تمّت' : 'لم تبدأ',
        subtitle: timely.title,
        icon: timely.icon,
        color: const Color(0xFFF59E0B),
        onTap: () => _open(const AdhkarHubScreen()),
      ),
      _RafiqGridTile(
        index: 2,
        title: 'السبحة',
        value: '$_tasbihRounds',
        subtitle: _tasbihRounds == 0 ? 'ابدأ أول دورة' : 'دورة مكتملة',
        icon: Icons.radio_button_checked_rounded,
        color: ThalabTheme.foxOrange,
        onTap: () => _open(const TasbihScreen()),
      ),
      _RafiqGridTile(
        index: 3,
        title: 'القبلة',
        value: '${bearing.round()}°',
        subtitle: _cardinalArabic(bearing),
        icon: Icons.explore_rounded,
        color: const Color(0xFF2563EB),
        onTap: () => _open(const QiblaScreen()),
      ),
      _RafiqGridTile(
        index: 4,
        title: 'حصن المسلم',
        value: 'كامل',
        subtitle: 'أذكار اليوم والليلة',
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFF7C3AED),
        onTap: () => _open(const HisnScreen()),
      ),
      _RafiqGridTile(
        index: 5,
        title: 'التقويم',
        value: '${todayH.hDay}',
        subtitle: '$monthName ${todayH.hYear} هـ',
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _open(const HijriEventsScreen(initialTab: 0)),
      ),
    ];

    return Column(
      children: [
        for (var r = 0; r < 3; r++) ...[
          if (r > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[r * 2]),
                const SizedBox(width: 12),
                Expanded(child: tiles[r * 2 + 1]),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// اتجاه القبلة بالعربي (8 جهات) من الزاوية بالدرجات عن الشمال.
  String _cardinalArabic(double deg) {
    const names = [
      'شمال',
      'شمال شرق',
      'شرق',
      'جنوب شرق',
      'جنوب',
      'جنوب غرب',
      'غرب',
      'شمال غرب'
    ];
    final norm = ((deg % 360) + 360) % 360;
    return names[((norm + 22.5) / 45).floor() % 8];
  }

  @override
  Widget build(BuildContext context) {
    final int khatmahPctInt =
        ((_khatmahRead / 604) * 100).clamp(0, 100).round();
    final timely = _getTimelyDhikrVisual();
    final todayH = HijriCalendar.fromDate(
        DateTime.now().add(Duration(days: _hijriOffset)));
    final monthName = _hijriMonthsAr[(todayH.hMonth - 1).clamp(0, 11)];
    final hijriFullText = '${todayH.hDay} $monthName ${todayH.hYear} هـ';
    final ramadanDays = _daysUntilRamadan();

    final pt = _prayerTimes;
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = PrayerTimes(
        pt.coordinates,
        DateComponents.from(DateTime.now().add(const Duration(days: 1))),
        pt.calculationParameters,
      ).fajr;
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
                    Row(
                      children: [
                        Icon(_phaseIcon(),
                            size: 13, color: ThalabTheme.foxOrange),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _phaseLine(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: ThalabTheme.foxOrange,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PressableScale(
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
        _PrayerHero(
          phase: _phaseForPrayer(nextPrayer),
          skyIcon: pVisual.skyIcon,
          periodBadge: pVisual.periodBadge,
          locationName: _locationName,
          hijriText: hijriFullText,
          nextPrayerName: _arabicPrayerName(nextPrayer),
          nextTimeText: _formatTime(nextTime),
          countdownText: '$remHours:$remMins:$remSecs',
          progress: _prayerProgress(pt, nextTime),
          slots: [
            (
              name: 'الفجر',
              time: _formatTime(pt?.fajr),
              isNext: nextPrayer == Prayer.fajr || nextPrayer == Prayer.none,
            ),
            (
              name: 'الظهر',
              time: _formatTime(pt?.dhuhr),
              isNext: nextPrayer == Prayer.dhuhr
            ),
            (
              name: 'العصر',
              time: _formatTime(pt?.asr),
              isNext: nextPrayer == Prayer.asr
            ),
            (
              name: 'المغرب',
              time: _formatTime(pt?.maghrib),
              isNext: nextPrayer == Prayer.maghrib
            ),
            (
              name: 'العشاء',
              time: _formatTime(pt?.isha),
              isNext: nextPrayer == Prayer.isha
            ),
          ],
          onTap: () => _open(const PrayerTimesScreen(initialTab: 0)),
        ),
        const SizedBox(height: 16),
        _tilesGrid(),
        const SizedBox(height: 14),
        ThalabPressable(
          onTap: () => _open(const AdhkarHubScreen()),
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
                          Text(
                            timely.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _adhkarMissed ? 'لم تبدأ بعد' : timely.badge,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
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
        const SizedBox(height: 18),
        _sectionTitle('', 'رحلتك مع رفيق'),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _RafiqHeroCard(
                  index: 0,
                  title: 'ختمتي',
                  value: '$khatmahPctInt%',
                  subtitle: _khatmahRead > 0
                      ? 'قرأت $_khatmahRead من 604 صفحة'
                      : 'ابدأ ختمتك اليوم',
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
                  title: 'رمضان',
                  value: ramadanDays == 0 ? 'اليوم' : '$ramadanDays يوم',
                  subtitle: ramadanDays == 0 ? 'رمضان كريم' : 'على بداية رمضان',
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
    return ThalabEntrance(
      index: index,
      child: ThalabCard(
        tint: color,
        borderColor: color.withValues(alpha: 0.26),
        onTap: onTap,
        child: Stack(
          children: [
            PositionedDirectional(
              start: -18,
              bottom: -22,
              child:
                  Icon(icon, size: 110, color: color.withValues(alpha: 0.10)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ThalabIconChip(icon: icon, color: color, size: 32),
                    const SizedBox(width: ThalabSpace.x2),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ThalabType.label.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: ThalabPalette.ink(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ThalabSpace.x3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: ThalabType.number.copyWith(
                      fontSize: 28,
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
                  style: ThalabType.caption.copyWith(
                    color: ThalabPalette.inkSecondary(context),
                  ),
                ),
                if (progress != null) ...[
                  const SizedBox(height: ThalabSpace.x3),
                  ThalabProgressBar(value: progress!, color: color, height: 6),
                ],
              ],
            ),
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
    // القيمة اللي مش رقم (زي "لم تبدأ") بتتقري كنص مش كرقم كبير.
    final numeric = RegExp(r'^[\d\u0660-\u0669.,%°]+$').hasMatch(value.trim());
    return ThalabEntrance(
      index: index,
      child: ThalabCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        tint: color,
        borderColor: color.withValues(alpha: 0.24),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ThalabIconChip(icon: icon, color: color, size: 30),
                const SizedBox(width: ThalabSpace.x2),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.label.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.ink(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: ThalabType.number
                          .copyWith(fontSize: numeric ? 20 : 13, color: color),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkSecondary(context),
                      fontSize: 10.5,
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
    return AnimatedContainer(
      duration: ThalabMotion.respect(context, ThalabMotion.base),
      curve: ThalabMotion.standard,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color:
            isNext ? Colors.white.withValues(alpha: 0.20) : Colors.transparent,
        borderRadius: BorderRadius.circular(ThalabRadius.inner),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              maxLines: 1,
              style: TextStyle(
                color: isNext
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.72),
                fontSize: 10.5,
                fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              time.replaceAll(' ص', '').replaceAll(' م', ''),
              maxLines: 1,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: isNext ? FontWeight.w900 : FontWeight.w700,
              ),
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

/// تحويل وقت الصلاة لكادر السماء المستخدم في الهيرو.
PrayerPhase _phaseForPrayer(Prayer p) {
  switch (p) {
    case Prayer.fajr:
      return PrayerPhase.fajr;
    case Prayer.sunrise:
      return PrayerPhase.sunrise;
    case Prayer.dhuhr:
      return PrayerPhase.dhuhr;
    case Prayer.asr:
      return PrayerPhase.asr;
    case Prayer.maghrib:
      return PrayerPhase.maghrib;
    case Prayer.isha:
      return PrayerPhase.isha;
    case Prayer.none:
      return PrayerPhase.fajr;
  }
}

/// هيرو الصلاة: تدرّج السماء بيتبع الصلاة القادمة، وكل صف فيه بيمرن عرضه
/// (Expanded / FittedBox) عشان مايحصلش overflow على أي مقاس شاشة.
class _PrayerHero extends StatelessWidget {
  final PrayerPhase phase;
  final IconData skyIcon;
  final String periodBadge;
  final String locationName;
  final String hijriText;
  final String nextPrayerName;
  final String nextTimeText;
  final String countdownText;
  final double progress;
  final List<({String name, String time, bool isNext})> slots;
  final VoidCallback onTap;

  const _PrayerHero({
    required this.phase,
    required this.skyIcon,
    required this.periodBadge,
    required this.locationName,
    required this.hijriText,
    required this.nextPrayerName,
    required this.nextTimeText,
    required this.countdownText,
    required this.progress,
    required this.slots,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = ThalabPalette.skyGradient(phase);
    final muted = phase.onSurfaceMuted;
    return ThalabPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(ThalabSpace.x4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(ThalabRadius.hero),
          boxShadow: [
            BoxShadow(
              color: gradient.first.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.location_on_rounded, color: muted, size: 14),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.caption.copyWith(color: muted),
                  ),
                ),
                const SizedBox(width: ThalabSpace.x2),
                ThalabPill(
                  text: hijriText,
                  color: Colors.white,
                  background: Colors.white.withValues(alpha: 0.18),
                ),
              ],
            ),
            const SizedBox(height: ThalabSpace.x3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(skyIcon, color: Colors.white, size: 17),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'الصلاة القادمة: $nextPrayerName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ThalabType.body.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'موعد الأذان: $nextTimeText • $periodBadge',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ThalabType.caption.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ThalabSpace.x2),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      countdownText,
                      style: ThalabType.number.copyWith(
                        fontSize: 24,
                        color: Colors.white,
                        letterSpacing: 1,
                      ),
                    ),
                    Text(
                      'متبقي على الأذان',
                      style: ThalabType.caption
                          .copyWith(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: ThalabSpace.x3),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                duration: ThalabMotion.respect(context, ThalabMotion.hero),
                curve: ThalabMotion.decelerate,
                builder: (_, v, __) => LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  backgroundColor: Colors.white.withValues(alpha: 0.22),
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
            const SizedBox(height: ThalabSpace.x3),
            Container(
              padding: const EdgeInsets.symmetric(
                  vertical: ThalabSpace.x2, horizontal: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(ThalabRadius.inner + 4),
              ),
              child: Row(
                children: [
                  for (final s in slots)
                    Expanded(
                      child: _MiniPrayerSlot(
                          name: s.name, time: s.time, isNext: s.isNext),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
