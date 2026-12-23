import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' as intl;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_format.dart';
import '../../core/motion.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'onboarding_state.dart';

/// شاشة الفتح المعتمدة (معاينة thalab-dark-widgets-splash) بهويتها
/// نفسها — القوس والثعلب الشفاف في منتصفه، ثم اسم التطبيق وتحية
/// الوقت بالاسم (ثلاث صيغ لكل وقت من ستة، تتبدل بلا تكرار)
/// والتاريخ الهجري والصلاة القادمة بموعدها وعدّادها، وكلها من
/// بيانات الجهاز الفعلية — لكنها تتبع فاتح/داكن التطبيق فعليًا:
/// داكنة كما اعتُمدت (#12100E–#1E1915 ولمسة مشمشية 7–8%) حين
/// التطبيق داكن، وعاجية هادئة بنفس القوس حين التطبيق فاتح، فلا
/// خضة سطوع عند الدخول. نافذة أندرويد الأولى تتبع نظام الجهاز
/// (values/values-night) بلوني القاعدة نفسيهما قدر الإمكان.
///
/// الإيقاع: بقاء قصير يُستمتع فيه بالمشهد بعد استقرار التحية، ثم
/// خروج على مرحلتين هادئتين — تلاشي الافتتاحية كاشفًا خلفية
/// التطبيق نفسها، ثم دخول الرئيسية بتلاشي وصعود خفيف — وتقليل
/// الحركة يقصّر البقاء والخروج ويلغي الصعود والتكبير. التهيئة
/// تعمل بالتوازي ولا تمدّ البقاء إلا بمهلة قصيرة.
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

  /// بقاء الافتتاحية قبل بدء الخروج: الفتح العادي قصير عمدًا
  /// (450ms = مدة تشكّل المشهد نفسها، انظر duration رسم القوس
  /// أدناه) فلا يُقطع نصف المشهد ولا ينتظر المستخدم ثانية كل
  /// مرة. أول تشغيل يأخذ 1450ms تقديمًا للترحيب، وتقليل الحركة
  /// يقصّره.
  static const Duration holdReturning = Duration(milliseconds: 450);
  static const Duration holdFirstLaunch = Duration(milliseconds: 1450);
  static const Duration holdReducedMotion = Duration(milliseconds: 350);

  /// مرحلتا الخروج: تلاشي الافتتاحية، ثم دخول الوجهة. مجموعهما
  /// أقل من ثانية فلا انتظار، وأطول من قفزة فلا خضة.
  static const Duration fadeOut = Duration(milliseconds: 340);
  static const Duration fadeOutReducedMotion = Duration(milliseconds: 140);
  static const Duration enterRoute = Duration(milliseconds: 560);
  static const Duration enterRouteReducedMotion = Duration(milliseconds: 200);

  /// مهلة إضافية قصوى لتهيئة الخدمات فوق البقاء؛ بعدها ندخل
  /// والتهيئة تكمل في الخلفية (حمولة إشعار بارد لا تضيع: تصل
  /// لمعالج الرئيسية المسجّل أو تُحفظ معلّقة حتى تُبنى).
  static const Duration bootGrace = Duration(milliseconds: 500);

  static Duration holdFor({
    required bool isFirstLaunch,
    required bool reducedMotion,
  }) {
    if (reducedMotion) return holdReducedMotion;
    return isFirstLaunch ? holdFirstLaunch : holdReturning;
  }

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

  /// بدأ الخروج: الافتتاحية تتلاشى كاشفة خلفية التطبيق قبل دفع
  /// الوجهة، فلا تبديل مفاجئ بين مشهدين كاملين.
  bool _leaving = false;

  bool get _reducedMotion => WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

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
      // فكّ ترميز الثعلب بحجم عرضه الفعلي لا 512 كاملة: نفس
      // مفتاح ResizeImage الذي يستعمله Image.asset بـcacheWidth
      // في القوس، فلا فكّ ثانٍ ولا صورة تقفز بعد أول إطار.
      final width = MediaQuery.sizeOf(context).width;
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final archWidth = math.min(math.min(width, 460.0) - 110, 258.0);
      final cacheWidth = (archWidth * 0.58 * dpr).ceil().clamp(1, 512);
      precacheImage(
        ResizeImage(const AssetImage(foxTransparentAsset), width: cacheWidth),
        context,
      ).catchError((Object e) {
        ErrorLog.recordSwallowed(e, where: 'splash:precache-fox');
      });
    }
  }

  Future<void> _go() async {
    final prefs = await SharedPreferences.getInstance();
    final isFirst = OnboardingState.isFirstLaunch(prefs);
    // البيانات تُحسب متزامنًا (انظر _loadData) فتصل قبل أول إطار
    // مرسوم غالبًا: لا فراغ ثم قفزة تخطيط حين تظهر التحية.
    final data = _loadData(prefs);
    if (mounted) setState(() => _data = data);

    final reduced = _reducedMotion;
    final floor = OnboardingState.splashMinShow(
      isFirstLaunch: isFirst,
      reducedMotion: reduced,
    );
    final hold = SplashScreen.holdFor(
      isFirstLaunch: isFirst,
      reducedMotion: reduced,
    );
    final minShow = floor > hold ? floor : hold;
    final boot = widget.boot ?? Future<void>.value();
    await Future.wait<void>([
      Future<void>.delayed(minShow),
      // التهيئة لا تمدّ الافتتاحية إلا بمهلة قصيرة فوق البقاء:
      // كانت تنتظر حتى 3 ثوانٍ فتطول ثم تقفز فجأة للرئيسية.
      // إعادة جدولة الأذان نفسها داخل boot عند كل فتح بلا شرط،
      // لا هنا بشرط تأخر الإقلاع.
      boot.timeout(minShow + SplashScreen.bootGrace, onTimeout: () {}),
    ]);
    if (!mounted) return;
    // المرحلة الأولى: تلاشي الافتتاحية فوق خلفية التطبيق نفسها.
    setState(() => _leaving = true);
    await Future<void>.delayed(
      reduced ? SplashScreen.fadeOutReducedMotion : SplashScreen.fadeOut,
    );
    if (!mounted) return;
    // المرحلة الثانية: دخول الوجهة بتلاشي وصعود خفيف فوق
    // الخلفية ذاتها، فتستقر بلا تبديل مشهد مفاجئ.
    Navigator.pushReplacement(
      context,
      _splashExitRoute(
        (ctx) =>
            isFirst ? widget.onboardingBuilder(ctx) : widget.homeBuilder(ctx),
        reducedMotion: reduced,
      ),
    );
  }

  /// التفاصيل المعروضة من بيانات الجهاز الفعلية: وقت اليوم من
  /// مواقيت الصلاة، والصلاة القادمة فعلًا (فجر الغد بعد العشاء)،
  /// والتاريخ الهجري بإزاحة المستخدم المحفوظة.
  _SplashData _loadData(SharedPreferences prefs) {
    final now = DateTime.now();
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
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
    // صيغة التحية بعدّاد الفتحات نفسه في SplashLogic، لكن بلا
    // انتظار كتابة القرص: الانتظار كان يؤخر ظهور التحية عن أول
    // إطار فيقفز التخطيط. الكتابة تتم في الخلفية ولا تُقرأ إلا
    // في الفتح التالي.
    final openCount = (prefs.getInt(SplashLogic.openCountKey) ?? 0) + 1;
    prefs.setInt(SplashLogic.openCountKey, openCount).catchError((Object e) {
      ErrorLog.recordSwallowed(e, where: 'splash:open-count-save');
      return false;
    });
    final variant = openCount % 3;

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
        final ptTomorrow = PrayerTimes(
          coords,
          DateComponents.from(tomorrow),
          params,
        );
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
    final name = data.name.isEmpty
        ? l10n.onboardingReadyDefaultName
        : data.name;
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
    // الافتتاحية تتبع وضع التطبيق الصريح المفعّل فعليًا
    // (فاتح/داكن)، لا وضعًا ثابتًا.
    final colors =
        (ThalabPalette.isDark(context)
                ? _SplashColors.dark
                : _SplashColors.light)
            .withAccent(context);
    final greeting = data == null ? null : _greeting(l10n, data);
    final fadeOutDuration = reduced
        ? SplashScreen.fadeOutReducedMotion
        : SplashScreen.fadeOut;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // أيقونات شريط الحالة تتبع سطوع الافتتاحية نفسها.
      value: colors.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        // شفافة عمدًا: الخلفية المرسومة أدناه تغطي المشهد، وحين
        // تتلاشى عند الخروج تنكشف خلفية التطبيق (ThalabBackground)
        // نفسها تدريجيًا بدل قفزة لون عند تبديل المسار.
        backgroundColor: Colors.transparent,
        body: IgnorePointer(
          ignoring: _leaving,
          child: AnimatedOpacity(
            opacity: _leaving ? 0 : 1,
            duration: fadeOutDuration,
            curve: Curves.easeInOut,
            child: AnimatedScale(
              // انكماش خفيف جدًا أثناء التلاشي، ويلغيه تقليل الحركة.
              scale: _leaving && !reduced ? 0.985 : 1,
              duration: fadeOutDuration,
              curve: Curves.easeOutCubic,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(painter: _BackdropPainter(colors)),
                  ),
                  SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final contentWidth = math.min(
                          constraints.maxWidth,
                          460.0,
                        );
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
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Center(
                              child: SizedBox(
                                width: contentWidth,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    22,
                                    24,
                                    26,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _arch(
                                        archWidth,
                                        archHeight,
                                        reduced,
                                        colors,
                                      ),
                                      const SizedBox(height: 20),
                                      Semantics(
                                        header: true,
                                        child: Text(
                                          l10n.appTitle,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: colors.title,
                                            fontSize: 40,
                                            fontWeight: ThalabType.heavy,
                                            height: 1.25,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      // ارتفاع محجوز ثابت لكتلة التحية
                                      // والتفاصيل: ظهورها لا يحرّك القوس
                                      // والعنوان من مكانهما (خضة تخطيط).
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 124,
                                        ),
                                        child: data != null && greeting != null
                                            ? Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  FadeSlideIn(
                                                    delay: const Duration(
                                                      milliseconds: 100,
                                                    ),
                                                    child: Text(
                                                      greeting.$1,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        color: colors.title,
                                                        fontSize: 20,
                                                        fontWeight:
                                                            ThalabType.heavy,
                                                        height: 1.5,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  FadeSlideIn(
                                                    delay: const Duration(
                                                      milliseconds: 180,
                                                    ),
                                                    child: Text(
                                                      greeting.$2,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        color: colors.sub,
                                                        fontSize: 14.5,
                                                        height: 1.65,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 18),
                                                  FadeSlideIn(
                                                    delay: const Duration(
                                                      milliseconds: 260,
                                                    ),
                                                    child: _details(
                                                      l10n,
                                                      data,
                                                      colors,
                                                    ),
                                                  ),
                                                ],
                                              )
                                            : Semantics(
                                                label: l10n.splashLoading,
                                                child: const SizedBox(
                                                  height: 124,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(height: 26),
                                      ExcludeSemantics(child: _Dots(colors)),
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
            ),
          ),
        ),
      ),
    );
  }

  /// القوس المعتمد: حد مشمشي شفاف، سطح متدرج هادئ بلمسة
  /// مشمشية أعلى المنتصف، هلال ونجوم خافتة ليلًا وشمس هادئة
  /// وبريق خافت نهارًا، والثعلب الشفاف في المنتصف بلا صندوق
  /// (الأسود لأيقونة التطبيق فقط).
  Widget _arch(
    double width,
    double height,
    bool reduced,
    _SplashColors colors,
  ) {
    final radius = BorderRadius.vertical(
      top: Radius.circular(width / 2),
      bottom: const Radius.circular(34),
    );
    final foxSize = width * 0.58;
    final cacheWidth = (foxSize * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(1, 512);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      // نفس مدة البقاء العادي: المشهد يكتمل قبل بدء الخروج.
      duration: reduced ? Duration.zero : SplashScreen.holdReturning,
      curve: ThalabMotion.enter,
      // شجرة القوس الثابتة تُبنى مرة واحدة وتُمرَّر child؛ كل
      // إطار دخول يعيد بناء الشفافية والإزاحة فقط، لا الحاوية
      // والقصّ والرسم والصورة ٦٠ مرة في الثانية (تهنيج الفتح).
      child: Container(
        key: const ValueKey('splashArch'),
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: colors.archBorder),
          boxShadow: [
            BoxShadow(
              color: colors.archShadow,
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
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _ArchPainter(colors)),
                ),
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
                      border: Border.all(color: colors.archInnerBorder),
                    ),
                  ),
                ),
              ),
              Image.asset(
                foxTransparentAsset,
                width: foxSize,
                height: foxSize,
                fit: BoxFit.contain,
                // فكّ بحجم العرض الفعلي لا الأصل الكامل.
                cacheWidth: cacheWidth,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.pets_rounded,
                  size: width * 0.34,
                  color: colors.foxFallback,
                ),
              ),
            ],
          ),
        ),
      ),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
    );
  }

  /// التاريخ الهجري والصلاة القادمة بموعدها وعدّادها، في رقع
  /// هادئة بلمسة مشمشية وحد شفاف كما المعاينة، بألوان السطوع
  /// المفعّل.
  Widget _details(
    AppLocalizations l10n,
    _SplashData data,
    _SplashColors colors,
  ) {
    final now = DateTime.now();
    final diff = data.nextPrayerTime.difference(now);
    final countdown = diff.inHours > 0
        ? l10n.splashCountdownHours(diff.inHours, diff.inMinutes % 60)
        : l10n.splashCountdownMinutes(math.max(0, diff.inMinutes));
    final timeText = intl.DateFormat.jm(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(data.nextPrayerTime);

    Widget pill(IconData icon, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: colors.pillBackground,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.pillBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: colors.pillIcon),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.pillText,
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

/// ألوان الافتتاحية بسطوعيها: الداكن هو المعتمد حرفيًا،
/// والفاتح الهوية نفسها على عاجي هادئ (قاعدته #FFF7ED هي
/// لون نافذة أندرويد الأولى فاتحًا، وقاعدة الداكن #12100E
/// لونها ليلًا، فلا خطوة لون بين النافذة وأول إطار).
class _SplashColors {
  final bool isDark;
  final Color backdropTop;
  final Color backdropMid;
  final Color backdropBottom;
  final Color backdropGlow;
  final Color archTop;
  final Color archBottom;
  final Color archGlow;
  final Color archBorder;
  final Color archInnerBorder;
  final Color archShadow;
  final Color title;
  final Color sub;
  final Color pillBackground;
  final Color pillBorder;
  final Color pillIcon;
  final Color pillText;
  final Color dotActive;
  final Color dotIdle;
  final Color sparkle;
  final Color orb;
  final Color orbCut;
  final Color foxFallback;

  const _SplashColors({
    required this.isDark,
    required this.backdropTop,
    required this.backdropMid,
    required this.backdropBottom,
    required this.backdropGlow,
    required this.archTop,
    required this.archBottom,
    required this.archGlow,
    required this.archBorder,
    required this.archInnerBorder,
    required this.archShadow,
    required this.title,
    required this.sub,
    required this.pillBackground,
    required this.pillBorder,
    required this.pillIcon,
    required this.pillText,
    required this.dotActive,
    required this.dotIdle,
    required this.sparkle,
    required this.orb,
    required this.orbCut,
    required this.foxFallback,
  });

  /// توهّج الافتتاحية وحبوبها من عائلة لون الثيم المختار،
  /// والثعلب نفسه يبقى بهويته البرتقالية. مع برتقالي الثعلب
  /// لا يتغير المشهد المعتمد حرفيًا.
  _SplashColors withAccent(BuildContext context) {
    if (ThalabPalette.isFoxAccent(context)) return this;
    final accent = ThalabPalette.accent(context);
    final secondary = ThalabPalette.accentSecondary(context);
    final readable = ThalabPalette.accentReadable(context);
    Color tint(Color base, Color from) => from.withValues(alpha: base.a);
    return _SplashColors(
      isDark: isDark,
      backdropTop: backdropTop,
      backdropMid: Color.alphaBlend(
        secondary.withValues(alpha: isDark ? 0.05 : 0.10),
        backdropMid,
      ),
      backdropBottom: backdropBottom,
      backdropGlow: tint(backdropGlow, secondary),
      archTop: archTop,
      archBottom: Color.alphaBlend(
        secondary.withValues(alpha: isDark ? 0.06 : 0.10),
        archBottom,
      ),
      archGlow: tint(archGlow, secondary),
      archBorder: tint(archBorder, accent),
      archInnerBorder: tint(archInnerBorder, accent),
      archShadow: archShadow,
      title: title,
      sub: sub,
      pillBackground: tint(pillBackground, secondary),
      pillBorder: tint(pillBorder, accent),
      pillIcon: readable,
      pillText: readable,
      dotActive: accent,
      dotIdle: dotIdle,
      sparkle: tint(sparkle, secondary),
      orb: orb,
      orbCut: orbCut,
      foxFallback: foxFallback,
    );
  }

  static const dark = _SplashColors(
    isDark: true,
    backdropTop: Color(0xFF12100E),
    backdropMid: Color(0xFF171310),
    backdropBottom: Color(0xFF12100E),
    backdropGlow: Color(0x12D9A06B),
    archTop: Color(0xFF1E1915),
    archBottom: Color(0xFF141110),
    archGlow: Color(0x14D9A06B),
    archBorder: Color(0x3DE0AA74),
    archInnerBorder: Color(0x1AE0AA74),
    archShadow: Color(0x61000000),
    title: ThalabPalette.nightText,
    sub: Color(0xFFC9BCAB),
    pillBackground: Color(0x1CD9A06B),
    pillBorder: ThalabPalette.borderDark,
    pillIcon: ThalabPalette.apricotLight,
    pillText: ThalabPalette.apricotLight,
    dotActive: Color(0xFFC98F57),
    dotIdle: Color(0x2EFFEEDC),
    sparkle: Color(0x61FFEEDC),
    orb: Color(0xD9E0AA74),
    orbCut: Color(0xFF1B1613),
    foxFallback: ThalabPalette.apricot,
  );

  static const light = _SplashColors(
    isDark: false,
    backdropTop: ThalabPalette.ivory,
    backdropMid: Color(0xFFFFF1DE),
    backdropBottom: Color(0xFFFFF9F1),
    backdropGlow: Color(0x29D9A06B),
    archTop: ThalabPalette.cardLight,
    archBottom: Color(0xFFFFF2E7),
    archGlow: Color(0x2ED9A06B),
    archBorder: Color(0x2EB83A18),
    archInnerBorder: Color(0x1AB83A18),
    archShadow: Color(0x2E8A5A33),
    title: ThalabPalette.ink,
    sub: ThalabPalette.mutedLight,
    pillBackground: Color(0x29D9A06B),
    pillBorder: Color(0x24B83A18),
    pillIcon: ThalabPalette.ember,
    pillText: ThalabPalette.emberDeep,
    dotActive: Color(0xFFC98F57),
    dotIdle: Color(0x24191714),
    sparkle: Color(0x528A5A12),
    orb: Color(0xF2D59A2A),
    orbCut: Colors.transparent,
    foxFallback: ThalabPalette.ember,
  );
}

/// نقاط المعاينة أسفل شاشة الفتح: الأولى ممتدة بلون بني مشمشي
/// هادئ والباقي شفاف — زخرفة بصرية فقط.
class _Dots extends StatelessWidget {
  final _SplashColors colors;
  const _Dots(this.colors);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 28,
          height: 8,
          decoration: BoxDecoration(
            color: colors.dotActive,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        for (var i = 0; i < 2; i++) ...[
          const SizedBox(width: 7),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: colors.dotIdle,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ],
    );
  }
}

/// خلفية شاشة الفتح: تدرج هادئ بسطوع التطبيق ولمسة مشمشية
/// حول القوس.
class _BackdropPainter extends CustomPainter {
  final _SplashColors colors;
  const _BackdropPainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.backdropTop,
            colors.backdropMid,
            colors.backdropBottom,
          ],
          stops: const [0, 0.62, 1],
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
            colors.backdropGlow,
            colors.backdropGlow.withValues(alpha: 0),
          ],
          stops: const [0, 0.72],
        ).createShader(glowRect),
    );
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) => old.colors != colors;
}

/// داخل القوس: سطح متدرج هادئ بلمسة مشمشية أعلى المنتصف،
/// وهلال ونجوم خافتة ليلًا أو شمس هادئة وبريق نهارًا — إضاءة
/// بلا توهّج.
class _ArchPainter extends CustomPainter {
  final _SplashColors colors;
  const _ArchPainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.archTop, colors.archBottom],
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
          colors: [colors.archGlow, colors.archGlow.withValues(alpha: 0)],
          stops: const [0, 0.72],
        ).createShader(glowRect),
    );

    // نجوم/بريق خافت ثابت المواضع.
    final sparkle = Paint()..color = colors.sparkle;
    const spots = [
      (0.20, 0.16),
      (0.34, 0.30),
      (0.66, 0.13),
      (0.82, 0.27),
      (0.24, 0.42),
      (0.78, 0.44),
    ];
    for (final s in spots) {
      canvas.drawCircle(
        Offset(size.width * s.$1, size.height * s.$2),
        1.6,
        sparkle,
      );
    }

    // هلال مشمشي هادئ أعلى القوس ليلًا، وشمس ذهبية هادئة
    // بهالة خفيفة نهارًا — الموضع والحجم نفسهما.
    final center = Offset(size.width * 0.50, size.height * 0.155);
    final r = size.width * 0.055;
    if (colors.isDark) {
      canvas.drawCircle(center, r, Paint()..color = colors.orb);
      canvas.drawCircle(
        center + Offset(r * 0.45, -r * 0.28),
        r * 0.86,
        Paint()..color = colors.orbCut,
      );
    } else {
      canvas.drawCircle(
        center,
        r * 1.9,
        Paint()..color = colors.orb.withValues(alpha: 0.18),
      );
      canvas.drawCircle(center, r, Paint()..color = colors.orb);
    }
  }

  @override
  bool shouldRepaint(covariant _ArchPainter old) => old.colors != colors;
}

/// دخول الوجهة بعد تلاشي الافتتاحية: تلاشي كامل مع صعود
/// وتكبير خفيفين جدًا فوق خلفية التطبيق المكشوفة أصلًا، فلا
/// قفزة. المسار غير معتم حتى تبقى الخلفية ظاهرة أثناء الدخول
/// ولا يتغير شيء لحظة إزالة مسار الافتتاحية. تقليل الحركة:
/// تلاشي قصير فقط بلا صعود ولا تكبير.
Route<void> _splashExitRoute(
  WidgetBuilder builder, {
  required bool reducedMotion,
}) {
  final duration = reducedMotion
      ? SplashScreen.enterRouteReducedMotion
      : SplashScreen.enterRoute;
  return PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, _, __) => builder(context),
    transitionsBuilder: (_, animation, __, child) {
      final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      if (reducedMotion) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.014),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.992, end: 1).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}
