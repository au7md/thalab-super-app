import 'dart:async';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:adhan/adhan.dart';
import 'package:quran/quran.dart' as quran;
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'core/error_log.dart';
import 'core/locale_controller.dart';
import 'core/locale_format.dart';
import 'l10n/app_localizations.dart';
import 'core/prayer_settings.dart';
import 'core/motion.dart';
import 'core/theme.dart';
import 'core/thalab_background.dart';
import 'core/prayer_calc.dart';
import 'core/tab_back_guard.dart';
import 'core/rafiq_notifications_service.dart';
import 'widgets/floating_nav_bar.dart';
import 'widgets/v6_entrance.dart';
import 'widgets/quick_actions_sheet.dart';
import 'features/onboarding/splash_screen.dart';
import 'core/fox_mascot.dart';
import 'core/ui_kit.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/onboarding_state.dart';
import 'features/rafiq/tasbih_screen.dart';
import 'features/rafiq/prayer_times_screen.dart';
import 'features/rafiq/notifications_hub_screen.dart';
import 'features/rafiq/quran_screen.dart';
import 'features/rafiq/qibla_screen.dart';
import 'features/rafiq/hijri_events_screen.dart';
import 'features/rafiq/prayer_times_ui.dart';
import 'features/rafiq/ramadan_mode_screen.dart';
import 'features/rafiq/adhkar_hub_screen.dart';
import 'features/rafiq/verse_library.dart';
import 'features/rafiq/verse_library_screen.dart';
import 'features/rafiq/hifz.dart';
import 'features/rafiq/hifz_screen.dart';
import 'core/hijri_personal.dart';
import 'features/rafiq/hijri_personal_screen.dart';
import 'core/prayer_journal.dart';
import 'features/rafiq/prayer_journal_screen.dart';
import 'features/rafiq/travel_companion.dart';
import 'features/rafiq/travel_companion_screen.dart';
import 'features/rafiq/content/rafiq_content_screen.dart';
import 'features/search/global_search_screen.dart';
import 'features/more/more_hub_screen.dart';
import 'features/more/inbox/share_inbox_intake.dart';
import 'features/more/inbox/share_inbox_screen.dart';
import 'features/more/academic/academic_hub.dart';
import 'features/more/productivity/productivity_suite.dart';
import 'features/more/focus/pomodoro_screen.dart';
import 'features/more/vault2/vault2_screen.dart';
import 'features/more/system/profile_and_settings.dart';
import 'features/more/system/whats_new.dart';
import 'features/media/gallery_screen.dart';
import 'features/music/music_studio_screen.dart';

part 'main_rafiq_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // يسجّل آخر الأخطاء على الجهاز (بدون أي إرسال) عشان شاشة سجل الأخطاء.
  ErrorLog.instance.install();
  // إعدادات المواقيت (طريقة الحساب والتعديلات) لازم تكون محمّلة قبل أول حساب.
  await PrayerSettings.load();
  // الخطوط محزومة داخل التطبيق (assets/google_fonts) فلا تنزيل من الشبكة وقت التشغيل.
  GoogleFonts.config.allowRuntimeFetching = false;
  // قبل أول إطار: الثيم فقط (قراءة سريعة) حتى لا يظهر وميض ألوان.
  // باقي التهيئة (الإشعارات والمناطق الزمنية) تعمل في الخلفية أثناء الافتتاحية،
  // فيفتح التطبيق فوراً بدل الانتظار حتى 8 ثوانٍ.
  try {
    await ThemeController.instance.load().timeout(const Duration(seconds: 2));
    await LocaleController.instance.load().timeout(const Duration(seconds: 2));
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
            return ValueListenableBuilder<Locale>(
              valueListenable: LocaleController.instance.locale,
              builder: (_, currentLocale, __) {
                return MaterialApp(
                  onGenerateTitle: (context) =>
                      AppLocalizations.of(context).appTitle,
                  debugShowCheckedModeBanner: false,
                  theme: ThalabTheme.buildLightTheme(currentAccent),
                  darkTheme: ThalabTheme.buildDarkTheme(currentAccent),
                  themeMode: currentMode,
                  builder: (context, child) =>
                      ThalabBackground(child: child ?? const SizedBox.shrink()),
                  locale: currentLocale,
                  supportedLocales: LocaleController.supported,
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    // see the material_ui note at the top of this file
                    // ignore: deprecated_member_use
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    // ignore: deprecated_member_use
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
    // «الجديد في النسخة» مرة واحدة بعد كل تحديث.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeShowWhatsNew(context);
    });
    // «صندوق الوارد» (Mo3): مشاركة من تطبيق آخر تُحفظ فورًا
    // ويُبلَّغ المستخدم بتنبيه يفتح الصندوق، بلا مقاطعة ما يفعله.
    ShareInboxIntake.onReceived = (savedCount) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.inboxReceived(savedCount)),
          action: SnackBarAction(
            label: l10n.inboxOpenInbox,
            onPressed: () => _openScreen(const ShareInboxScreen()),
          ),
        ),
      );
    };
    ShareInboxIntake.start();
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
    if (_lastBack != null &&
        now.difference(_lastBack!) < const Duration(seconds: 2)) {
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

  List<NavQuickAction> _quickActionsFor(AppLocalizations l10n, int tab) {
    switch (tab) {
      case 0:
        return [
          NavQuickAction(
              l10n.quickMushaf,
              Icons.menu_book_rounded,
              const Color(0xFF1E7E6C),
              () => _openScreen(const QuranScreen(), khatmah: false)),
          NavQuickAction(
              l10n.quickKhatma,
              Icons.auto_stories_rounded,
              const Color(0xFF0F766E),
              () => _openScreen(const QuranScreen(), khatmah: true)),
          NavQuickAction(
              l10n.quickAdhkar,
              Icons.wb_sunny_rounded,
              const Color(0xFFF59E0B),
              () => _openScreen(const AdhkarHubScreen())),
          NavQuickAction(l10n.quickTasbih, Icons.radio_button_checked_rounded,
              ThalabTheme.foxOrange, () => _openScreen(const TasbihScreen())),
          NavQuickAction(l10n.quickQibla, Icons.explore_rounded,
              const Color(0xFF2563EB), () => _openScreen(const QiblaScreen())),
          NavQuickAction(
              l10n.quickPrayerTimes,
              Icons.access_time_filled_rounded,
              const Color(0xFF0369A1),
              () => _openScreen(const PrayerTimesScreen(initialTab: 0))),
        ];
      case 1:
        return [
          NavQuickAction(
              l10n.quickPhotos,
              Icons.photo_library_rounded,
              const Color(0xFFDB2777),
              () => _openScreen(const GalleryScreen(initialCategoryIndex: 1))),
          NavQuickAction(
              l10n.quickVideos,
              Icons.movie_rounded,
              const Color(0xFF7C3AED),
              () => _openScreen(const GalleryScreen(initialCategoryIndex: 2))),
          NavQuickAction(
              l10n.quickAlbums,
              Icons.folder_special_rounded,
              const Color(0xFF0369A1),
              () => _openScreen(const GalleryScreen(initialCategoryIndex: 3))),
          NavQuickAction(
              l10n.quickFavorites,
              Icons.favorite_rounded,
              const Color(0xFFE11D48),
              () => _openScreen(const GalleryScreen(initialCategoryIndex: 4))),
        ];
      case 2:
        return [
          NavQuickAction(
              l10n.quickFavorites,
              Icons.favorite_rounded,
              const Color(0xFFE11D48),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 2))),
          NavQuickAction(
              l10n.quickPlaylists,
              Icons.queue_music_rounded,
              const Color(0xFF7C3AED),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 3))),
          NavQuickAction(
              l10n.quickFolders,
              Icons.folder_rounded,
              const Color(0xFF2563EB),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 1))),
          NavQuickAction(
              l10n.quickRecordings,
              Icons.mic_rounded,
              const Color(0xFF0D9488),
              () => _openScreen(const MusicStudioScreen(initialTabIndex: 4))),
        ];
      case 3:
        return [
          NavQuickAction(
              l10n.quickStudents,
              Icons.school_rounded,
              ThalabTheme.foxOrange,
              () => _openScreen(const StudentHubScreen())),
          NavQuickAction(
              l10n.quickFocus,
              Icons.timer_rounded,
              const Color(0xFF0D9488),
              () => _openScreen(const PomodoroProScreen())),
          NavQuickAction(
              l10n.quickHabits,
              Icons.checklist_rounded,
              const Color(0xFF2563EB),
              () => _openScreen(const IntegratedHabitScreen())),
          NavQuickAction(l10n.quickVault, Icons.enhanced_encryption_rounded,
              const Color(0xFF6D28D9), () => _openScreen(const Vault2Screen())),
          NavQuickAction(
              l10n.commonSettings,
              Icons.settings_rounded,
              const Color(0xFF64748B),
              () => _openScreen(const AppSettingsScreen())),
        ];
      default:
        return const [];
    }
  }

  void _showQuickActions(int tab) {
    final l10n = AppLocalizations.of(context);
    final actions = _quickActionsFor(l10n, tab);
    if (actions.isEmpty) return;
    const moods = [
      FoxMood.praying,
      FoxMood.camera,
      FoxMood.listening,
      FoxMood.studying
    ];
    final reduced = ThalabMotion.reduced(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // تقليل الحركة: الورقة تظهر فورًا بلا انزلاق صاعد.
      sheetAnimationStyle: reduced
          ? const AnimationStyle(
              duration: Duration.zero, reverseDuration: Duration.zero)
          : null,
      builder: (sheetCtx) => QuickActionsSheet(
        title:
            l10n.navShortcutsTitle(ThalabFloatingNavBar.labelsOf(context)[tab]),
        mood: moods[tab],
        actions: actions,
        onPick: (a) {
          Navigator.pop(sheetCtx);
          // الرجوع من شاشة الاختصار يهبط في قسمها، لا في قسم آخر
          // كان مفتوحًا وقت الضغط المطوّل.
          _select(tab);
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
                          duration: ThalabMotion.effective(
                              context, const Duration(milliseconds: 280)),
                          curve: ThalabMotion.enter,
                          child: AnimatedSlide(
                            offset: _selectedIndex == i ||
                                    ThalabMotion.reduced(context)
                                ? Offset.zero
                                : const Offset(0, 0.025),
                            duration: ThalabMotion.effective(
                                context, const Duration(milliseconds: 320)),
                            curve: ThalabMotion.enter,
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
                    duration: ThalabMotion.effective(
                        context, const Duration(milliseconds: 220)),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: theme.brightness == Brightness.dark
                              ? const Color(0xFF2C2F36)
                              : const Color(0xFF3A322C),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          AppLocalizations.of(context).navExitHint,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700),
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
  return (
    surah: 1,
    verse: 1,
    text: quran.getVerse(1, 1, verseEndSymbol: false),
    page: 1
  );
}
