import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:adhan/adhan.dart';
import 'package:quran/quran.dart' as quran;
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'core/theme.dart';
import 'core/thalab_background.dart';
import 'core/prayer_calc.dart';
import 'core/tab_back_guard.dart';
import 'core/rafiq_notifications_service.dart';
import 'widgets/floating_nav_bar.dart';
import 'features/onboarding/splash_screen.dart';
import 'core/fox_mascot.dart';
import 'core/ui_kit.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/rafiq/tasbih_screen.dart';
import 'features/rafiq/adhkar_screen.dart';
import 'features/rafiq/prayer_times_screen.dart';
import 'features/rafiq/notifications_hub_screen.dart';
import 'features/rafiq/quran_screen.dart';
import 'features/rafiq/qibla_screen.dart';
import 'features/rafiq/hijri_events_screen.dart';
import 'features/more/more_hub_screen.dart';
import 'features/more/academic/academic_hub.dart';
import 'features/more/productivity/productivity_suite.dart';
import 'features/more/focus/pomodoro_screen.dart';
import 'features/more/vault2/vault2_screen.dart';
import 'features/more/system/profile_and_settings.dart';
import 'features/media/gallery_screen.dart';
import 'features/music/music_studio_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // الخطوط محزومة داخل التطبيق (assets/google_fonts) فلا تنزيل من الشبكة وقت التشغيل.
  GoogleFonts.config.allowRuntimeFetching = false;
  // قبل أول إطار: الثيم فقط (قراءة سريعة) حتى لا يظهر وميض ألوان.
  // باقي التهيئة (الإشعارات والمناطق الزمنية) تعمل في الخلفية أثناء الافتتاحية،
  // فيفتح التطبيق فوراً بدل الانتظار حتى 8 ثوانٍ.
  try {
    await ThemeController.instance.load().timeout(const Duration(seconds: 2));
  } catch (e) {
    debugPrint('Theme load failed: $e');
  }
  runApp(ThalabApp(boot: _bootServices()));
}

/// تهيئة الخدمات الثقيلة بالتوازي مع شاشة الافتتاح. لا تُرمي أخطاء أبداً.
Future<void> _bootServices() async {
  try {
    await RafiqNotificationsService.instance
        .init()
        .timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('Notifications init failed: $e');
  }
}

class ThalabApp extends StatelessWidget {
  /// تنتهي عند اكتمال تهيئة الخدمات في الخلفية (تنتظرها شاشة الافتتاح بحدّ أقصى).
  final Future<void>? boot;
  const ThalabApp({super.key, this.boot});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.mode,
      builder: (_, currentMode, __) {
        return ValueListenableBuilder<ThalabAccentPreset>(
          valueListenable: ThemeController.instance.accent,
          builder: (_, currentAccent, __) {
            return MaterialApp(
              title: 'الثعلب',
              debugShowCheckedModeBanner: false,
              theme: ThalabTheme.buildLightTheme(currentAccent),
              darkTheme: ThalabTheme.buildDarkTheme(currentAccent),
              themeMode: currentMode,
              builder: (context, child) =>
                  ThalabBackground(child: child ?? const SizedBox.shrink()),
              locale: const Locale('ar', 'EG'),
              supportedLocales: const [Locale('ar', 'EG')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: SplashScreen(
                boot: boot,
                homeBuilder: (_) => const MainShellScreen(),
                onboardingBuilder: (_) => OnboardingScreen(
                  homeBuilder: (_) => const MainShellScreen(),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  /// التبويب الحالي. الصفحات الثقيلة (رفيق) تستمع له لتوقف تحديثاتها وهي مخفية.
  static final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _QuickAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction(this.label, this.icon, this.color, this.onTap);
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;
  final Set<int> _visited = {0};
  DateTime? _lastBack;
  bool _exitHint = false;

  final List<Widget> _pages = const [
    RafiqTab(),
    MediaTab(),
    MusicTab(),
    MoreToolsTab(),
  ];

  @override
  void initState() {
    super.initState();
    MainShellScreen.tabIndex.value = 0;
  }

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visited.add(index);
    });
    MainShellScreen.tabIndex.value = index;
  }

  /// زر الرجوع: التبويب يخلّص شغله أولاً (تحديد/بحث/ألبوم) ← ثم العودة لرفيق ← ثم ضغطتان للخروج.
  void _onBack(bool didPop, Object? result) {
    if (didPop) return;
    if (TabBackGuard.isBusy(_selectedIndex)) return;
    if (_selectedIndex != 0) {
      _select(0);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    setState(() => _exitHint = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _exitHint = false);
    });
  }

  Future<void> _openScreen(Widget screen, {bool? khatmah}) async {
    if (khatmah != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('quran_is_khatmah_entry', khatmah);
    }
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  List<_QuickAction> _quickActionsFor(int tab) {
    switch (tab) {
      case 0:
        return [
          _QuickAction('المصحف', Icons.menu_book_rounded, const Color(0xFF1E7E6C),
              () => _openScreen(const QuranScreen(), khatmah: false)),
          _QuickAction('ختمتي', Icons.auto_stories_rounded, const Color(0xFF0F766E),
              () => _openScreen(const QuranScreen(), khatmah: true)),
          _QuickAction('الأذكار', Icons.wb_sunny_rounded, const Color(0xFFF59E0B),
              () => _openScreen(const AdhkarScreen(initialTabIndex: 0))),
          _QuickAction('السبحة', Icons.radio_button_checked_rounded, ThalabTheme.foxOrange,
              () => _openScreen(const TasbihScreen())),
          _QuickAction('القبلة', Icons.explore_rounded, const Color(0xFF2563EB),
              () => _openScreen(const QiblaScreen())),
          _QuickAction('المواقيت', Icons.access_time_filled_rounded, const Color(0xFF0369A1),
              () => _openScreen(const PrayerTimesScreen(initialTab: 0))),
        ];
      case 2:
        return [
          _QuickAction('المفضلة', Icons.favorite_rounded, const Color(0xFFE11D48),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 2))),
          _QuickAction('قوائم التشغيل', Icons.queue_music_rounded, const Color(0xFF7C3AED),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 3))),
          _QuickAction('المجلدات', Icons.folder_rounded, const Color(0xFF2563EB),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 1))),
          _QuickAction('التسجيلات', Icons.mic_rounded, const Color(0xFF0D9488),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 4))),
        ];
      case 3:
        return [
          _QuickAction('ركن الطلاب', Icons.school_rounded, ThalabTheme.foxOrange,
              () => _openScreen(const StudentHubScreen())),
          _QuickAction('واحة التركيز', Icons.timer_rounded, const Color(0xFF0D9488),
              () => _openScreen(const PomodoroProScreen())),
          _QuickAction('العادات', Icons.checklist_rounded, const Color(0xFF2563EB),
              () => _openScreen(const IntegratedHabitScreen())),
          _QuickAction('الخزنة', Icons.enhanced_encryption_rounded,
              const Color(0xFF6D28D9), () => _openScreen(const Vault2Screen())),
          _QuickAction('الإعدادات', Icons.settings_rounded, const Color(0xFF64748B),
              () => _openScreen(const AppSettingsScreen())),
        ];
      default:
        return const [];
    }
  }

  void _showQuickActions(int tab) {
    final actions = _quickActionsFor(tab);
    if (actions.isEmpty) return;
    const titles = ['اختصارات رفيق', '', 'اختصارات الموسيقى', 'اختصارات المزيد'];
    const moods = [FoxMood.praying, FoxMood.camera, FoxMood.listening, FoxMood.studying];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => _QuickActionsSheet(
        title: titles[tab],
        mood: moods[tab],
        actions: actions,
        onPick: (a) {
          Navigator.pop(sheetCtx);
          a.onTap();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _onBack,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              for (var i = 0; i < _pages.length; i++)
                if (_visited.contains(i))
                  Positioned.fill(
                    child: Offstage(
                      offstage: _selectedIndex != i,
                      child: TickerMode(
                        enabled: _selectedIndex == i,
                        child: AnimatedOpacity(
                          opacity: _selectedIndex == i ? 1 : 0,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          child: AnimatedSlide(
                            offset: _selectedIndex == i ? Offset.zero : const Offset(0, 0.025),
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutCubic,
                            child: _pages[i],
                          ),
                        ),
                      ),
                    ),
                  ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 96,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _exitHint ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: theme.brightness == Brightness.dark
                              ? const Color(0xFF2C2F36)
                              : const Color(0xFF3A322C),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'اضغط مرة أخرى للخروج 🦊',
                          style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ThalabFloatingNavBar(
          currentIndex: _selectedIndex,
          onTap: _select,
          onLongPress: _showQuickActions,
        ),
      ),
    );
  }
}

/// ورقة الاختصارات السريعة (ضغطة مطوّلة على أي قسم في الشريط السفلي).
class _QuickActionsSheet extends StatelessWidget {
  final String title;
  final FoxMood mood;
  final List<_QuickAction> actions;
  final ValueChanged<_QuickAction> onPick;

  const _QuickActionsSheet({
    required this.title,
    required this.mood,
    required this.actions,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      margin: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottom),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: theme.dividerColor.withOpacity(0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: theme.dividerColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FoxMascot(size: 40, mood: mood, showBadge: false),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final w = (c.maxWidth - 20) / 3;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final a in actions)
                    SizedBox(
                      width: w,
                      child: PressableScale(
                        onTap: () => onPick(a),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                          decoration: BoxDecoration(
                            color: a.color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: a.color.withOpacity(0.28)),
                          ),
                          child: Column(
                            children: [
                              Icon(a.icon, color: a.color, size: 26),
                              const SizedBox(height: 7),
                              Text(
                                a.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

({int surah, int verse, String text, int page}) _verseOfTheDay(DateTime now) {
  final dayOfYear = (DateTime(now.year, now.month, now.day)
              .difference(DateTime(now.year, 1, 1))
              .inHours /
          24)
      .round();
  var total = 0;
  for (var s = 1; s <= 114; s++) {
    total += quran.getVerseCount(s);
  }
  var target = (dayOfYear * 7 + now.year) % total;
  for (var s = 1; s <= 114; s++) {
    final count = quran.getVerseCount(s);
    if (target < count) {
      final v = target + 1;
      return (
        surah: s,
        verse: v,
        text: quran.getVerse(s, v, verseEndSymbol: false),
        page: quran.getPageNumber(s, v),
      );
    }
    target -= count;
  }
  return (surah: 1, verse: 1, text: quran.getVerse(1, 1, verseEndSymbol: false), page: 1);
}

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
  List<int> _weekPrayers = List<int>.filled(7, 0);
  bool _adhkarMissed = false;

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
      final week = <int>[];
      for (var i = 6; i >= 0; i--) {
        final d = now.subtract(Duration(days: i));
        var done = 0;
        for (final k in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
          if ((p.getInt('prayer_log_${d.year}_${d.month}_${d.day}_$k') ?? 0) > 0) done++;
        }
        week.add(done);
      }
      final todayDash = '${now.year}-${now.month}-${now.day}';
      final adhkarDate = p.getString('adhkar_progress_date');
      final doneToday = adhkarDate == todayDash && (p.getInt('adhkar_completed_today') ?? 0) > 0;
      setState(() {
        _userName = (p.getString('user_name') ?? '').trim();
        _weekPrayers = week;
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
        content: Text('فعّل الإشعارات من إعدادات الهاتف حتى يصلك الأذان في وقته'),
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
    final lat = prefs.getDouble('saved_lat') ?? prefs.getDouble('prayer_lat') ?? 30.0444;
    final lng = prefs.getDouble('saved_lng') ?? prefs.getDouble('prayer_lng') ?? 31.2357;
    final locLabel = prefs.getString('saved_loc_name') ?? 'القاهرة، مصر';

    final params = prayerParamsFor(lat, lng);
    params.madhab = Madhab.shafi;
    final pt = PrayerTimes(Coordinates(lat, lng), DateComponents.from(DateTime.now()), params);

    RafiqNotificationsService.instance.syncAllScheduledNotifications(
      lat: lat,
      lng: lng,
      params: params,
    );

    if (!mounted) return;
    setState(() {
      _khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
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
          gradient: const [Color(0xFF1E3A5F), Color(0xFF3B6E9C), Color(0xFFD98236)],
          skyIcon: Icons.wb_twilight_rounded,
          periodBadge: 'نسائم الفجر',
          accentText: const Color(0xFFFFE4C4),
        );
      case Prayer.sunrise:
      case Prayer.dhuhr:
        return (
          gradient: const [Color(0xFF1976D2), Color(0xFF42A5F5), Color(0xFF64B5F6)],
          skyIcon: Icons.wb_sunny_rounded,
          periodBadge: 'ضياء الظهيرة',
          accentText: Colors.white,
        );
      case Prayer.asr:
        return (
          gradient: const [Color(0xFFD96B14), Color(0xFFF39237), Color(0xFFF7B267)],
          skyIcon: Icons.wb_sunny_outlined,
          periodBadge: 'أصيل العصر',
          accentText: Colors.white,
        );
      case Prayer.maghrib:
        return (
          gradient: [Color(0xFF4A1D5C), Color(0xFFA8385D), ThalabTheme.foxOrange],
          skyIcon: Icons.nights_stay_outlined,
          periodBadge: 'شفق المغرب',
          accentText: const Color(0xFFFFE8D6),
        );
      case Prayer.isha:
        return (
          gradient: const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)],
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

  static const List<String> _weekLetters = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

  Widget _weekStripCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final doneDays = _weekPrayers.where((d) => d == 5).length;
    final hasAnyLog = _weekPrayers.any((d) => d > 0);
    return FadeSlideIn(
      delay: const Duration(milliseconds: 120),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('التزامك بالصلاة (7 أيام)',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
                ),
                Text('$doneDays من 7 أيام كاملة',
                    style: TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w800, color: ThalabTheme.foxOrange)),
              ],
            ),
            const SizedBox(height: 14),
            if (!hasAnyLog)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'سجّل صلواتك من سجل الصلوات، والتزامك هيظهر هنا يوم بيوم.',
                  style: TextStyle(fontSize: 12, height: 1.5, color: thalabMuted(context)),
                ),
              ),
            SizedBox(
              height: 66,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (i) {
                  final d = _weekPrayers[i];
                  final day = DateTime.now().subtract(Duration(days: 6 - i));
                  final full = d == 5;
                  final color = full ? const Color(0xFF1B8A5A) : ThalabTheme.foxOrange;
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(d == 0 && !hasAnyLog ? '–' : '$d',
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: thalabMuted(context))),
                        const SizedBox(height: 4),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: d / 5),
                          duration: Duration(milliseconds: 500 + i * 60),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, __) => Container(
                            width: 22,
                            height: 34 * v + 4,
                            decoration: BoxDecoration(
                              color: d == 0
                                  ? (isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder)
                                  : color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(_weekLetters[day.weekday % 7],
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: i == 6 ? FontWeight.w900 : FontWeight.w600,
                                color: i == 6 ? ThalabTheme.foxOrange : thalabMuted(context))),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _verseOfDayCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = ThalabTheme.foxOrange;
    final v = _verseOfTheDay(DateTime.now());
    return FadeSlideIn(
      child: PressableScale(
        onTap: () => _open(QuranPageReaderScreen(
          initialPage: v.page,
          onDownloadAllRequested: () {},
        )),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accent.withOpacity(isDark ? 0.20 : 0.10),
                theme.cardColor,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: accent.withOpacity(0.28)),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -16,
                top: -16,
                child: Icon(Icons.format_quote_rounded,
                    size: 120, color: accent.withOpacity(0.07)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 10, 18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.16),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.auto_stories_rounded, size: 16, color: accent),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'آية اليوم',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Text(
                          'ص ${v.page}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                        IconButton(
                          tooltip: 'مشاركة الآية',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.share_rounded, size: 19, color: accent),
                          onPressed: () => Share.share(
                            '﴿${v.text}﴾\n— سورة ${quran.getSurahNameArabic(v.surah)} • آية ${v.verse}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '﴿${v.text}﴾',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      // الوضع الليلي: أبيض صريح وخط أكبر وتباعد أوسع حتى تبان
                      // الحركات (التشكيل) بوضوح على الخلفية الغامقة.
                      style: GoogleFonts.amiriQuran(
                        fontSize: isDark ? 22 : 19.5,
                        height: isDark ? 2.25 : 2.05,
                        letterSpacing: isDark ? 0.2 : 0,
                        color: isDark
                            ? Colors.white
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'سورة ${quran.getSurahNameArabic(v.surah)} • آية ${v.verse}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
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

  String _greetingLine() =>
      _userName.isEmpty
          ? 'السلام عليكم ورحمة الله وبركاته'
          : 'السلام عليكم يا $_userName';

  String _phaseLine() {
    final h = DateTime.now().hour;
    if (h >= 4 && h < 7) return 'بارك الله في فجرك 🌅';
    if (h >= 7 && h < 12) return 'صباحك نور وبركة ☀️';
    if (h >= 12 && h < 15) return 'ظهيرة هادئة وذكر دائم 🌤️';
    if (h >= 15 && h < 18) return 'عصرك طيّب ومبارك 🍂';
    if (h >= 18 && h < 21) return 'مساؤك طمأنينة 🌇';
    return 'ليلتك سكينة 🌙';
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
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    ThalabTheme.foxOrange.withOpacity(0.35),
                    ThalabTheme.foxOrange.withOpacity(0.0),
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

  Widget _shortcutsStrip() {
    final items = <({String label, IconData icon, Color color, VoidCallback onTap})>[
      (
        label: 'المصحف',
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF1E7E6C),
        onTap: () => _open(const QuranScreen(), isKhatmah: false),
      ),
      (
        label: 'الأذكار',
        icon: Icons.wb_sunny_rounded,
        color: const Color(0xFFF59E0B),
        onTap: () => _open(const AdhkarScreen(initialTabIndex: 0)),
      ),
      (
        label: 'السبحة',
        icon: Icons.radio_button_checked_rounded,
        color: ThalabTheme.foxOrange,
        onTap: () => _open(const TasbihScreen()),
      ),
      (
        label: 'القبلة',
        icon: Icons.explore_rounded,
        color: const Color(0xFF2563EB),
        onTap: () => _open(const QiblaScreen()),
      ),
      (
        label: 'حصن المسلم',
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFF7C3AED),
        onTap: () => _open(const AdhkarScreen(initialTabIndex: 5)),
      ),
      (
        label: 'التقويم',
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _open(const HijriEventsScreen(initialTab: 0)),
      ),
      (
        label: 'المواقيت',
        icon: Icons.access_time_filled_rounded,
        color: const Color(0xFF0369A1),
        onTap: () => _open(const PrayerTimesScreen(initialTab: 0)),
      ),
      (
        label: 'التنبيهات',
        icon: Icons.notifications_active_rounded,
        color: const Color(0xFFBE123C),
        onTap: () => _open(const NotificationsHubScreen()),
      ),
    ];
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final it = items[i];
          return FadeSlideIn(
            delay: Duration(milliseconds: 80 + i * 60),
            child: PressableScale(
              onTap: it.onTap,
              child: SizedBox(
                width: 70,
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            it.color.withOpacity(0.30),
                            it.color.withOpacity(0.10),
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        border: Border.all(color: it.color.withOpacity(0.42)),
                      ),
                      child: Icon(it.icon, color: it.color, size: 27),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      it.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int khatmahPctInt = ((_khatmahRead / 604) * 100).clamp(0, 100).round();
    final timely = _getTimelyDhikrVisual();
    final todayH = HijriCalendar.fromDate(DateTime.now().add(Duration(days: _hijriOffset)));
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
    final remaining = nextTime != null ? nextTime.difference(DateTime.now()) : Duration.zero;
    final remHours = remaining.inHours.clamp(0, 23).toString().padLeft(2, '0');
    final remMins = (remaining.inMinutes % 60).clamp(0, 59).toString().padLeft(2, '0');
    final remSecs = (remaining.inSeconds % 60).clamp(0, 59).toString().padLeft(2, '0');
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
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
              PressableScale(
                onTap: () => _open(const NotificationsHubScreen()),
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: ThalabTheme.foxOrange.withOpacity(0.13),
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
        PressableScale(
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
                  color: pVisual.gradient.first.withOpacity(0.28),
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
                          Icon(Icons.location_on_rounded, color: pVisual.accentText, size: 14),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _locationName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: pVisual.accentText, fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        hijriFullText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(pVisual.skyIcon, color: Colors.white, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'الصلاة القادمة: ${_arabicPrayerName(nextPrayer)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'موعد الأذان: ${_formatTime(nextTime)} • ${pVisual.periodBadge}',
                          style: TextStyle(color: pVisual.accentText, fontSize: 11.5),
                        ),
                      ],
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
                          'متبقي على الأذان',
                          style: TextStyle(color: pVisual.accentText, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _prayerProgress(pt, nextTime)),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 5,
                      backgroundColor: Colors.white.withOpacity(0.22),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _MiniPrayerSlot(name: 'الفجر', time: _formatTime(pt?.fajr), isNext: nextPrayer == Prayer.fajr || nextPrayer == Prayer.none),
                      _MiniPrayerSlot(name: 'الظهر', time: _formatTime(pt?.dhuhr), isNext: nextPrayer == Prayer.dhuhr),
                      _MiniPrayerSlot(name: 'العصر', time: _formatTime(pt?.asr), isNext: nextPrayer == Prayer.asr),
                      _MiniPrayerSlot(name: 'المغرب', time: _formatTime(pt?.maghrib), isNext: nextPrayer == Prayer.maghrib),
                      _MiniPrayerSlot(name: 'العشاء', time: _formatTime(pt?.isha), isNext: nextPrayer == Prayer.isha),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _shortcutsStrip(),
        const SizedBox(height: 14),
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _open(AdhkarScreen(initialTabIndex: timely.tabIndex)),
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
                  color: timely.gradient.first.withOpacity(0.24),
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
                    color: Colors.white.withOpacity(0.18),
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
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.22),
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
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 16),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _sectionTitle('✨', 'رحلتك مع رفيق'),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _RafiqStatCard(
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
                child: _RafiqStatCard(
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
        const SizedBox(height: 12),
        _weekStripCard(),
      ],
    );
  }
}

class _RafiqStatCard extends StatelessWidget {
  final int index;
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final double? progress;
  final VoidCallback onTap;

  const _RafiqStatCard({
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
      delay: Duration(milliseconds: 120 + index * 90),
      child: PressableScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withOpacity(isDark ? 0.24 : 0.14), theme.cardColor],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: color.withOpacity(isDark ? 0.35 : 0.28), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: thalabMuted(context), fontSize: 11),
              ),
              if (progress != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: color.withOpacity(0.16),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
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
        color: isNext ? Colors.white.withOpacity(0.22) : Colors.transparent,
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
            time.replaceAll(' ص', '').replaceAll(' م', ''),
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
