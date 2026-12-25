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

/// شاشة الفتح العادية كما اعتمدها أحمد (2026-12-25): الثعلب
/// الشفاف بهالة هادئة فوق خلفية التطبيق المعتمدة نفسها
/// (ThalabBackground خلف كل الشاشات من MaterialApp.builder،
/// فاتحة «ظل ورقة» وليلية بنفس الفكرة)، ثم الاسم وشعاره
/// وتحية الوقت، وبطاقة زجاجية واحدة فيها التاريخ الهجري
/// والميلادي وتحته «سبحان الله وبحمده» بلا مصدر، ثم الصلاة
/// القادمة بموعدها وعدّادها — بلا ورد وبلا ازدحام، وكلها من
/// بيانات الجهاز الفعلية. أسفلها نقاط هادية و«بنجهز رفيقك…».
///
/// الإيقاع: بقاء قصير بلا انتظار مصطنع، ثم خروج على مرحلتين
/// هادئتين فوق الخلفية نفسها فلا وميض أبيض أو أسود، وتقليل
/// الحركة يوقف تنفس الثعلب ونبض النقاط ويقصّر البقاء والخروج.
/// التهيئة تعمل بالتوازي ولا تمدّ البقاء إلا بمهلة قصيرة.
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

  /// بقاء الافتتاحية قبل بدء الخروج: الفتح العادي لمحة قصيرة
  /// عمدًا فلا ينتظر المستخدم كل مرة، وأول تشغيل تقديم أطول
  /// قليلًا للترحيب، وتقليل الحركة يقصّره.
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
  final bool morning;
  final String dateLine;
  final String nextPrayerName;
  final DateTime nextPrayerTime;
  final String locationName;

  const _SplashData({
    required this.name,
    required this.morning,
    required this.dateLine,
    required this.nextPrayerName,
    required this.nextPrayerTime,
    required this.locationName,
  });
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  _SplashData? _data;
  bool _precached = false;

  /// بدأ الخروج: الافتتاحية تتلاشى كاشفة خلفية التطبيق قبل دفع
  /// الوجهة، فلا تبديل مفاجئ بين مشهدين كاملين.
  bool _leaving = false;

  /// تنفس الثعلب الخفيف ونبض نقاط التحميل كما التصور المعتمد؛
  /// يقفان تمامًا مع تقليل الحركة.
  late final AnimationController _breathe;
  late final AnimationController _dots;

  bool get _reducedMotion => WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

  @override
  void initState() {
    super.initState();
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (!_reducedMotion) {
      _breathe.repeat(reverse: true);
      _dots.repeat();
    }
    _go();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      // فكّ ترميز الثعلب بحجم عرضه الفعلي لا الأصل كاملًا: نفس
      // مفتاح ResizeImage الذي يستعمله Image.asset بـcacheWidth
      // أدناه، فلا فكّ ثانٍ ولا صورة تقفز بعد أول إطار.
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final cacheWidth = (136 * dpr).ceil().clamp(1, 512);
      precacheImage(
        ResizeImage(const AssetImage(foxTransparentAsset), width: cacheWidth),
        context,
      ).catchError((Object e) {
        ErrorLog.recordSwallowed(e, where: 'splash:precache-fox');
      });
    }
    // لو تغيّر إعداد تقليل الحركة أثناء العرض نوقف الحركة فورًا.
    if (ThalabMotion.reduced(context)) {
      _breathe.stop();
      _dots.stop();
    } else {
      if (!_breathe.isAnimating) _breathe.repeat(reverse: true);
      if (!_dots.isAnimating) _dots.repeat();
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    _dots.dispose();
    super.dispose();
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
      // التهيئة لا تمدّ الافتتاحية إلا بمهلة قصيرة فوق البقاء.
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

  /// التفاصيل المعروضة من بيانات الجهاز الفعلية: الصلاة القادمة
  /// فعلًا (فجر الغد بعد العشاء)، والتاريخ الهجري بإزاحة
  /// المستخدم المحفوظة والميلادي بلغة التطبيق، واسم الموقع
  /// المحفوظ إن وُجد (لا مدينة مخترعة).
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
        morning: now.hour < 12,
        dateLine: '',
        nextPrayerName: next.$1,
        nextPrayerTime: next.$2,
        locationName: '',
      );
    }
    final l10n = AppLocalizations.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final hijri = l10n.rafiqHomeHijriDate(
      todayH.hDay,
      LocaleFormat.hijriMonthName(l10n, todayH.hMonth.clamp(1, 12)),
      todayH.hYear,
    );
    final gregorian = intl.DateFormat.yMMMMd(localeTag).format(now);

    return _SplashData(
      name: (prefs.getString(OnboardingState.userNameKey) ?? '').trim(),
      morning: now.hour < 12,
      dateLine: '$hijri · $gregorian',
      nextPrayerName: PrayerSettings.labelFor(l10n, next.$1),
      nextPrayerTime: next.$2,
      locationName: (prefs.getString('saved_loc_name') ?? '').trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reduced = ThalabMotion.reduced(context);
    final dark = ThalabPalette.isDark(context);
    final data = _data;
    final fadeOutDuration = reduced
        ? SplashScreen.fadeOutReducedMotion
        : SplashScreen.fadeOut;
    // نصوص التصور المعتمد بسطوعيها: بني دافئ على الكريمي،
    // وعاجي على الكحلي، بتباين واضح فوق الخلفيتين.
    final title = dark ? const Color(0xFFF3EAD9) : const Color(0xFF2B2118);
    final sub = title.withValues(alpha: 0.78);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // أيقونات شريط الحالة تتبع سطوع الافتتاحية نفسها.
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        // شفافة عمدًا: خلفية التطبيق المعتمدة (ThalabBackground)
        // خلفها أصلًا من MaterialApp.builder، فتظهر شاشة الفتح
        // فوقها نفسها وتنتقل لرفيق بلا قفزة ولا وميض، وحين
        // تتلاشى عند الخروج تنكشف الخلفية ذاتها تدريجيًا.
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
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final contentWidth = math.min(constraints.maxWidth, 460.0);
                    // موضع التصور: المحتوى يبدأ نحو سدس الطول،
                    // ويتناسب مع الشاشات القصيرة ويتمركز أفقيًا
                    // ويتمرير بهدوء عند الحاجة فلا قصّ ولا فيض.
                    final topPad = (constraints.maxHeight * 0.135).clamp(
                      36.0,
                      136.0,
                    );
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Center(
                          child: SizedBox(
                            width: contentWidth,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(26, topPad, 26, 34),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _foxHalo(dark, reduced),
                                  const SizedBox(height: 10),
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      l10n.appTitle,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: title,
                                        fontSize: 44,
                                        fontWeight: ThalabType.heavy,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    l10n.splashTagline,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: sub,
                                      fontSize: 17,
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // ارتفاع محجوز ثابت لكتلة التحية
                                  // والبطاقة: ظهور البيانات لا يحرّك
                                  // الثعلب والاسم من مكانهما.
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 196,
                                    ),
                                    child: data != null
                                        ? Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              FadeSlideIn(
                                                delay: const Duration(
                                                  milliseconds: 100,
                                                ),
                                                child: _greetingPill(
                                                  l10n,
                                                  data,
                                                  dark,
                                                  title,
                                                ),
                                              ),
                                              const SizedBox(height: 18),
                                              FadeSlideIn(
                                                delay: const Duration(
                                                  milliseconds: 180,
                                                ),
                                                child: _detailsCard(
                                                  l10n,
                                                  data,
                                                  dark,
                                                  title,
                                                  sub,
                                                ),
                                              ),
                                            ],
                                          )
                                        : Semantics(
                                            label: l10n.splashLoading,
                                            child: const SizedBox(height: 196),
                                          ),
                                  ),
                                  const SizedBox(height: 34),
                                  ExcludeSemantics(
                                    child: _Dots(
                                      controller: _dots,
                                      reduced: reduced,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    l10n.splashPreparing,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: sub,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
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
            ),
          ),
        ),
      ),
    );
  }

  /// الثعلب الشفاف (136) داخل هالة دائرية هادئة (158) كما
  /// التصور، يتنفس صعودًا خفيفًا ويقف مع تقليل الحركة. الأسود
  /// لأيقونة التطبيق فقط، فلا صندوق خلف الثعلب هنا أبدًا.
  Widget _foxHalo(bool dark, bool reduced) {
    final cacheWidth = (136 * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(1, 512);
    final fox = Image.asset(
      foxTransparentAsset,
      key: const ValueKey('splashFox'),
      width: 136,
      height: 136,
      fit: BoxFit.contain,
      // فكّ بحجم العرض الفعلي لا الأصل الكامل.
      cacheWidth: cacheWidth,
      errorBuilder: (_, __, ___) => Icon(
        Icons.pets_rounded,
        size: 92,
        color: dark ? ThalabPalette.apricot : ThalabPalette.ember,
      ),
    );
    return Container(
      width: 158,
      height: 158,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: dark
              ? [
                  const Color(0xFFFFBE6E).withValues(alpha: 0.20),
                  const Color(0xFFFFBE6E).withValues(alpha: 0.06),
                  const Color(0xFFFFBE6E).withValues(alpha: 0),
                ]
              : [
                  Colors.white.withValues(alpha: 0.55),
                  Colors.white.withValues(alpha: 0.12),
                  Colors.white.withValues(alpha: 0),
                ],
          stops: const [0, 0.62, 0.72],
        ),
      ),
      child: reduced
          ? fox
          : AnimatedBuilder(
              animation: _breathe,
              builder: (_, child) => Transform.translate(
                offset: Offset(
                  0,
                  -7 * Curves.easeInOut.transform(_breathe.value),
                ),
                child: child,
              ),
              child: fox,
            ),
    );
  }

  /// تحية الوقت في كبسولة زجاجية كما التصور، وبالاسم إن وُجد
  /// فقط — بلا ألقاب.
  Widget _greetingPill(
    AppLocalizations l10n,
    _SplashData data,
    bool dark,
    Color title,
  ) {
    final greeting = data.morning
        ? l10n.commonGreetingMorning
        : l10n.commonGreetingEvening;
    final text = data.name.isEmpty
        ? '$greeting 🌿'
        : '${l10n.splashGreetingWithName(greeting, data.name)} 🌿';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: title,
          fontSize: 15,
          fontWeight: ThalabType.bold,
          height: 1.5,
        ),
      ),
    );
  }

  /// البطاقة الزجاجية الواحدة كما التصور حرفيًا: التاريخ،
  /// تحته «سبحان الله وبحمده» بلا مصدر، ثم خط فاصل خفيف
  /// والصلاة القادمة بموعدها وموقعها وكبسولة العدّاد — بلا ورد.
  Widget _detailsCard(
    AppLocalizations l10n,
    _SplashData data,
    bool dark,
    Color title,
    Color sub,
  ) {
    final now = DateTime.now();
    final diff = data.nextPrayerTime.difference(now);
    final countdown = diff.inHours > 0
        ? l10n.splashRemainingHours(diff.inHours, diff.inMinutes % 60)
        : l10n.splashRemainingMinutes(math.max(0, diff.inMinutes));
    final timeText = intl.DateFormat.jm(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(data.nextPrayerTime);
    final divider = dark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF966E3C).withValues(alpha: 0.22);

    return Container(
      key: const ValueKey('splashCard'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withValues(alpha: 0.30)
                : const Color(0xFF5A3C14).withValues(alpha: 0.14),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            data.dateLine,
            textAlign: TextAlign.center,
            style: TextStyle(color: sub, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 10),
          Text(
            '«${l10n.splashDhikr}»',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: title,
              fontSize: 17,
              fontWeight: ThalabType.bold,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: divider),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${data.nextPrayerName} $timeText',
                      style: TextStyle(
                        color: title,
                        fontSize: 19,
                        fontWeight: ThalabType.heavy,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.locationName.isEmpty
                          ? l10n.splashNextPrayer
                          : '${l10n.splashNextPrayer} · ${data.locationName}',
                      style: TextStyle(color: sub, fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFFF2B56B).withValues(alpha: 0.14)
                      : const Color(0xFFD97706).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  countdown,
                  style: TextStyle(
                    color: dark
                        ? const Color(0xFFF2B56B)
                        : const Color(0xFF9A5A12),
                    fontSize: 14,
                    fontWeight: ThalabType.bold,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// نقاط التحميل الثلاث أسفل شاشة الفتح كما التصور: تنبض
/// بتتابع خفيف وتقف مع تقليل الحركة — زخرفة بصرية فقط.
class _Dots extends StatelessWidget {
  final AnimationController controller;
  final bool reduced;
  const _Dots({required this.controller, required this.reduced});

  @override
  Widget build(BuildContext context) {
    Widget dot(int i) {
      if (reduced) {
        return Container(
          width: 9,
          height: 9,
          decoration: const BoxDecoration(
            color: Color(0x66D97706),
            shape: BoxShape.circle,
          ),
        );
      }
      return AnimatedBuilder(
        animation: controller,
        builder: (_, __) {
          final phase = (controller.value - i * 0.12) % 1.0;
          final pulse = math.sin(phase * math.pi).clamp(0.0, 1.0);
          return Opacity(
            opacity: 0.22 + 0.78 * pulse,
            child: Transform.scale(
              scale: 1 + 0.35 * pulse,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: Color(0xFFD97706),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          );
        },
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dot(0),
        const SizedBox(width: 9),
        dot(1),
        const SizedBox(width: 9),
        dot(2),
      ],
    );
  }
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
