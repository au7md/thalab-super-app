import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' as intl;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_format.dart';
import '../../core/motion.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'onboarding_state.dart';

/// شاشة الفتح الجديدة المعتمدة (معاينة thalab-dark-widgets-splash):
/// قوس ليلي مضيء بهدوء — سطح داكن ناعم #12100E–#1E1915 ولمسة
/// مشمشية خفيفة 7–8% وحد فاتح شفاف وظل أسود هادئ، بلا برتقالي
/// صارخ ولا توهّج — والثعلب الشفاف في منتصفه، ثم اسم التطبيق
/// وتحية الوقت بالاسم (ثلاث صيغ لكل وقت من ستة، تتبدل بلا
/// تكرار) والتاريخ الهجري والصلاة القادمة بموعدها وعدّادها.
/// كل التفاصيل من بيانات الجهاز الفعلية.
///
/// لا إطالة إقلاع: التهيئة تعمل بالتوازي وتختفي الشاشة فور
/// جاهزيتها بعد الحد الأدنى القصير نفسه، وتقليل الحركة يقصّره
/// ويلغي الحركة. الانتقال سلس للرئيسية أو لشاشات البداية أول مرة.
class SplashScreen extends StatefulWidget {
  final WidgetBuilder homeBuilder;
  final WidgetBuilder onboardingBuilder;

  /// تهيئة الخدمات في الخلفية (الإشعارات…). تنتظرها الافتتاحية بحدّ أقصى.
  final Future<void>? boot;

  const SplashScreen({
    super.key,
    required this.homeBuilder,
    required this.onboardingBuilder,
    this.boot,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashData {
  final String name;
  final SplashPeriod period;
  final int variant;
  final String hijri;
  final String nextPrayerName;
  final DateTime nextPrayerTime;

  const _SplashData({
    required this.name,
    required this.period,
    required this.variant,
    required this.hijri,
    required this.nextPrayerName,
    required this.nextPrayerTime,
  });
}

class _SplashScreenState extends State<SplashScreen> {
  _SplashData? _data;
  bool _precached = false;

  bool get _reducedMotion => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    _go();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage(foxTransparentAsset), context)
          .catchError((_) {});
    }
  }

  Future<void> _go() async {
    final prefs = await SharedPreferences.getInstance();
    final isFirst = OnboardingState.isFirstLaunch(prefs);
    final data = await _loadData(prefs);
    if (mounted) setState(() => _data = data);

    final minShow = OnboardingState.splashMinShow(
      isFirstLaunch: isFirst,
      reducedMotion: _reducedMotion,
    );
    final boot = widget.boot ?? Future<void>.value();
    var bootFinished = false;
    final tracked = boot.whenComplete(() => bootFinished = true);
    await Future.wait<void>([
      Future<void>.delayed(minShow),
      tracked.timeout(const Duration(seconds: 3), onTimeout: () {}),
    ]);
    if (!bootFinished) {
      boot
          .then((_) => RafiqNotificationsService.instance
              .requestResyncFromSavedLocation())
          .catchError((_) {});
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      fadeScaleRoute(
        (ctx) =>
            isFirst ? widget.onboardingBuilder(ctx) : widget.homeBuilder(ctx),
      ),
    );
  }

  /// التفاصيل المعروضة من بيانات الجهاز الفعلية: وقت اليوم من
  /// مواقيت الصلاة، والصلاة القادمة فعلًا (فجر الغد بعد العشاء)،
  /// والتاريخ الهجري بإزاحة المستخدم المحفوظة.
  Future<_SplashData> _loadData(SharedPreferences prefs) async {
    final now = DateTime.now();
    final lat = prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng = prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final coords = Coordinates(lat, lng);
    final params = prayerParamsFor(lat, lng);
    final pt = PrayerTimes(coords, DateComponents.from(now), params);
    final period = SplashLogic.periodFor(
      now: now,
      fajr: pt.fajr,
      sunrise: pt.sunrise,
      dhuhr: pt.dhuhr,
      asr: pt.asr,
      maghrib: pt.maghrib,
      isha: pt.isha,
    );
    final variant = await SplashLogic.nextGreetingVariant(prefs);

    final prayers = <(String, DateTime)>[
      ('fajr', pt.fajr),
      ('sunrise', pt.sunrise),
      ('dhuhr', pt.dhuhr),
      ('asr', pt.asr),
      ('maghrib', pt.maghrib),
      ('isha', pt.isha),
    ];
    final next = prayers.firstWhere(
      (p) => p.$2.isAfter(now),
      orElse: () {
        final tomorrow = now.add(const Duration(days: 1));
        final ptTomorrow =
            PrayerTimes(coords, DateComponents.from(tomorrow), params);
        return ('fajr', ptTomorrow.fajr);
      },
    );

    final hijriOffset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final todayH = HijriCalendar.fromDate(now.add(Duration(days: hijriOffset)));

    if (!mounted) {
      return _SplashData(
        name: '',
        period: period,
        variant: variant,
        hijri: '',
        nextPrayerName: next.$1,
        nextPrayerTime: next.$2,
      );
    }
    final l10n = AppLocalizations.of(context);
    final hijri = l10n.rafiqHomeHijriDate(
      todayH.hDay,
      LocaleFormat.hijriMonthName(l10n, todayH.hMonth.clamp(1, 12)),
      todayH.hYear,
    );

    return _SplashData(
      name: (prefs.getString(OnboardingState.userNameKey) ?? '').trim(),
      period: period,
      variant: variant,
      hijri: hijri,
      nextPrayerName: PrayerSettings.labelFor(l10n, next.$1),
      nextPrayerTime: next.$2,
    );
  }

  (String, String) _greeting(AppLocalizations l10n, _SplashData data) {
    final name =
        data.name.isEmpty ? l10n.onboardingReadyDefaultName : data.name;
    final greetings = switch (data.period) {
      SplashPeriod.fajr => [
          l10n.splashGreetFajr1(name),
          l10n.splashGreetFajr2(name),
          l10n.splashGreetFajr3(name),
        ],
      SplashPeriod.morning => [
          l10n.splashGreetMorning1(name),
          l10n.splashGreetMorning2(name),
          l10n.splashGreetMorning3(name),
        ],
      SplashPeriod.dhuhr => [
          l10n.splashGreetDhuhr1(name),
          l10n.splashGreetDhuhr2(name),
          l10n.splashGreetDhuhr3(name),
        ],
      SplashPeriod.asr => [
          l10n.splashGreetAsr1(name),
          l10n.splashGreetAsr2(name),
          l10n.splashGreetAsr3(name),
        ],
      SplashPeriod.maghrib => [
          l10n.splashGreetMaghrib1(name),
          l10n.splashGreetMaghrib2(name),
          l10n.splashGreetMaghrib3(name),
        ],
      SplashPeriod.night => [
          l10n.splashGreetNight1(name),
          l10n.splashGreetNight2(name),
          l10n.splashGreetNight3(name),
        ],
    };
    final sub = switch (data.period) {
      SplashPeriod.fajr => l10n.splashSubFajr,
      SplashPeriod.morning => l10n.splashSubMorning,
      SplashPeriod.dhuhr => l10n.splashSubDhuhr,
      SplashPeriod.asr => l10n.splashSubAsr,
      SplashPeriod.maghrib => l10n.splashSubMaghrib,
      SplashPeriod.night => l10n.splashSubNight,
    };
    return (greetings[data.variant.clamp(0, 2)], sub);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reduced = ThalabMotion.reduced(context);
    final data = _data;

    return Scaffold(
      // القوس الليلي هو هوية شاشة الفتح في الوضعين كما المعاينة
      // المعتمدة: داكن هادئ دائمًا، ثم يدخل التطبيق بوضعه المختار.
      backgroundColor: ThalabPalette.night,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(
            child: CustomPaint(painter: _NightBackdropPainter()),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final contentWidth = math.min(constraints.maxWidth, 460.0);
                // قوس المعاينة 250×390 على هاتف 375: يتناسب مع
                // العرض والطول معًا فلا قصّ على الضيق ولا فيض
                // على القصير، والمحتوى يتمرر بهدوء عند الحاجة.
                var archWidth = math.min(contentWidth - 110, 258.0);
                archWidth = math.min(
                  archWidth,
                  math.max(150.0, (constraints.maxHeight - 340) / 1.52),
                );
                final archHeight = archWidth * 1.52;
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: Center(
                      child: SizedBox(
                        width: contentWidth,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 22, 24, 26),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _arch(archWidth, archHeight, reduced),
                              const SizedBox(height: 20),
                              Semantics(
                                header: true,
                                child: Text(
                                  l10n.appTitle,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: ThalabPalette.nightText,
                                    fontSize: 40,
                                    fontWeight: ThalabType.heavy,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (data != null) ...[
                                FadeSlideIn(
                                  delay: const Duration(milliseconds: 120),
                                  child: Text(
                                    _greeting(l10n, data).$1,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: ThalabPalette.nightText,
                                      fontSize: 20,
                                      fontWeight: ThalabType.heavy,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FadeSlideIn(
                                  delay: const Duration(milliseconds: 200),
                                  child: Text(
                                    _greeting(l10n, data).$2,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFC9BCAB),
                                      fontSize: 14.5,
                                      height: 1.65,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                FadeSlideIn(
                                  delay: const Duration(milliseconds: 280),
                                  child: _details(l10n, data),
                                ),
                              ] else
                                Semantics(
                                  label: l10n.splashLoading,
                                  child: const SizedBox(height: 84),
                                ),
                              const SizedBox(height: 26),
                              const ExcludeSemantics(child: _Dots()),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// القوس الليلي: حد مشمشي فاتح شفاف، سطح متدرج هادئ بلمسة
  /// مشمشية 8% أعلى المنتصف، هلال ونجوم خافتة، والثعلب الشفاف
  /// في المنتصف بلا صندوق (الأسود لأيقونة التطبيق فقط).
  Widget _arch(double width, double height, bool reduced) {
    final radius = BorderRadius.vertical(
      top: Radius.circular(width / 2),
      bottom: const Radius.circular(34),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 700),
      curve: ThalabMotion.enter,
      builder: (context, t, _) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: Container(
            key: const ValueKey('splashArch'),
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: ThalabPalette.apricotLight.withValues(alpha: 0.24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 44,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned.fill(
                    child: CustomPaint(painter: _ArchNightPainter()),
                  ),
                  // خط قوس داخلي خافت يعمّق الإضاءة الهادئة.
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(width / 2 - 10),
                            bottom: const Radius.circular(26),
                          ),
                          border: Border.all(
                            color: ThalabPalette.apricotLight
                                .withValues(alpha: 0.10),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Image.asset(
                    foxTransparentAsset,
                    width: width * 0.58,
                    height: width * 0.58,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.pets_rounded,
                      size: width * 0.34,
                      color: ThalabPalette.apricot,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// التاريخ الهجري والصلاة القادمة بموعدها وعدّادها، في رقع
  /// هادئة بلمسة مشمشية 11% وحد فاتح شفاف كما المعاينة.
  Widget _details(AppLocalizations l10n, _SplashData data) {
    final now = DateTime.now();
    final diff = data.nextPrayerTime.difference(now);
    final countdown = diff.inHours > 0
        ? l10n.splashCountdownHours(diff.inHours, diff.inMinutes % 60)
        : l10n.splashCountdownMinutes(math.max(0, diff.inMinutes));
    final timeText =
        intl.DateFormat.jm(Localizations.localeOf(context).toLanguageTag())
            .format(data.nextPrayerTime);

    Widget pill(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: ThalabPalette.apricot.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ThalabPalette.borderDark),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: ThalabPalette.apricotLight),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFE0AA74),
                    fontSize: 13.5,
                    fontWeight: ThalabType.bold,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 9,
      runSpacing: 9,
      children: [
        pill(Icons.calendar_month_rounded, data.hijri),
        pill(
          Icons.mosque_rounded,
          '${l10n.splashNextPrayer}: ${data.nextPrayerName} · '
          '$timeText · $countdown',
        ),
      ],
    );
  }
}

/// نقاط المعاينة أسفل شاشة الفتح: الأولى ممتدة بلون بني مشمشي
/// هادئ والباقي عاجي شفاف — زخرفة بصرية فقط.
class _Dots extends StatelessWidget {
  const _Dots();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 28,
          height: 8,
          decoration: BoxDecoration(
            color: const Color(0xFFC98F57),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        for (var i = 0; i < 2; i++) ...[
          const SizedBox(width: 7),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEEDC).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ],
    );
  }
}

/// خلفية شاشة الفتح: تدرج ليلي هادئ ولمسة مشمشية 7% حول القوس.
class _NightBackdropPainter extends CustomPainter {
  const _NightBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF12100E),
            Color(0xFF171310),
            Color(0xFF12100E),
          ],
          stops: [0, 0.62, 1],
        ).createShader(rect),
    );
    final glowRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.28),
      width: size.width * 1.15,
      height: size.height * 0.72,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            ThalabPalette.apricot.withValues(alpha: 0.07),
            ThalabPalette.apricot.withValues(alpha: 0),
          ],
          stops: const [0, 0.72],
        ).createShader(glowRect),
    );
  }

  @override
  bool shouldRepaint(covariant _NightBackdropPainter old) => false;
}

/// داخل القوس: سطح ليلي متدرج بلمسة مشمشية 8% أعلى المنتصف،
/// وهلال صغير ونجوم خافتة — إضاءة هادئة بلا توهّج.
class _ArchNightPainter extends CustomPainter {
  const _ArchNightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E1915), Color(0xFF141110)],
        ).createShader(rect),
    );
    final glowRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.20),
      width: size.width * 1.1,
      height: size.height * 0.62,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            ThalabPalette.apricot.withValues(alpha: 0.08),
            ThalabPalette.apricot.withValues(alpha: 0),
          ],
          stops: const [0, 0.72],
        ).createShader(glowRect),
    );

    // نجوم خافتة ثابتة المواضع.
    final star = Paint()
      ..color = const Color(0xFFFFEEDC).withValues(alpha: 0.38);
    const stars = [
      (0.20, 0.16),
      (0.34, 0.30),
      (0.66, 0.13),
      (0.82, 0.27),
      (0.24, 0.42),
      (0.78, 0.44),
    ];
    for (final s in stars) {
      canvas.drawCircle(
        Offset(size.width * s.$1, size.height * s.$2),
        1.6,
        star,
      );
    }

    // هلال مشمشي هادئ أعلى القوس.
    final center = Offset(size.width * 0.50, size.height * 0.155);
    final r = size.width * 0.055;
    canvas.drawCircle(
      center,
      r,
      Paint()..color = ThalabPalette.apricotLight.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      center + Offset(r * 0.45, -r * 0.28),
      r * 0.86,
      Paint()..color = const Color(0xFF1B1613),
    );
  }

  @override
  bool shouldRepaint(covariant _ArchNightPainter old) => false;
}
