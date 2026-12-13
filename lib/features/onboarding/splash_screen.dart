import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'onboarding_state.dart';

/// شاشة الفتح: ثعلب حي + موجات نابضة + ظهور متتابع للأقسام.
///
/// مع تقليل الحركة من النظام تقف الموجات والثعلب، ويظهر المحتوى فورًا،
/// وتقصر مدة العرض الأدنى (انظر [OnboardingState.splashMinShow]) فلا
/// ينتظر المستخدم حركةً طلب إيقافها. المحتوى قابل للتمرير حتى لا يفيض
/// مع تكبير النص أو الشاشات القصيرة.
class SplashScreen extends StatefulWidget {
  final WidgetBuilder homeBuilder;
  final WidgetBuilder onboardingBuilder;

  /// تهيئة الخدمات في الخلفية (الإشعارات…). تنتظرها الافتتاحية بحدّ أقصى ثوانٍ قليلة.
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

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rings;
  String _name = '';
  bool _precached = false;

  /// تقليل الحركة يُقرأ من المنصة مباشرة لأن قرار مدة العرض يحدث قبل
  /// أول بناء، و[MediaQuery] غير متاح في initState.
  bool get _reducedMotion => WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

  @override
  void initState() {
    super.initState();
    _rings = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (!_reducedMotion) _rings.repeat();
    _go();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تحميل مسبق لصور الثعلب حتى لا تظهر متأخرة في الصفحة الرئيسية.
    if (!_precached) {
      _precached = true;
      precacheImage(
        const AssetImage('assets/images/app_logo.png'),
        context,
      ).catchError((_) {});
      precacheImage(
        const AssetImage('assets/images/fox_head.png'),
        context,
      ).catchError((_) {});
    }
    // لو تغيّر إعداد تقليل الحركة أثناء العرض نوقف الموجات فورًا.
    if (ThalabMotion.reduced(context)) {
      _rings.stop();
    } else if (!_rings.isAnimating) {
      _rings.repeat();
    }
  }

  Future<void> _go() async {
    final prefs = await SharedPreferences.getInstance();
    final isFirst = OnboardingState.isFirstLaunch(prefs);
    final name = (prefs.getString(OnboardingState.userNameKey) ?? '').trim();
    if (mounted && name.isNotEmpty) setState(() => _name = name);

    // أول مرة: افتتاحية كاملة. بعدها: لمحة سريعة بدل 2.6 ثانية،
    // وأقصر مع تقليل الحركة.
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

    // لو تأخرت التهيئة عن الحدّ الأقصى نكمل الفتح ثم نعيد جدولة الأذان فور اكتمالها.
    if (!bootFinished) {
      boot
          .then(
            (_) => RafiqNotificationsService.instance.resyncFromSavedLocation(),
          )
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

  @override
  void dispose() {
    _rings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = thalabMuted(context);
    final l10n = AppLocalizations.of(context);
    final reduced = ThalabMotion.reduced(context);

    return Scaffold(
      body: Container(
        width: double.infinity,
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
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: ThalabSpacing.hero),
                    SizedBox(
                      width: 260,
                      height: 260,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // الموجات زخرفة: لا معنى لها لقارئ الشاشة.
                          ExcludeSemantics(
                            child: AnimatedBuilder(
                              animation: _rings,
                              builder: (_, __) => CustomPaint(
                                size: const Size(260, 260),
                                painter: _RingsPainter(
                                  reduced ? 0 : _rings.value,
                                  ThalabTheme.foxOrange,
                                ),
                              ),
                            ),
                          ),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: reduced
                                ? Duration.zero
                                : const Duration(milliseconds: 900),
                            curve: Curves.easeOutBack,
                            builder: (_, v, child) => Opacity(
                              opacity: v.clamp(0.0, 1.0),
                              child: Transform.rotate(
                                angle: reduced ? 0 : (1 - v) * -0.5,
                                child: Transform.scale(
                                  scale: reduced ? 1 : 0.5 + 0.5 * v,
                                  child: child,
                                ),
                              ),
                            ),
                            child: const FoxMascot(
                              size: 150,
                              mood: FoxMood.idle,
                              showBadge: false,
                              emblem: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: ThalabSpacing.huge),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 250),
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.appTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: ThalabType.heavy,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: ThalabSpacing.sm),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 450),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ThalabSpacing.page,
                        ),
                        child: Text(
                          _name.isEmpty
                              ? l10n.splashTagline
                              : l10n.splashWelcomeBack(_name),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: ThalabType.bodyLg,
                            color: muted,
                            fontWeight: ThalabType.medium,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    // رقائق الأقسام زخرفة بصرية؛ أسماء الأقسام تُشرح
                    // في الترحيب، وقراءة الرموز هنا ضوضاء.
                    const ExcludeSemantics(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FadeSlideIn(
                            delay: Duration(milliseconds: 600),
                            child: _EmojiChip('🕌'),
                          ),
                          FadeSlideIn(
                            delay: Duration(milliseconds: 700),
                            child: _EmojiChip('📸'),
                          ),
                          FadeSlideIn(
                            delay: Duration(milliseconds: 800),
                            child: _EmojiChip('🎧'),
                          ),
                          FadeSlideIn(
                            delay: Duration(milliseconds: 900),
                            child: _EmojiChip('🧰'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: ThalabSpacing.hero),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 400),
                      child: Semantics(
                        label: l10n.splashLoading,
                        child: SizedBox(
                          width: 120,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              ThalabSpacing.md,
                            ),
                            child: LinearProgressIndicator(
                              // مع تقليل الحركة شريط ثابت لا نابض.
                              value: reduced ? 1 : null,
                              minHeight: 4,
                              color: ThalabTheme.foxOrange,
                              backgroundColor: ThalabTheme.foxOrange.withValues(
                                alpha: 0.13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: ThalabSpacing.hero),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmojiChip extends StatelessWidget {
  final String emoji;
  const _EmojiChip(this.emoji);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: ThalabSpacing.sm),
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.mdAll,
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 22)),
    );
  }
}

class _RingsPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RingsPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 3; i++) {
      final phase = (progress + i / 3) % 1.0;
      final radius = 74 + phase * 56;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = color.withValues(alpha: (1 - phase) * 0.28);
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) =>
      old.progress != progress || old.color != color;
}
