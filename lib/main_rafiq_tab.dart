part of 'main.dart';

class RafiqTab extends StatefulWidget {
  const RafiqTab({super.key});

  @override
  State<RafiqTab> createState() => _RafiqTabState();
}

class _RafiqTabState extends State<RafiqTab> {
  int _khatmahRead = 0;

  /// هدف الخطة اليومي من شاشة خطة الورد.
  int _planPages = 4;
  int _hijriOffset = 0;
  String _locationName = 'القاهرة، مصر';
  PrayerTimes? _prayerTimes;
  Timer? _liveTimer;
  String _userName = '';
  int _tasbihRounds = 0;
  bool _adhkarMissed = false;
  bool _adhkarDone = false;
  int _prayerLoggedToday = 0;

  /// آخر أيام الورد من سجل العادات: 'yyyy-MM-dd' -> عدد العادات المنجزة.
  Map<String, int> _habitHistory = {};
  int _habitGoal = 3;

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
        _prayerLoggedToday =
            loggedCount(decodePrayerLog(p.getString(prayerLogKey(now))));
        _habitGoal = p.getInt('daily_habits_goal') ?? 3;
        final rawHist = p.getString('thalab_habit_history_json');
        if (rawHist != null && rawHist.isNotEmpty) {
          try {
            final m = jsonDecode(rawHist) as Map<String, dynamic>;
            _habitHistory = m.map((k, v) => MapEntry(k, (v as num).toInt()));
          } catch (_) {
            _habitHistory = {};
          }
        }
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
      _planPages = prefs.getInt('wird_plan_pages') ?? 4;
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
      delay: ThalabMotion.delayFor(3),
      child: PressableScale(
        onTap: () => _open(QuranPageReaderScreen(
          initialPage: v.page,
          onDownloadAllRequested: () {},
        )),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
          decoration: BoxDecoration(
            // سطح محايد، والذهبي محجوز لنص الآية نفسها عشان تبقى أعلى حاجة
            // تباينًا على الشاشة.
            color: ThalabPalette.surface(context),
            borderRadius: BorderRadius.circular(ThalabRadius.hero),
            border: Border.all(
              color: ThalabPalette.gold(context).withValues(alpha: 0.38),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.auto_stories_rounded,
                        size: 15, color: accent),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'آية اليوم',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'مشاركة الآية',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.share_rounded, size: 18, color: accent),
                    onPressed: () => Share.share(
                      '﴿${v.text}﴾\n— سورة $surah • آية ${v.verse}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // الآية هي الكائن الوحيد في الشاشة اللي بيتكلم بصوت مختلف:
              // ذهبي، وسط، بلا شيبس ولا صندوق أدوات.
              Text(
                '﴿${v.text}﴾',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.amiriQuran(
                  fontSize: isDark ? 21 : 19,
                  height: 1.95,
                  color: ThalabPalette.gold(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'سورة $surah • آية ${v.verse} • صفحة ${v.page}',
                style: ThalabType.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: ThalabPalette.inkTertiary(context),
                ),
              ),
            ],
          ),
        ),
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

  /// ورد اليوم: العمود الفقري لرفيق. تلات أركان، كل ركن بيقول حالته
  /// الحقيقية وبيودّي لمكانه — مش بطاقة زيادة، ده اللي بيربط القسم ببعضه.
  Widget _wirdCard(
    ({
      List<Color> gradient,
      IconData icon,
      String title,
      String badge,
      String subtitle,
      int tabIndex
    }) timely,
    int khatmahPct,
    String hijriText,
  ) {
    final accent = ThalabPalette.accent(context);
    final quranHue = DomainHue.quran.of(context);
    final doneCount = [
      _khatmahRead > 0,
      _adhkarDone,
      _tasbihRounds > 0,
      _prayerLoggedToday > 0,
    ].where((e) => e).length;

    return ThalabEntrance(
      index: 2,
      child: ThalabCard(
        kind: CardKind.wird,
        padding: const EdgeInsets.fromLTRB(
          ThalabSpace.x4,
          ThalabSpace.x4,
          ThalabSpace.x4,
          ThalabSpace.x2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // الهيدر بيفتح سجل الورد والتقدّم: الورد ليه متابعة، مش عدّاد بس.
            ThalabPressable(
              onTap: () => _open(const WirdLogScreen()),
              child: Row(
                children: [
                  Text(
                    'ورد اليوم',
                    style: ThalabType.h2.copyWith(
                      fontSize: 16,
                      color: ThalabPalette.ink(context),
                    ),
                  ),
                  const SizedBox(width: ThalabSpace.x2),
                  ThalabPill(
                    text: '$doneCount من 4',
                    color: doneCount == 3
                        ? accent
                        : ThalabPalette.inkSecondary(context),
                  ),
                  const Spacer(),
                  Text(
                    hijriText,
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkTertiary(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ThalabSpace.x2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _wirdRow(
                  icon: Icons.menu_book_rounded,
                  color: quranHue,
                  title: 'ورد القرآن',
                  detail: _khatmahRead > 0
                      ? 'ختمتك $khatmahPct% • $_khatmahRead من 604 صفحة'
                      : 'هدفك $_planPages صفحات النهاردة',
                  done: _khatmahRead > 0,
                  onTap: () => _open(const QuranScreen(), isKhatmah: true),
                )),
                const SizedBox(width: ThalabSpace.x3),
                Expanded(
                    child: _wirdRow(
                  icon: timely.icon,
                  color: DomainHue.adhkar.of(context),
                  title: timely.title,
                  detail: _adhkarDone
                      ? 'خلصتها النهاردة'
                      : (_adhkarMissed ? 'لسه مبدأتهاش' : timely.subtitle),
                  done: _adhkarDone,
                  onTap: () {
                    final c = adhkarCategoryForNow();
                    _open(AdhkarReaderScreen(
                      title: c.title,
                      categoryKey: c.key,
                      items: c.items,
                      accent: c.color,
                    ));
                  },
                )),
              ],
            ),
            const SizedBox(height: ThalabSpace.x2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _wirdRow(
                  icon: Icons.fingerprint_rounded,
                  color: DomainHue.tasbih.of(context),
                  title: 'السبحة',
                  detail: _tasbihRounds > 0
                      ? '$_tasbihRounds دورة النهاردة'
                      : 'ابدأ أول دورة',
                  done: _tasbihRounds > 0,
                  onTap: () => _open(const TasbihScreen()),
                )),
                const SizedBox(width: ThalabSpace.x3),
                Expanded(
                    child: _wirdRow(
                  icon: Icons.event_available_rounded,
                  color: DomainHue.calendar.of(context),
                  title: 'سجل الصلاة',
                  detail: _prayerLoggedToday > 0
                      ? '$_prayerLoggedToday من 5 صلوات النهاردة'
                      : 'سجّل صلوات النهاردة',
                  done: _prayerLoggedToday > 0,
                  onTap: () async {
                    await _open(const PrayerLogScreen());
                    final prefs = await SharedPreferences.getInstance();
                    final v = loggedCount(decodePrayerLog(
                        prefs.getString(prayerLogKey(DateTime.now()))));
                    if (mounted) setState(() => _prayerLoggedToday = v);
                  },
                )),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // خلية ورد: مربّع صغير جوّه بطاقة الورد بدل صف طويل. الورد بقى سطح شغل
  // كثيف تشوفه كله من غير سكرول، مش قايمة.
  Widget _wirdRow({
    required IconData icon,
    required Color color,
    required String title,
    required String detail,
    required bool done,
    required VoidCallback onTap,
  }) {
    return ThalabPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: ThalabPalette.surfaceSunken(context),
          borderRadius: BorderRadius.circular(ThalabRadius.inner),
          // حدود خفيفة: الخلايا تبقى أربع أهداف منفصلة، مش لوح واحد.
          border: Border.all(color: ThalabPalette.line(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ThalabIconChip(
                    icon: icon, color: color, size: 26, filled: done),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.bodySm.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.ink(context),
                    ),
                  ),
                ),
                Icon(
                  done ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 15,
                  color: done ? color : ThalabPalette.lineStrong(context),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ThalabType.caption.copyWith(
                fontSize: 10.5,
                color: ThalabPalette.inkSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// رمضان: سطر واحد بيفضل ظاهر طول السنة، وبيفتح التقويم على المناسبات.
  Widget _ramadanRow(int days) {
    return ThalabCard(
      padding:
          const EdgeInsets.symmetric(horizontal: ThalabSpace.x4, vertical: 10),
      elevated: false,
      // كارت العدّاد بقى مدخل الاستعداد: الأيام + خطة الاستعداد في شاشة واحدة.
      onTap: () => _open(const EventPrepScreen()),
      child: Row(
        children: [
          ThalabIconChip(
            icon: Icons.nightlight_round,
            color: DomainHue.calendar.of(context),
            size: 30,
          ),
          const SizedBox(width: ThalabSpace.x3),
          Expanded(
            child: Text(
              days == 0
                  ? 'رمضان كريم — الشهر جاي النهاردة'
                  : 'باقي $days يوم على رمضان',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ThalabType.bodySm.copyWith(
                fontWeight: FontWeight.w700,
                color: ThalabPalette.ink(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// شبكة الوصول السريع: 3 بلاطات في كل صف، كل بلاطة تعرض حالتها الحالية.
  /// أسبوعك مع الورد: سبعة أعمدة لآخر سبعة أيام من سجل العادات الحقيقي،
  /// مقابل هدف اليوم. الأيام مش عدّاد تاني لليوم — النهاردة في كارت الورد،
  /// وهنا الشكل العام للأسبوع.
  Widget _weekCard() {
    final hue = CardKind.wird.color(context);
    final now = DateTime.now();
    String key(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    const dayNames = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    final days = <({DateTime date, int done})>[];
    for (var i = 6; i >= 0; i--) {
      final d =
          DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
      days.add((date: d, done: _habitHistory[key(d)] ?? 0));
    }
    final full =
        days.where((d) => d.done >= _habitGoal && _habitGoal > 0).length;
    final goal = _habitGoal < 1 ? 1 : _habitGoal;

    return ThalabCard(
      kind: CardKind.wird,
      padding: const EdgeInsets.fromLTRB(
          ThalabSpace.x4, ThalabSpace.x3, ThalabSpace.x4, ThalabSpace.x3),
      onTap: () => _open(const WirdLogScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'أسبوعك مع الورد',
                style: ThalabType.h2.copyWith(
                  fontSize: 15,
                  color: ThalabPalette.ink(context),
                ),
              ),
              const SizedBox(width: ThalabSpace.x2),
              ThalabPill(text: '$full من 7 أيام', color: hue),
            ],
          ),
          const SizedBox(height: ThalabSpace.x3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in days)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 8 + (34 * (d.done / goal).clamp(0.0, 1.0)),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: d.done == 0
                              ? ThalabPalette.surfaceSunken(context)
                              : hue.withValues(
                                  alpha: d.done >= goal ? 0.95 : 0.45),
                          borderRadius:
                              BorderRadius.circular(ThalabRadius.pill),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // الاسم كامل ومصغّر لين ما يدخل العمود، بدل اختصارات
                      // زي "أرب" و"خمي" مش بتتقري كأيام.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          dayNames[d.date.weekday - 1],
                          maxLines: 1,
                          style: ThalabType.caption.copyWith(
                            fontSize: 10,
                            color: ThalabPalette.inkTertiary(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tilesGrid() {
    final todayH = HijriCalendar.fromDate(
        DateTime.now().add(Duration(days: _hijriOffset)));
    final monthName = _hijriMonthsAr[(todayH.hMonth - 1).clamp(0, 11)];
    final coords = _prayerTimes?.coordinates;
    final bearing = coords == null ? 0.0 : Qibla(coords).direction;

    final tiles = <_RafiqGridTile>[
      _RafiqGridTile(
        index: 0,
        title: 'المصحف',
        value: '$_khatmahRead',
        subtitle: 'من 604 صفحة',
        kind: CardKind.quran,
        onTap: () => _open(const QuranScreen(), isKhatmah: false),
      ),
      _RafiqGridTile(
        index: 1,
        title: 'القبلة',
        value: '${bearing.round()}°',
        subtitle: _cardinalArabic(bearing),
        kind: CardKind.qibla,
        onTap: () => _open(const QiblaScreen()),
      ),
      _RafiqGridTile(
        index: 2,
        title: 'حصن المسلم',
        value: 'كامل',
        subtitle: 'أذكار اليوم والليلة',
        kind: CardKind.hisn,
        onTap: () => _open(const HisnScreen()),
      ),
      _RafiqGridTile(
        index: 4,
        title: 'التقويم',
        value: '${todayH.hDay}',
        subtitle: '$monthName ${todayH.hYear} هـ',
        kind: CardKind.calendar,
        onTap: () => _open(const HijriEventsScreen(initialTab: 0)),
      ),
      _RafiqGridTile(
        index: 3,
        title: 'تعلّم',
        value: 'اسم اليوم',
        subtitle: 'أسماء الله الحسنى',
        // لون تعلّم مستقل: مش لون حصن المسلم.
        kind: CardKind.learn,
        onTap: () => _open(const LearnScreen()),
      ),
      _RafiqGridTile(
        index: 5,
        title: 'الأدعية',
        value: 'المواقف',
        subtitle: 'سفر • طعام • كرب',
        kind: CardKind.duas,
        onTap: () => _open(const DuasScreen()),
      ),
    ];

    // دوك صغير كثيف: أدوات صغيرة في شريط أفقي، اللون من شيبس الأيقونة
    // والقيمة، والسطح محايد. الشريط بيتزحلق بدل ما الأدوات تكبر.
    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: tiles.length,
        separatorBuilder: (_, __) => const SizedBox(width: ThalabSpace.x2),
        itemBuilder: (_, i) => SizedBox(width: 76, child: tiles[i]),
      ),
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
        // الترتيب زي ترتيب القراءة: هيدر ← هيرو ← ورد ← آية ← أدوات.
        FadeSlideIn(
          delay: ThalabMotion.delayFor(1),
          child: _PrayerHero(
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
        ),
        const SizedBox(height: ThalabSpace.x3),
        _wirdCard(timely, khatmahPctInt, hijriFullText),
        const SizedBox(height: ThalabSpace.x3),
        _verseOfDayCard(),
        const SizedBox(height: ThalabSpace.x3),
        const ThalabSectionHeader('أدواتك',
            padding: EdgeInsets.only(bottom: ThalabSpace.x1)),
        _tilesGrid(),
        const SizedBox(height: ThalabSpace.x3),
        _ramadanRow(ramadanDays),
        const SizedBox(height: ThalabSpace.x3),
        _weekCard(),
      ],
    );
  }
}

class _RafiqGridTile extends StatelessWidget {
  final int index;
  final String title;
  final String value;
  final String subtitle;
  final CardKind kind;
  final VoidCallback onTap;

  const _RafiqGridTile({
    required this.index,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.kind,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ThalabEntrance(
      index: 4 + index,
      child: ThalabCard(
        kind: kind,
        padding:
            const EdgeInsets.symmetric(vertical: ThalabSpace.x3, horizontal: 4),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Builder(builder: (context) {
              final color = kind.color(context);
              return Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(ThalabRadius.inner),
                ),
                child: Icon(kind.icon, color: color, size: 20),
              );
            }),
            const SizedBox(height: 6),
            // خانة الاسم محجوزة لسطرين دايماً، عشان القيم في الصف كله
            // تقعد على خط واحد حتى لو اسم واحد بس اللي بيلف.
            SizedBox(
              height: 30,
              child: Align(
                alignment: Alignment.topCenter,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ThalabType.label.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    color: ThalabPalette.ink(context),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ThalabType.caption.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: kind.color(context),
              ),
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
            const SizedBox(height: ThalabSpace.x2),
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
