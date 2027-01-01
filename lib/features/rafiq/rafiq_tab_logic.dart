part of 'rafiq_tab.dart';

// جزء من نفس مكتبة rafiq_tab.dart، فالدوال دي أعضاء في _RafiqTabState
// و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// منطق تبويب رفيق: التايمر، المزامنة، الإشعارات، التنقل، حساب المواقيت والنصوص.
/// اتقصّ من rafiq_tab.dart زي ما هو، بلا أي تغيير.

extension _RafiqTabLogic on _RafiqTabState {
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
    // لا طلب إذن exact هنا (GEN-24): USE_EXACT_ALARM ممنوح
    // تلقائيًا من أندرويد 13، وقبل أندرويد 12 الدقة حرة، وعلى
    // 12 وحده لا شاشة منح تستطيع إصلاحه بلا إعلان
    // SCHEDULE_EXACT_ALARM المحذوف قصدًا — صف الحالة في مركز
    // الإشعارات يخبر المستخدم باحتمال التأخير بدل زر ميت.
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
      _lastMushafPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
      _khatmaPagesRead = (prefs.getInt('khatmah_pages_read') ?? 0).clamp(
        0,
        604,
      );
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
      _sadaqahStreak = sadaqahEffectiveStreak(
        storedStreak: prefs.getInt(SadaqahPrefs.streakDays) ?? 0,
        lastDoneDate: prefs.getString(SadaqahPrefs.lastDoneDate),
        now: now,
      );
      _sadaqahDoneToday =
          prefs.getString(SadaqahPrefs.lastDoneDate) == sadaqahDayKey(now);
      _hijriOffset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
      _locationName = locLabel;
      _prayerTimes = pt;
    });
  }

  Future<void> _open(Widget screen) async {
    if (!mounted) return;
    await Navigator.push(context, ThalabPageRoute(builder: (_) => screen));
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
    String? prayerKey,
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
            // فرض البانر نفسه سياق عدد بعد الصلاة إن فُتح قسمه
            // من المركز (المعوذات ثلاثًا بعد الفجر والمغرب).
            prayerKey: fard.$1.name,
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
        prayerKey: null,
        gradient: const [Color(0xFF8A2E14), Color(0xFFC65B3C)],
      );
    } else if (hour >= 7 && hour < 12) {
      return (
        title: l10n.adhkarCatSabahTitle,
        subtitle: l10n.rafiqHomeTimelyMorningSubtitle,
        badge: l10n.rafiqHomeTimelyMorningBadge,
        icon: Icons.wb_sunny_rounded,
        categoryKey: 'sabah',
        prayerKey: null,
        gradient: const [Color(0xFFD97706), Color(0xFFD59A2A)],
      );
    } else if (hour >= 15 && hour < 20) {
      return (
        title: l10n.adhkarCatMasaaTitle,
        subtitle: l10n.rafiqHomeTimelyEveningSubtitle,
        badge: l10n.rafiqHomeTimelyEveningBadge,
        icon: Icons.nights_stay_rounded,
        categoryKey: 'masaa',
        prayerKey: null,
        gradient: const [Color(0xFF7C2D12), Color(0xFFC2410C)],
      );
    } else if (hour >= 20 || hour < 4) {
      return (
        title: l10n.adhkarCatNawmTitle,
        subtitle: l10n.rafiqHomeTimelySleepSubtitle,
        badge: l10n.rafiqHomeTimelySleepBadge,
        icon: Icons.bedtime_rounded,
        categoryKey: 'nawm',
        prayerKey: null,
        gradient: const [Color(0xFF171310), Color(0xFF33261B)],
      );
    } else {
      return (
        title: l10n.rafiqHomeTimelyMiddayShort,
        subtitle: l10n.rafiqHomeTimelyMiddaySubtitle,
        badge: l10n.rafiqHomeTimelyMiddayBadge,
        icon: Icons.self_improvement_rounded,
        categoryKey: 'sabah',
        prayerKey: null,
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

  /// جملة بانر رفيق التفاعلية (فكرة ٧): سطر مضغوط واحد،
  /// الجملة مكان التحية الدائمة وتتغير كل ساعتين حسب الوقت:
  /// جملة وقت أو صلاة على النبي أو دعوة أو ذكر، وكل جملة
  /// قصيرة على قد مكانها وجنبها رمز واحد هادئ. ترجع رقم
  /// الفترة والجملة وحدها بلا تفاصيل تحتها، متوازية في
  /// البار مع الثعلب والأيقونات الثابتة لا تتزحزح.
  (int, String) _bannerPhrase() {
    final l10n = AppLocalizations.of(context);
    final slot = DateTime.now().hour ~/ 2;
    final phrases = [
      l10n.rafiqBannerPhrase0,
      l10n.rafiqBannerPhrase1,
      l10n.rafiqBannerPhrase2,
      l10n.rafiqBannerPhrase3,
      l10n.rafiqBannerPhrase4,
      l10n.rafiqBannerPhrase5,
      l10n.rafiqBannerPhrase6,
      l10n.rafiqBannerPhrase7,
      l10n.rafiqBannerPhrase8,
      l10n.rafiqBannerPhrase9,
      l10n.rafiqBannerPhrase10,
      l10n.rafiqBannerPhrase11,
    ];
    return (slot, phrases[slot]);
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

  /// صلاة قادمة خلال ساعة: مؤشر الإشعارات الحقيقي في البانر.
  bool _prayerSoon(DateTime? nextTime) {
    if (nextTime == null) return false;
    final remaining = nextTime.difference(DateTime.now());
    return !remaining.isNegative && remaining <= const Duration(minutes: 60);
  }

  FoxMood _foxMood() {
    final h = DateTime.now().hour;
    return (h >= 22 || h < 4) ? FoxMood.sleepy : FoxMood.idle;
  }

  /// ألوان كارت العدّاد حسب الصلاة القادمة: نفس الأسلوب الليلي
  /// الهادئ والتخطيط، يتغيّر التدرّج والظل واللمسة بهدوء مع
  /// كل صلاة (العصر كما كان حرفيًا). بلا هلال وبلا نجوم.
  ({List<Color> gradient, Color shadow, Color accent}) _countdownPalette(
    Prayer p,
  ) {
    switch (p) {
      case Prayer.fajr:
      case Prayer.none:
        return (
          gradient: const [
            Color(0xFF26335E),
            Color(0xFF161E3A),
            Color(0xFF3E2C40),
          ],
          shadow: const Color(0xFF1B2547),
          accent: const Color(0xFFFFD98A),
        );
      case Prayer.sunrise:
        return (
          gradient: const [
            Color(0xFF54331B),
            Color(0xFF33200F),
            Color(0xFF66401C),
          ],
          shadow: const Color(0xFF3A2412),
          accent: const Color(0xFFFFC98A),
        );
      case Prayer.dhuhr:
        return (
          gradient: const [
            Color(0xFF1B4740),
            Color(0xFF122E30),
            Color(0xFF2C4A38),
          ],
          shadow: const Color(0xFF14332F),
          accent: const Color(0xFFBFE3C8),
        );
      case Prayer.asr:
        return (
          gradient: const [
            Color(0xFF2C184B),
            Color(0xFF17102E),
            Color(0xFF4C2115),
          ],
          shadow: const Color(0xFF231446),
          accent: const Color(0xFFFFD98A),
        );
      case Prayer.maghrib:
        return (
          gradient: const [
            Color(0xFF46204A),
            Color(0xFF2A1533),
            Color(0xFF662E18),
          ],
          shadow: const Color(0xFF331A3D),
          accent: const Color(0xFFFFBE8A),
        );
      case Prayer.isha:
        return (
          gradient: const [
            Color(0xFF1E2752),
            Color(0xFF111833),
            Color(0xFF2E2145),
          ],
          shadow: const Color(0xFF171F42),
          accent: const Color(0xFFC9D4FF),
        );
    }
  }
}
