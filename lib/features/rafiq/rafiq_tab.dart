// تبويب «رفيق»: كان في السابق part داخل main.dart ونُقل هنا؛
// بانره العلوي سطر مضغوط واحد (فكرة ٧): ثعلب وجملة
// تفاعلية تتغير كل ساعتين وبحث وإشعارات ثابتة. باقي
// المنطق والنصوص كما هي.
import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:adhan/adhan.dart';
import 'package:quran/quran.dart' as quran;

import '../../main.dart';
import '../../core/app_routes.dart';
import '../../core/prayer_calc.dart';
import '../../core/pausable_ticker.dart';
import '../../core/locale_format.dart';
import '../../l10n/app_localizations.dart';
import '../../core/theme.dart';
import '../../core/design/thalab_design.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/fox_mascot.dart';
import '../../core/ui_kit.dart';
import '../onboarding/onboarding_state.dart';
import 'tasbih_screen.dart';
import 'prayer_times_screen.dart';
import 'quran_screen.dart';
import 'qibla_screen.dart';
import 'hijri_events_screen.dart';
import 'prayer_times_ui.dart';
import 'ramadan_mode_screen.dart';
import 'adhkar_hub_screen.dart';
import 'notifications_hub_screen.dart';
import 'sadaqah_screen.dart';
import 'recitations_controller.dart';
import 'recitations_screen.dart';
import 'religious_radio_screen.dart';
import '../../core/transitions.dart';

part 'rafiq_tab_logic.dart';
part 'rafiq_tab_doors.dart';
part 'rafiq_tab_rail.dart';
part 'rafiq_tab_painters.dart';

class RafiqTab extends StatefulWidget {
  const RafiqTab({super.key});

  @override
  State<RafiqTab> createState() => _RafiqTabState();
}

class _RafiqTabState extends State<RafiqTab> with PausableTicker<RafiqTab> {
  /// بدء/استئناف عدّاد الصلاة القادمة (انظر _startTimer).
  @override
  void startTicker() => _startTimer();

  /// إيقاف العدّاد لما التطبيق يغيب عن المقدمة بلا إتلاف حالته.
  @override
  void stopTicker() => _liveTimer?.cancel();

  int _lastMushafPage = 1;

  int _hijriOffset = 0;

  String _locationName = offlineCityPresets.first.labelAr;

  PrayerTimes? _prayerTimes;

  Timer? _liveTimer;

  int _tasbihCurrent = 0;

  int _tasbihTarget = 33;

  bool _tasbihOpenTarget = false;

  int _adhkarDoneCount = 0;

  int _adhkarTotal = 0;

  int _sadaqahStreak = 0;

  int _khatmaPagesRead = 0;

  bool _sadaqahDoneToday = false;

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
    unawaited(RecitationsController.instance.ensureLoaded());
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      final now = DateTime.now();
      final todayDash = '${now.year}-${now.month}-${now.day}';
      final adhkarDate = p.getString('adhkar_progress_date');
      final doneToday =
          adhkarDate == todayDash &&
          (p.getInt('adhkar_completed_today') ?? 0) > 0;
      setState(() {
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
    bindTickerLifecycle();
    _homeScroll.addListener(_onHomeScroll);
    MainShellScreen.tabIndex.addListener(_onShellTab);
  }

  @override
  void dispose() {
    MainShellScreen.tabIndex.removeListener(_onShellTab);
    _homeScroll.removeListener(_onHomeScroll);
    _homeScroll.dispose();
    unbindTickerLifecycle();
    _liveTimer?.cancel();
    _tick.dispose();
    super.dispose();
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
    final countdownPalette = _countdownPalette(nextPrayer);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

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
                // بانر رفيق (فكرة ٧): سطر مضغوط واحد فيه
                // الثعلب والجملة التفاعلية وزرّا البحث
                // والإشعارات، بلا مساحة زيادة فوق الأركان.
                // البانر خارج بانِي عدّاد الثانية أصلًا، فلا
                // إعادة بناء زائدة ولا تهنيج مع نبضته.
                FadeSlideIn(
                  child: Row(
                    children: [
                      SizedBox(
                        width: ThalabTouch.min,
                        height: 48,
                        child: Center(
                          // تنفّس الثعلب معزول الرسم عن باقي البانر.
                          child: RepaintBoundary(
                            child: FoxMascot(size: 30, mood: _foxMood()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // الجملة وحدها تتبدل كل ساعتين بهدوء،
                      // والثعلب والأيقونات ثابتة أماكنها فلا
                      // شيء يتزحزح ولا السطر يكبر.
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 450),
                          child: Builder(
                            key: ValueKey(_bannerPhrase().$1),
                            builder: (context) {
                              final (_, phrase) = _bannerPhrase();
                              return Align(
                                alignment: AlignmentDirectional.centerStart,
                                // الجملة أكبر درجتين وكاملة دائمًا:
                                // العربية القصيرة سطر واحد، والإنجليزية
                                // الأطول تلتف لسطر ثانٍ بهدوء بدل أن
                                // تصغر حتى لا تُقرأ أو تُقص.
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    phrase,
                                    key: const ValueKey('rafiq_banner_phrase'),
                                    maxLines: 1,
                                    softWrap: false,
                                    textScaler: TextScaler.linear(
                                      MediaQuery.textScalerOf(context)
                                          .scale(1)
                                          .clamp(1.0, 1.18),
                                    ),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      height: 1.25,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? FoxBrand.nightInk
                                          : FoxBrand.charcoal,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BannerActionButton(
                        key: const ValueKey('rafiq-banner-search'),
                        icon: Icons.search_rounded,
                        label: l10n.rafiqBannerSearch,
                        isDark: isDark,
                        gradient: const [
                          Color(0xFFE8930C),
                          Color(0xFFB45309),
                        ],
                        onTap: () => AppRoutes.push(context, AppRoute.search),
                      ),
                      const SizedBox(width: 8),
                      _BannerActionButton(
                        key: const ValueKey('rafiq-banner-notifications'),
                        icon: Icons.notifications_rounded,
                        label: _prayerSoon(nextTime)
                            ? l10n.rafiqBannerNotifUpcoming
                            : l10n.notifHubTitle,
                        isDark: isDark,
                        gradient: const [
                          Color(0xFF3D7A63),
                          Color(0xFF23473C),
                        ],
                        showBadge: _prayerSoon(nextTime),
                        onTap: () => _open(const NotificationsHubScreen()),
                      ),
                    ],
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
                    child: AnimatedContainer(
                      // تدرّج هادئ يتغيّر مع الصلاة القادمة،
                      // ويقف الانتقال مع تقليل الحركة.
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 900),
                      curve: Curves.easeInOut,
                      clipBehavior: Clip.antiAlias,
                      padding: const EdgeInsets.fromLTRB(16, 17, 16, 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: countdownPalette.gradient,
                          stops: const [0, 0.62, 1],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: countdownPalette.shadow.withValues(
                              alpha: 0.28,
                            ),
                            blurRadius: 34,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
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
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 15,
                                      color: countdownPalette.accent,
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
                                        style: TextStyle(
                                          color: Color.lerp(
                                            const Color(0xFFF2DFC8),
                                            countdownPalette.accent,
                                            0.45,
                                          ),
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
                                    '${_prayerName(np)} '
                                    '${l10n.rafiqHomeAfter} ',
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

/// زر بانر رفيق (بحث/إشعارات): بلاطة ملوّنة متدرجة متناسقة
/// لكل زر، أيقونة بيضاء واضحة، ومؤشر حقيقي عند وجود جديد
/// (صلاة قادمة خلال ساعة)، وهدف لمسه كامل رغم سطحه ٤٢.
class _BannerActionButton extends StatelessWidget {
  const _BannerActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.isDark,
    required this.gradient,
    required this.onTap,
    this.showBadge = false,
  });

  final IconData icon;

  final String label;

  final bool isDark;

  final List<Color> gradient;

  final VoidCallback onTap;

  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      semanticLabel: label,
      onTap: onTap,
      child: SizedBox(
        width: ThalabTouch.min,
        height: 48,
        child: Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: gradient,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: isDark ? 0.22 : 0.5),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: gradient.last.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 21),
              ),
              if (showBadge)
                PositionedDirectional(
                  top: -3,
                  end: -3,
                  child: Container(
                    key: const ValueKey('rafiq-banner-notif-badge'),
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD64545),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? ThalabPalette.card(context)
                            : const Color(0xFFFAF4E8),
                        width: 2.2,
                      ),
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
