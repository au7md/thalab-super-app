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
  bool _tasbihOpenTarget = false;
  int _adhkarDoneCount = 0;
  int _adhkarTotal = 0;
  final ScrollController _homeScroll = ScrollController();
  bool _scrolled = false;
  bool _showMini = false;

  /// نبضة الثانية للعدّاد وحده: تحديثها يعيد بناء نص العدّاد
  /// (والشريط المصغّر وشريط المواقيت) فقط، لا الرئيسية كلها
  /// بشبكة أبوابها وظلالها كما كان setState كل ثانية يفعل.
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);
  int _lastMinute = -1;

  @override
  void initState() {
    super.initState();
    // بدء التطبيق وحده يطلب مزامنة كاملة (تدوير نافذة
    // الجدولة) في الخلفية؛ الرجوع من الأركان عرض فقط.
    _refreshWidgets(syncNotifications: true);
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      final now = DateTime.now();
      final todayDash = '${now.year}-${now.month}-${now.day}';
      final adhkarDate = p.getString('adhkar_progress_date');
      final doneToday =
          adhkarDate == todayDash &&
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
    _homeScroll.addListener(_onHomeScroll);
    MainShellScreen.tabIndex.addListener(_onShellTab);
  }

  /// عدّاد الصلاة القادمة: نبضة ثانية للعدّاد المعزول فقط عندما
  /// يكون تبويب رفيق ظاهراً وغير مغطّى، وإعادة بناء كاملة مرة
  /// كل دقيقة لتلحق التواريخ والتحية وذكر الوقت بتغيّرها.
  void _startTimer() {
    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final now = DateTime.now();
      _tick.value = now.millisecondsSinceEpoch ~/ 1000;
      if (now.minute != _lastMinute) {
        _lastMinute = now.minute;
        setState(() {});
      }
    });
  }

  void _onHomeScroll() {
    final y = _homeScroll.hasClients ? _homeScroll.offset : 0.0;
    final scrolled = y > 60;
    final mini = y > 430;
    if (scrolled != _scrolled || mini != _showMini) {
      setState(() {
        _scrolled = scrolled;
        _showMini = mini;
      });
    }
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
    _homeScroll.removeListener(_onHomeScroll);
    _homeScroll.dispose();
    _liveTimer?.cancel();
    _tick.dispose();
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

  /// تحديث عرض الرئيسية والودجات. المزامنة الكاملة للإشعارات
  /// لا تعمل هنا إلا عند بدء التطبيق ([syncNotifications])؛
  /// الخروج من أي ركن كان يطلق إلغاءً وإعادة جدولة مئات
  /// التنبيهات فينافس حركة الرجوع — والتغييرات الفعلية داخل
  /// الأركان تطلب مزامنتها الخلفية المجمّعة بنفسها.
  Future<void> _refreshWidgets({bool syncNotifications = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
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

    if (syncNotifications) {
      RafiqNotificationsService.instance.requestSyncInBackground(
        lat: lat,
        lng: lng,
        params: params,
      );
    } else {
      unawaited(
        RafiqNotificationsService.instance.pushWidgetPrayers(lat, lng, params),
      );
    }

    final timelyKey = _timelyCategoryKey(pt);
    final timelyCat = adhkarCategories()
        .where((c) => c.key == timelyKey)
        .firstOrNull;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    if (!mounted) return;
    setState(() {
      // الاسم يتجدد مع كل رجوع للرئيسية (تغييره من الملف الشخصي
      // كان لا يظهر إلا بإعادة تشغيل التطبيق).
      _userName = (prefs.getString('user_name') ?? '').trim();
      _lastMushafPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
      _tasbihTarget = (prefs.getInt('tasbih_custom_target') ?? 33).clamp(
        1,
        100000,
      );
      _tasbihOpenTarget = prefs.getBool('tasbih_open_target') ?? false;
      final savedCurrent = prefs.getInt('tasbih_current') ?? 0;
      // الهدف المفتوح عدّه يتجاوز الهدف عمدًا فلا يُصفَّر هنا؛
      // السالب وحده يُطهَّر في الحالتين.
      _tasbihCurrent = savedCurrent < 0
          ? 0
          : (!_tasbihOpenTarget && savedCurrent >= _tasbihTarget)
          ? 0
          : savedCurrent;
      _adhkarTotal = timelyCat?.items.length ?? 0;
      _adhkarDoneCount = (prefs.getInt('adhkar_v2_${timelyKey}_$dateKey') ?? 0)
          .clamp(0, _adhkarTotal);
      _hijriOffset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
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
  })
  _getTimelyDhikrVisual() {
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
        gradient: const [Color(0xFF171310), Color(0xFF33261B)],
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

  /// السطر الثاني من التحية ديناميكي حسب وقت اليوم، بنفس فترات
  /// ذكر الوقت (_getTimelyDhikrVisual): فجر/صباح/ظهر/عصر/مساء/ليل.
  /// «صباحك عطر بذكر الله» للصباح فقط، لا تظهر مساءً أو ليلًا.
  String _greetingSubLine() {
    final l10n = AppLocalizations.of(context);
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 7) return l10n.rafiqHomeGreetingFajr;
    if (hour >= 7 && hour < 12) return l10n.rafiqHomeGreetingSub;
    if (hour >= 12 && hour < 15) return l10n.rafiqHomeGreetingNoon;
    if (hour >= 15 && hour < 18) return l10n.rafiqHomeGreetingAsr;
    if (hour >= 18 && hour < 20) return l10n.rafiqHomeGreetingEvening;
    return l10n.rafiqHomeGreetingNight;
  }

  /// الصلاة القادمة ووقتها ونص العدّاد الآن — يُحسب داخل
  /// بانِي العدّاد المعزول كل ثانية دون لمس باقي الشاشة.
  (Prayer, DateTime?, String) _nextPrayerInfo(PrayerTimes? pt) {
    final now = DateTime.now();
    var next = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(next);
    if (next == Prayer.none && pt != null) {
      // بعد العشاء: العدّاد لفجر الغد، والاسم يقرأ فجرًا عبر
      // _prayerName(none) كما كان، بلا تمييز في شريط المواقيت.
      nextTime = tomorrowFajr(pt, now);
    }
    final remaining = nextTime != null
        ? nextTime.difference(now)
        : Duration.zero;
    final h = remaining.inHours.clamp(0, 23).toString();
    final m = (remaining.inMinutes % 60)
        .clamp(0, 59)
        .toString()
        .padLeft(2, '0');
    final sec = (remaining.inSeconds % 60)
        .clamp(0, 59)
        .toString()
        .padLeft(2, '0');
    return (next, nextTime, '$h:$m:$sec');
  }

  FoxMood _foxMood() {
    final h = DateTime.now().hour;
    return (h >= 22 || h < 4) ? FoxMood.sleepy : FoxMood.idle;
  }

  /// رئيسية v15 كما اعتُمدت من المحاكي بالظبط: بنتو كبير متوازن
  /// قابل للتمرير، المصحف بلاطة طويلة وجنبه الأذكار والسبحة،
  /// ثم القبلة والتقويم، فرمضان ورفيقي وملخص ورد اليوم.
  Widget _doorsGrid() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
    final ink = isDark ? FoxBrand.nightInk : const Color(0xFF241D16);
    final muted = isDark ? Colors.white60 : const Color(0xFF665741);

    Widget card({
      required int index,
      required List<Color> colors,
      required Widget child,
      required String label,
      VoidCallback? onTap,
      double? height,
    }) {
      final body = Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: isDark
                ? [
                    ThalabPalette.card(context),
                    ThalabPalette.accent(context).withValues(alpha: 0.10),
                  ]
                : colors,
          ),
          borderRadius: BorderRadius.circular(25),
          boxShadow: isDark
              ? const []
              : [
                  BoxShadow(
                    color: const Color(0xFF50320A).withValues(alpha: 0.10),
                    blurRadius: 25,
                    offset: const Offset(0, 11),
                  ),
                ],
        ),
        child: child,
      );
      return FadeSlideIn(
        delay: Duration(milliseconds: 80 + index * 45),
        child: onTap == null
            ? Semantics(label: label, child: body)
            : PressableScale(semanticLabel: label, onTap: onTap, child: body),
      );
    }

    Text title(String text, {double size = 20}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        height: 1.3,
        fontWeight: FontWeight.w900,
        color: ink,
      ),
    );
    Text sub(String text, {double size = 13.5}) => Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: size, height: 1.55, color: muted),
    );
    Widget scene(Widget child, Color bg, {double size = 68}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark
            ? ThalabPalette.accent(context).withValues(alpha: 0.14)
            : bg,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: child,
    );

    final mushaf = card(
      index: 0,
      height: 246,
      colors: const [Color(0xFFE5F0D2), Color(0xFFFFFDF6)],
      label:
          '${l10n.rafiqHomeTileMushaf}${l10n.commonSemanticSeparator}${l10n.rafiqHomeMushafSurahSub(surahName)}',
      onTap: () => _open(const QuranScreen()),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 4,
            top: -14,
            child: _AlivePulse(
              phase: 0.3,
              float: 1.2,
              child: ClipPath(
                clipper: _RibbonClipper(),
                child: Container(
                  width: 20,
                  height: 60,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFD9B45C), Color(0xFFB98A2E)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: -58,
            bottom: -76,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: const Color(0xFF7A9952).withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              scene(
                Icon(
                  Icons.menu_book_rounded,
                  size: 36,
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF41652F),
                  ),
                ),
                const Color(0xFFDCEBC9),
              ),
              const SizedBox(height: 6),
              title(l10n.rafiqHomeTileMushaf, size: 25),
              const SizedBox(height: 4),
              sub(
                '${l10n.rafiqHomeMushafSurahSub(surahName)}\n${l10n.rafiqHomeFromPage('$_lastMushafPage')}',
                size: 14.5,
              ),
              const SizedBox(height: 10),
              Container(
                height: 8,
                decoration: BoxDecoration(
                  color: ThalabPalette.border(context),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: mushafProgress.clamp(0.02, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF7A9952),
                            Color(0xFFC9A24B),
                            Color(0xFFF36B21),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF41652F),
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.rafiqHomeContinueReading,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final adhkar = card(
      index: 1,
      height: 118,
      colors: const [Color(0xFFFFE7D6), Color(0xFFFFFDF8)],
      label:
          '${l10n.rafiqHomeTileAdhkar}${l10n.commonSemanticSeparator}${timely.title}',
      onTap: () => _open(const AdhkarHubScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: title(l10n.rafiqHomeTileAdhkar, size: 18)),
              SizedBox(
                width: 42,
                height: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 42,
                      height: 42,
                      child: CircularProgressIndicator(
                        value: adhkarProgress,
                        strokeWidth: 5,
                        backgroundColor: ThalabPalette.border(context),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          ThalabPalette.accent(context),
                        ),
                      ),
                    ),
                    Container(
                      width: 31,
                      height: 31,
                      decoration: BoxDecoration(
                        color: isDark
                            ? ThalabPalette.card(context)
                            : Colors.white,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$_adhkarDoneCount/$_adhkarTotal',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: ThalabPalette.readable(
                              context,
                              const Color(0xFFB83A18),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          sub('${timely.title}\n${l10n.rafiqHomeNowTime}', size: 12.5),
        ],
      ),
    );

    final tasbih = card(
      index: 2,
      height: 118,
      colors: const [Color(0xFFE7E1FF), Color(0xFFFFFDF8)],
      label:
          '${l10n.rafiqHomeTileTasbeeh}${l10n.commonSemanticSeparator}${l10n.rafiqHomeQuickTasbih}',
      onTap: () => _open(const TasbihScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: title(l10n.rafiqHomeTileTasbeeh, size: 18)),
              _AlivePulse(
                phase: 0.55,
                float: 1,
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: CustomPaint(
                    painter: _BeadsPainter(isDark),
                    child: Center(
                      child: Text(
                        '$_tasbihCurrent',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: ThalabPalette.readable(
                            context,
                            const Color(0xFF5B43B8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          sub(
            '${l10n.rafiqHomeQuickTasbih}\n${l10n.rafiqHomeRoundOf(_tasbihOpenTarget ? '∞' : '$_tasbihTarget')}',
            size: 12.5,
          ),
        ],
      ),
    );

    final qibla = card(
      index: 3,
      height: 158,
      colors: const [Color(0xFFFFFFFF), Color(0xFFDCEFE9)],
      label:
          '${l10n.rafiqHomeTileQibla}${l10n.commonSemanticSeparator}${bearing.round()}° ${_cardinalArabic(bearing)}',
      onTap: () => _open(const QiblaScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          scene(
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF2E7D6B),
                  ),
                  width: 2,
                ),
              ),
              child: CustomPaint(painter: _QiblaCompassPainter(bearing)),
            ),
            const Color(0xFFC9E6DC),
            size: 56,
          ),
          const SizedBox(height: 3),
          title(l10n.rafiqHomeTileQibla, size: 19),
          const SizedBox(height: 4),
          sub('${bearing.round()}°\n${_cardinalArabic(bearing)}'),
        ],
      ),
    );

    final calendar = card(
      index: 4,
      height: 158,
      colors: const [Color(0xFFFFFFFF), Color(0xFFE2E8F7)],
      label:
          '${l10n.rafiqHomeTileCalendar}${l10n.commonSemanticSeparator}${l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear)}',
      onTap: () => _open(const HijriEventsScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          scene(
            Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 32,
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF4A63A8),
                  ),
                ),
                Positioned(
                  bottom: 4,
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
            const Color(0xFFCFDBF5),
            size: 56,
          ),
          const SizedBox(height: 3),
          title(l10n.rafiqHomeTileCalendar, size: 19),
          const SizedBox(height: 4),
          sub(
            '${todayH.hDay} $monthName\n${todayH.hYear} ${l10n.rafiqHomeHijriShort}',
          ),
        ],
      ),
    );

    final ramadanText = todayH.hMonth == ramadanMonth
        ? l10n.ramadanCardValueDay(todayH.hDay)
        : (ramadanDays == 0
              ? l10n.ramadanToday
              : l10n.rafiqHomeRamadanRemainingLong(ramadanDays));
    final ramadan = card(
      index: 5,
      height: 122,
      colors: const [Color(0xFFFFF3D6), Color(0xFFFFFDF8)],
      label:
          '${l10n.moreToolRamadanTitle}${l10n.commonSemanticSeparator}$ramadanText',
      onTap: () => _open(const RamadanModeScreen()),
      child: Row(
        children: [
          scene(
            _AlivePulse(
              phase: 0.15,
              float: 2,
              child: Icon(
                Icons.nightlight_round,
                size: 36,
                color: ThalabPalette.readable(context, const Color(0xFFB9821E)),
              ),
            ),
            const Color(0xFFFFE3A3),
            size: 62,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(l10n.moreToolRamadanTitle),
                const SizedBox(height: 4),
                sub(ramadanText),
              ],
            ),
          ),
        ],
      ),
    );

    final rafiqi = card(
      index: 6,
      height: 122,
      colors: const [Color(0xFFEEF3E2), Color(0xFFFFFDF8)],
      label:
          '${l10n.rafiqHomeTileRafiqi}${l10n.commonSemanticSeparator}${l10n.rafiqHomeRafiqiValue}',
      onTap: () => _open(const RafiqiScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(l10n.rafiqHomeTileRafiqi),
          const SizedBox(height: 4),
          sub(l10n.rafiqHomeRafiqiValue),
          const SizedBox(height: 15),
          Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (var d = 0; d < (c.maxWidth / 10).floor(); d++)
                            Container(
                              width: 5,
                              height: 3,
                              color: ThalabPalette.readable(
                                context,
                                const Color(0xFFB7A888),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                Container(
                  width: i == 2 ? 21 : 15,
                  height: i == 2 ? 21 : 15,
                  decoration: BoxDecoration(
                    color: i == 2
                        ? ThalabPalette.accent(context).withValues(alpha: 0.25)
                        : (isDark ? ThalabPalette.card(context) : Colors.white),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == 2
                          ? const Color(0xFFF36B21)
                          : const Color(0xFF9DB38A),
                      width: 4,
                    ),
                    boxShadow: i == 2
                        ? [
                            BoxShadow(
                              color: const Color(0xFFF36B21)
                                  .withValues(alpha: 0.14),
                              blurRadius: 0,
                              spreadRadius: 7,
                            ),
                          ]
                        : const [],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    Widget summaryNum(String value, String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 19,
                height: 1.3,
                fontWeight: FontWeight.w900,
                color: ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(fontSize: 12, height: 1.3, color: muted),
            ),
          ),
        ],
      ),
    );

    final summary = card(
      index: 7,
      height: 146,
      colors: const [Color(0xFFFFFFFF), Color(0xFFF4EAD6)],
      label: l10n.rafiqHomeTodayWird,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(l10n.rafiqHomeTodayWird),
          const SizedBox(height: 4),
          sub(l10n.rafiqHomeTodayWirdSub),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: summaryNum(
                  '$_adhkarDoneCount/$_adhkarTotal',
                  timely.title,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: summaryNum(
                  l10n.rafiqHomePageLabel('$_lastMushafPage'),
                  l10n.rafiqHomeTileMushaf,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: summaryNum(
                  '$_tasbihCurrent',
                  l10n.rafiqHomeTasbihCountLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 112, child: mushaf),
            const SizedBox(width: 10),
            Expanded(
              flex: 88,
              child: Column(
                children: [adhkar, const SizedBox(height: 10), tasbih],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: qibla),
            const SizedBox(width: 10),
            Expanded(child: calendar),
          ],
        ),
        const SizedBox(height: 10),
        ramadan,
        const SizedBox(height: 10),
        rafiqi,
        const SizedBox(height: 10),
        summary,
        const SizedBox(height: 18),
        // نهاية نظيفة: الرسالة وحدها، بلا سطر شرح تحتها.
        FadeSlideIn(
          delay: const Duration(milliseconds: 440),
          child: Text(
            l10n.rafiqHomeEndTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w900,
              color: ThalabPalette.readable(context, const Color(0xFF41652F)),
            ),
          ),
        ),
      ],
    );
  }

  /// شريط المواقيت الستة تحت ويدجت الصلاة، والقادمة مميزة برتقاليًا.
  /// بعد العشاء القادمة فجر الغد: يُظلَّل الفجر كغيره ويعرض وقت
  /// الغد لا وقت فجر اليوم المنقضي (nextPrayer يرجع none حينها).
  Widget _timesRail(PrayerTimes? pt, Prayer nextPrayer) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final afterIsha =
        pt != null &&
        nextPrayer == Prayer.none &&
        DateTime.now().isAfter(pt.isha);
    final highlighted = afterIsha ? Prayer.fajr : nextPrayer;
    final entries = <(Prayer, DateTime?)>[
      (Prayer.fajr, afterIsha ? tomorrowFajr(pt, DateTime.now()) : pt?.fajr),
      (Prayer.sunrise, pt?.sunrise),
      (Prayer.dhuhr, pt?.dhuhr),
      (Prayer.asr, pt?.asr),
      (Prayer.maghrib, pt?.maghrib),
      (Prayer.isha, pt?.isha),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? ThalabPalette.card(context) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: const Color(0xFF50320A).withValues(alpha: 0.09),
                  blurRadius: 22,
                  offset: const Offset(0, 9),
                ),
              ],
      ),
      child: Row(
        children: [
          for (final e in entries)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 6),
                decoration: BoxDecoration(
                  color: e.$1 == highlighted
                      ? const Color(0xFFF36B21)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _prayerName(e.$1),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: e.$1 == highlighted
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
                          fontSize: 14.5,
                          height: 1.35,
                          fontWeight: FontWeight.w900,
                          color: e.$1 == highlighted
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
    final (nextPrayer, nextTime, countdownText) = _nextPrayerInfo(pt);

    return ColoredBox(
      color: Colors.transparent, // تدرّج سماوي من خلفية التطبيق
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // خلفية تتبع لون الثيم المختار ووضع الفاتح/الداكن.
            // شفاف: تدرّج «سماوي» المعتمد خلف الشاشة كلها.
            colors: [Colors.transparent, Colors.transparent],
          ),
        ),
        child: Stack(
          children: [
            ListView(
              controller: _homeScroll,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 102),
              children: [
                // رأس v15: الثعلب يمينًا بخلفية شفافة مندمجًا مع الخلفية،
                // التحية كاملة في النص، والإشعارات يسارًا.
                FadeSlideIn(
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        SizedBox(
                          width: ThalabTouch.min,
                          height: 52,
                          child: Center(
                            // تنفّس الثعلب معزول الرسم عن باقي الرأس.
                            child: RepaintBoundary(
                              child: FoxMascot(
                                size: 40,
                                mood: _foxMood(),
                                showBadge: false,
                              ),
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
                                    fontSize: 13.5,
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
                                  _greetingSubLine(),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white60
                                        : const Color(0xFF5D7A4C),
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
                            height: 52,
                            child: Center(
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? ThalabPalette.card(context)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: isDark
                                      ? const []
                                      : [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.06,
                                            ),
                                            blurRadius: 10,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                ),
                                child: Icon(
                                  Icons.notifications_none_rounded,
                                  color: ThemeController.instance.accent.value
                                      .primaryOnSurface(isDark),
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // هيرو الصلاة الليلي كما في محاكي v15: عدّاد حي والتاريخان،
                // بلا جرس وبلا خط مواقيت داخلي وبلا تنبيه قبلي.
                FadeSlideIn(
                  delay: const Duration(milliseconds: 60),
                  child: PressableScale(
                    semanticLabel:
                        '${l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer))}'
                        '${l10n.commonSemanticSeparator}'
                        '${l10n.rafiqHomeRemainingToAdhan} $countdownText',
                    onTap: () => _open(const PrayerTimesScreen()),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      padding: const EdgeInsets.fromLTRB(16, 17, 16, 16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Color(0xFF2C184B),
                            Color(0xFF17102E),
                            Color(0xFF4C2115),
                          ],
                          stops: [0, 0.62, 1],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF231446)
                                .withValues(alpha: 0.28),
                            blurRadius: 34,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          const PositionedDirectional(
                            start: 18,
                            top: 0,
                            child: _AlivePulse(
                              phase: 0.2,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.star_rounded,
                                    size: 12,
                                    color: Color(0xFFFFD98A),
                                  ),
                                  SizedBox(width: 7),
                                  Icon(
                                    Icons.circle,
                                    size: 3,
                                    color: Color(0xFFFFD98A),
                                  ),
                                  SizedBox(width: 5),
                                  Icon(
                                    Icons.star_rounded,
                                    size: 12,
                                    color: Color(0xFFFFD98A),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const PositionedDirectional(
                            end: 18,
                            top: -4,
                            child: _AlivePulse(
                              phase: 0.65,
                              float: 2.5,
                              child: Icon(
                                Icons.nightlight_round,
                                size: 27,
                                color: Color(0xFFFFD98A),
                              ),
                            ),
                          ),
                          Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.26),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 15,
                                      color: Color(0xFFFFD98A),
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        resolveLocationLabel(
                                          l10n,
                                          _locationName,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          height: 1.35,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 11),
                              // العدّاد وحده يُبنى كل ثانية؛ اسم
                              // الصلاة ووقتها معه لينقلبا عند الحدّ.
                              ValueListenableBuilder<int>(
                                valueListenable: _tick,
                                builder: (_, __, ___) {
                                  final (np, nt, cd) = _nextPrayerInfo(pt);
                                  return Column(
                                    children: [
                                      Text(
                                        l10n.rafiqHomeNextPrayer(
                                          _prayerName(np),
                                        ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          height: 1.35,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          cd,
                                          textDirection: TextDirection.ltr,
                                          maxLines: 1,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 46,
                                            height: 1.1,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Text(
                                        l10n.rafiqHomeUntilAdhan(
                                          _prayerName(np),
                                          _formatTime(nt),
                                        ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFFF2DFC8),
                                          fontSize: 14.5,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 11),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                  ),
                                ),
                                child: Text(
                                  '$hijriFullText  •  $gregorianText',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    height: 1.6,
                                    fontWeight: FontWeight.w700,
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
                const SizedBox(height: 11),
                ValueListenableBuilder<int>(
                  valueListenable: _tick,
                  builder: (_, __, ___) => RepaintBoundary(
                    child: _timesRail(pt, _nextPrayerInfo(pt).$1),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.rafiqHomeArkanak,
                        style: TextStyle(
                          fontSize: 23,
                          height: 1.3,
                          fontWeight: FontWeight.w900,
                          color: isDark ? FoxBrand.nightInk : FoxBrand.charcoal,
                        ),
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: _scrolled ? 0 : 1,
                      duration: const Duration(milliseconds: 400),
                      child: Text(
                        l10n.rafiqHomeScrollDown,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF8A7A63),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                RepaintBoundary(child: _doorsGrid()),
              ],
            ),
            Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: AnimatedSlide(
                  offset: _showMini ? Offset.zero : const Offset(0, -1.6),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: _showMini ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF231640)
                              .withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF231446)
                                  .withValues(alpha: 0.3),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _tick,
                          builder: (_, __, ___) {
                            final (np, _, cd) = _nextPrayerInfo(pt);
                            return Text.rich(
                              TextSpan(
                                text:
                                    '${_prayerName(np)} ${l10n.rafiqHomeAfter} ',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                                children: [
                                  TextSpan(
                                    text: cd,
                                    style: const TextStyle(
                                      color: Color(0xFFFFB27A),
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// حبات سبحة منقطة حول العدد كما في بطاقة v15.
class _BeadsPainter extends CustomPainter {
  final bool isDark;
  const _BeadsPainter(this.isDark);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      size.shortestSide / 2 - 3,
      Paint()..color = isDark ? ThalabPalette.nightSoft : Colors.white,
    );
    final bead = Paint()..color = const Color(0xFF7A5FD0);
    for (var i = 0; i < 18; i++) {
      final a = i * 3.141592653589793 / 9;
      // تقريب جيب/جيب تمام كافٍ لنقاط صغيرة.
      final x = center.dx + 18 * _trig(a, true);
      final y = center.dy + 18 * _trig(a, false);
      canvas.drawCircle(Offset(x, y), 2.6, bead);
    }
  }

  double _trig(double a, bool cos) {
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
  bool shouldRepaint(_BeadsPainter old) => old.isDark != isDark;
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
  const _AlivePulse({required this.child, this.phase = 0, this.float = 1.2});
  @override
  State<_AlivePulse> createState() => _AlivePulseState();
}

class _AlivePulseState extends State<_AlivePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _animationsDisabled = false;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
      value: widget.phase % 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تقليل الحركة: المتحكم يقف فعلًا لا يعرض ثابتًا وهو يدور
    // في الخلفية مستهلكًا نبضات بلا مشاهد.
    final disabled = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    // مغطاة بشاشة ركن مدفوعة: النبض يقف تمامًا فلا ينافس
    // انتقال الفتح/الرجوع، ويستأنف عند عودة الرئيسية للواجهة.
    final covered = !(ModalRoute.isCurrentOf(context) ?? true);
    if (disabled != _animationsDisabled || covered != _covered) {
      _animationsDisabled = disabled;
      _covered = covered;
      if (disabled || covered) {
        _c.stop();
      } else {
        _c.repeat(reverse: true);
      }
    } else if (!disabled && !covered && !_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_animationsDisabled) {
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
        center.dx + dir.dx * (radius - 6),
        center.dy + dir.dy * (radius - 6),
      )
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
