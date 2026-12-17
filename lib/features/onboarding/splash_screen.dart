import 'dart:async';
import 'dart:convert';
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

import '../rafiq/adhkar_hub_screen.dart';
import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_format.dart';
import '../../core/motion.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'onboarding_state.dart';

/// شاشة الفتح الدائمة اللحظية v2 المعتمدة: نافذة مقوسة بسماء
/// متغيرة مع الوقت وشمس/قمر وكثبان وثعلب شفاف، جملة ترحيبية
/// متغيرة (ثلاث صيغ لكل وقت من ستة، بالاسم، تتبدل بلا تكرار)،
/// وتفاصيل حقيقية من الجهاز: هجري/ميلادي، صلاة قادمة وعدّاد،
/// ورد اليوم وتقدمه إن وجدت ختمة، ذكر وقتك بمصدره، وأكمل من
/// حيث توقفت إن وجدت بياناتها فعلًا وإلا لا تُخترع.
///
/// لا تأخير إقلاع مصطنع: التهيئة تعمل بالتوازي وتختفي الشاشة
/// فور جاهزيتها بعد حد أدنى قصير لقراءة المشهد، وتقليل الحركة
/// يقصّره ويلغي الحركة. الانتقال سلس للرئيسية أو لشاشات
/// البداية أول مرة.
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
  final String gregorian;
  final String nextPrayerName;
  final DateTime nextPrayerTime;
  final int? wirdDone;
  final int? wirdTotal;
  final String? continueText;

  const _SplashData({
    required this.name,
    required this.period,
    required this.variant,
    required this.hijri,
    required this.gregorian,
    required this.nextPrayerName,
    required this.nextPrayerTime,
    required this.wirdDone,
    required this.wirdTotal,
    required this.continueText,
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

  /// كل التفاصيل من بيانات الجهاز الفعلية؛ ما لا بيانات له
  /// (ختمة/آخر توقف) يغيب ولا يُخترع.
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

    // الصلاة القادمة فعلًا، وفجر الغد بعد العشاء.
    final prayers = <(String, DateTime)>[
      ('fajr', pt.fajr),
      ('sunrise', pt.sunrise),
      ('dhuhr', pt.dhuhr),
      ('asr', pt.asr),
      ('maghrib', pt.maghrib),
      ('isha', pt.isha),
    ];
    var next = prayers.firstWhere(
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

    // ورد اليوم من خطة الختمة النشطة نفسها إن وجدت.
    int? wirdDone;
    int? wirdTotal;
    var hasKhatma = false;
    try {
      final raw = prefs.getString('khatma_plan_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        final list = decoded is List
            ? decoded
            : decoded is Map && decoded['plans'] is List
                ? decoded['plans'] as List
                : const [];
        final plans = list.whereType<Map>().toList()
          ..sort((a, b) => ((a['number'] as num?)?.toInt() ?? 1)
              .compareTo((b['number'] as num?)?.toInt() ?? 1));
        Map? active;
        for (final plan in plans) {
          final completed = plan['completedPages'];
          if ((completed is List ? completed.length : 0) < 604) {
            active = plan;
            break;
          }
        }
        active ??= plans.isEmpty ? null : plans.last;
        if (active != null) {
          hasKhatma = true;
          wirdTotal =
              ((active['pagesPerDay'] as num?)?.toInt() ?? 20).clamp(1, 604);
          final completedRaw = active['completedPages'];
          final completed = <int>{
            if (completedRaw is List)
              for (final v in completedRaw)
                if (v is num && v >= 1 && v <= 604) v.toInt(),
          };
          final iso =
              '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
          final wardDates = active['wardDates'];
          final doneToday = active['lastCompletedDate'] == iso ||
              (wardDates is List && wardDates.contains(iso));
          wirdDone = doneToday
              ? wirdTotal
              : (wirdTotal == 0 ? 0 : completed.length % wirdTotal);
        }
      }
    } catch (_) {
      // خطة تالفة: لا ورد يُخترع.
    }

    if (!mounted) {
      return _SplashData(
        name: '',
        period: period,
        variant: variant,
        hijri: '',
        gregorian: '',
        nextPrayerName: next.$1,
        nextPrayerTime: next.$2,
        wirdDone: wirdDone,
        wirdTotal: wirdTotal,
        continueText: null,
      );
    }
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final hijri = l10n.rafiqHomeHijriDate(
      todayH.hDay,
      LocaleFormat.hijriMonthName(l10n, todayH.hMonth.clamp(1, 12)),
      todayH.hYear,
    );
    final gregorian = intl.DateFormat.yMMMMd(locale).format(now);

    // أكمل من حيث توقفت: آخر صفحة مصحف فعلية، وإلا تقدم أذكار
    // اليوم الجزئي، وإلا عدّاد سبحة جارٍ. لا بيانات = لا بطاقة.
    String? continueText;
    final lastPage = prefs.getInt('quran_last_page');
    if (hasKhatma || (lastPage != null && lastPage > 1)) {
      continueText = l10n.splashContinueMushaf((lastPage ?? 1).clamp(1, 604));
    } else {
      final dateKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final categories = adhkarCategories();
      for (final key in const ['sabah', 'masaa', 'nawm']) {
        final total =
            categories.where((c) => c.key == key).firstOrNull?.items.length ??
                0;
        final done = prefs.getInt('adhkar_v2_${key}_$dateKey') ?? 0;
        if (total > 0 && done > 0 && done < total) {
          continueText = l10n.splashContinueAdhkar(done, total);
          break;
        }
      }
      if (continueText == null) {
        final current = prefs.getInt('tasbih_current') ?? 0;
        final target = prefs.getInt('tasbih_custom_target') ?? 100;
        if (current > 0 && current < target) {
          continueText = l10n.splashContinueTasbih(current, target);
        }
      }
    }

    return _SplashData(
      name: (prefs.getString(OnboardingState.userNameKey) ?? '').trim(),
      period: period,
      variant: variant,
      hijri: hijri,
      gregorian: gregorian,
      nextPrayerName: PrayerSettings.labelFor(l10n, next.$1),
      nextPrayerTime: next.$2,
      wirdDone: wirdDone,
      wirdTotal: wirdTotal,
      continueText: continueText,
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

  (String, String) _dhikr(AppLocalizations l10n, SplashPeriod period) =>
      switch (period) {
        SplashPeriod.fajr => (l10n.rafiqiDhikrFajr, l10n.rafiqiDhikrFajrSource),
        SplashPeriod.morning => (
            l10n.rafiqiDhikrMorning,
            l10n.rafiqiDhikrMorningSource
          ),
        SplashPeriod.dhuhr => (
            l10n.splashDhikrDhuhr,
            l10n.splashDhikrDhuhrSource
          ),
        SplashPeriod.asr => (l10n.rafiqiDhikrAsr, l10n.rafiqiDhikrAsrSource),
        SplashPeriod.maghrib => (
            l10n.rafiqiDhikrMaghrib,
            l10n.rafiqiDhikrMaghribSource
          ),
        SplashPeriod.night => (
            l10n.rafiqiDhikrNight,
            l10n.rafiqiDhikrNightSource
          ),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = thalabMuted(context);
    final l10n = AppLocalizations.of(context);
    final reduced = ThalabMotion.reduced(context);
    final data = _data;
    final period = data?.period ?? SplashPeriod.morning;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [ThalabTheme.darkBackground, Color(0xFF1B1410)]
                : const [ThalabTheme.creamBackground, Color(0xFFFFE9D3)],
          ),
        ),
        child: SafeArea(
          // ضبط على مقاس الجهاز الفعلي: عرض المحتوى محصور حتى
          // لا يتمدد على الواسع، والنافذة المقوسة تتناسب مع
          // العرض والطول معًا (لا قصّ على الضيق ولا فراغ ميت
          // أسفل الطويل)، والمحتوى متمركز رأسيًا ما دام يسع،
          // ويتمرر بهدوء على القصير/المكبَّر النص.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth = math.min(constraints.maxWidth, 460.0);
              final archSize = math.min(
                contentWidth - 48,
                math.max(210.0, math.min(330.0, constraints.maxHeight * 0.40)),
              );
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: SizedBox(
                      width: contentWidth,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                l10n.appTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 30, fontWeight: ThalabType.heavy),
                              ),
                            ),
                            const SizedBox(height: 14),
                            // مشهد النافذة المقوسة: سماء الوقت وشمس/قمر وكثبان
                            // وثعلب شفاف بلا صندوق (الأسود لأيقونة التطبيق فقط).
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: reduced ? 1 : 0, end: 1),
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 800),
                              curve: ThalabMotion.enter,
                              builder: (context, t, _) => SizedBox(
                                width: archSize,
                                height: archSize,
                                child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(archSize / 2)),
                                      child: CustomPaint(
                                        size: Size(archSize, archSize),
                                        painter: _SkyPainter(period, t),
                                      ),
                                    ),
                                    Container(
                                      width: archSize,
                                      height: archSize,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(archSize / 2)),
                                        border: Border.all(
                                          color: ThalabTheme.foxOrange
                                              .withValues(alpha: 0.45),
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                    Opacity(
                                      opacity: t,
                                      child: Transform.translate(
                                        offset: Offset(0, 16 * (1 - t)),
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                              bottom: archSize * 0.087),
                                          child: FoxMascot(
                                              size: archSize * 0.5,
                                              mood: FoxMood.happy),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (data != null) ...[
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 120),
                                child: Text(
                                  _greeting(l10n, data).$1,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 23,
                                      fontWeight: ThalabType.heavy,
                                      height: 1.45),
                                ),
                              ),
                              const SizedBox(height: 6),
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 220),
                                child: Text(
                                  _greeting(l10n, data).$2,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: muted, height: 1.6),
                                ),
                              ),
                              const SizedBox(height: 16),
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 320),
                                child: _detailCards(l10n, data, muted),
                              ),
                            ] else
                              Semantics(
                                label: l10n.splashLoading,
                                child: SizedBox(
                                  width: 120,
                                  child: LinearProgressIndicator(
                                    value: reduced ? 1 : null,
                                    minHeight: 4,
                                    color: ThalabTheme.foxOrange
                                        .withValues(alpha: 0.5),
                                    backgroundColor: ThalabTheme.foxOrange
                                        .withValues(alpha: 0.13),
                                  ),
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
    );
  }

  Widget _detailCards(AppLocalizations l10n, _SplashData data, Color muted) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final diff = data.nextPrayerTime.difference(now);
    final countdown = diff.inHours > 0
        ? l10n.splashCountdownHours(diff.inHours, diff.inMinutes % 60)
        : l10n.splashCountdownMinutes(math.max(0, diff.inMinutes));
    final timeText =
        intl.DateFormat.jm(Localizations.localeOf(context).toLanguageTag())
            .format(data.nextPrayerTime);
    final dhikr = _dhikr(l10n, data.period);

    Widget card(IconData icon, String title, String body, {double? progress}) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: ThalabTheme.foxOrange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(fontWeight: ThalabType.bold)),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(body, style: TextStyle(color: muted, height: 1.55)),
            if (progress != null) ...[
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 7,
                  color: ThalabTheme.foxOrange,
                  backgroundColor:
                      ThalabTheme.foxOrange.withValues(alpha: 0.15),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        card(Icons.calendar_month_rounded, data.hijri, data.gregorian),
        card(
          Icons.mosque_rounded,
          '${l10n.splashNextPrayer}: ${data.nextPrayerName}',
          '$timeText · $countdown',
        ),
        if (data.wirdDone != null && data.wirdTotal != null)
          card(
            Icons.menu_book_rounded,
            l10n.splashWirdTitle,
            data.wirdDone! >= data.wirdTotal!
                ? l10n.splashWirdDone
                : l10n.splashWirdProgress(data.wirdDone!, data.wirdTotal!),
            progress:
                data.wirdTotal == 0 ? 0 : data.wirdDone! / data.wirdTotal!,
          ),
        card(Icons.favorite_rounded, l10n.rafiqiDhikrTitle,
            '«${dhikr.$1}»\n${dhikr.$2}'),
        if (data.continueText != null)
          card(Icons.play_circle_rounded, l10n.splashContinueTitle,
              data.continueText!),
      ],
    );
  }
}

/// سماء النافذة: تدرج الوقت، شمس تتحرك أو قمر ونجوم، وكثبان هادئة.
class _SkyPainter extends CustomPainter {
  final SplashPeriod period;
  final double t;
  const _SkyPainter(this.period, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    // كل العناصر تتناسب مع مقاس النافذة الفعلي (المرجع 300).
    final k = size.width / 300;
    final colors = switch (period) {
      SplashPeriod.fajr => const [Color(0xFF2E3A5C), Color(0xFFF2A65A)],
      SplashPeriod.morning => const [Color(0xFFBFE3F2), Color(0xFFFFE9C9)],
      SplashPeriod.dhuhr => const [Color(0xFF9AD1F5), Color(0xFFFFF3D6)],
      SplashPeriod.asr => const [Color(0xFFB8D8EA), Color(0xFFF7C873)],
      SplashPeriod.maghrib => const [Color(0xFF5C3A5E), Color(0xFFF28C4B)],
      SplashPeriod.night => const [Color(0xFF141C33), Color(0xFF2E3A5C)],
    };
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );

    final night = period == SplashPeriod.night || period == SplashPeriod.fajr;
    if (night) {
      final star = Paint()..color = Colors.white.withValues(alpha: 0.85);
      const stars = [
        (0.18, 0.16),
        (0.34, 0.30),
        (0.58, 0.14),
        (0.76, 0.28),
        (0.86, 0.12),
        (0.46, 0.38),
        (0.24, 0.44),
        (0.68, 0.42),
      ];
      for (final s in stars) {
        canvas.drawCircle(
            Offset(size.width * s.$1, size.height * s.$2), 1.8 * k, star);
      }
    }

    // شمس بموضع الوقت أو قمر هلالي ليلًا.
    final sunPos = switch (period) {
      SplashPeriod.fajr => const Offset(0.24, 0.62),
      SplashPeriod.morning => const Offset(0.34, 0.34),
      SplashPeriod.dhuhr => const Offset(0.50, 0.20),
      SplashPeriod.asr => const Offset(0.66, 0.36),
      SplashPeriod.maghrib => const Offset(0.76, 0.62),
      SplashPeriod.night => const Offset(0.72, 0.24),
    };
    final center = Offset(
      size.width * sunPos.dx,
      size.height * (sunPos.dy + 0.05 * (1 - t)),
    );
    if (period == SplashPeriod.night) {
      canvas.drawCircle(
          center, 26 * k, Paint()..color = const Color(0xFFF7E8B0));
      canvas.drawCircle(
        center + Offset(12 * k, -7 * k),
        22 * k,
        Paint()..color = colors.first,
      );
    } else {
      canvas.drawCircle(
        center,
        34 * k,
        Paint()..color = const Color(0xFFFFD98A).withValues(alpha: 0.45),
      );
      canvas.drawCircle(
          center, 24 * k, Paint()..color = const Color(0xFFFFC94D));
    }

    // كثبان هادئة أسفل النافذة.
    final dune1 = Paint()..color = const Color(0xFFE8C48F);
    final path1 = Path()
      ..moveTo(0, size.height * 0.82)
      ..quadraticBezierTo(size.width * 0.35, size.height * 0.70,
          size.width * 0.68, size.height * 0.84)
      ..quadraticBezierTo(
          size.width * 0.88, size.height * 0.92, size.width, size.height * 0.88)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path1, dune1);
    final dune2 = Paint()..color = const Color(0xFFD9A85F);
    final path2 = Path()
      ..moveTo(0, size.height * 0.92)
      ..quadraticBezierTo(
          size.width * 0.45, size.height * 0.82, size.width, size.height * 0.94)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path2, dune2);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) =>
      old.period != period || old.t != t;
}
