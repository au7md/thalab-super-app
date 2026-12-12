import 'dart:async';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/fox_mascot.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';

/// شاشة الفتح: ثعلب حي + موجات نابضة + ظهور متتابع للأقسام.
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

  @override
  void initState() {
    super.initState();
    _rings = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2600))
      ..repeat();
    _go();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تحميل مسبق لصور الثعلب حتى لا تظهر متأخرة في الصفحة الرئيسية.
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage('assets/images/app_logo.png'), context)
          .catchError((_) {});
      precacheImage(const AssetImage('assets/images/fox_head.png'), context)
          .catchError((_) {});
    }
  }

  Future<void> _go() async {
    final prefs = await SharedPreferences.getInstance();
    final isFirst = prefs.getBool('first_launch_v1.7') ?? true;
    final name = (prefs.getString('user_name') ?? '').trim();
    if (mounted && name.isNotEmpty) setState(() => _name = name);

    // أول مرة: افتتاحية كاملة. بعدها: لمحة سريعة (حوالي ثانية) بدل 2.6 ثانية.
    final minShow = Duration(milliseconds: isFirst ? 1700 : 1000);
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
          .then((_) =>
              RafiqNotificationsService.instance.resyncFromSavedLocation())
          .catchError((_) {});
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      fadeScaleRoute((ctx) =>
          isFirst ? widget.onboardingBuilder(ctx) : widget.homeBuilder(ctx)),
    );
  }

  @override
  void dispose() {
    _rings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = thalabMuted(context);

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF121316), Color(0xFF1B1410)]
                : const [Color(0xFFFFF8F0), Color(0xFFFFE9D3)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              SizedBox(
                width: 260,
                height: 260,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _rings,
                      builder: (_, __) => CustomPaint(
                        size: const Size(260, 260),
                        painter:
                            _RingsPainter(_rings.value, ThalabTheme.foxOrange),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Opacity(
                        opacity: v.clamp(0.0, 1.0),
                        child: Transform.rotate(
                          angle: (1 - v) * -0.5,
                          child: Transform.scale(
                              scale: 0.5 + 0.5 * v, child: child),
                        ),
                      ),
                      child: const FoxMascot(
                          size: 150,
                          mood: FoxMood.idle,
                          showBadge: false,
                          emblem: true),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const FadeSlideIn(
                delay: Duration(milliseconds: 250),
                child: Text(
                  'الثعلب',
                  style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 6),
              FadeSlideIn(
                delay: const Duration(milliseconds: 450),
                child: Text(
                  _name.isEmpty
                      ? 'رفيقك اليومي المتكامل'
                      : 'أهلاً بعودتك يا $_name',
                  style: TextStyle(
                      fontSize: 15, color: muted, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 22),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FadeSlideIn(
                      delay: Duration(milliseconds: 600),
                      child: _EmojiChip('🕌')),
                  FadeSlideIn(
                      delay: Duration(milliseconds: 700),
                      child: _EmojiChip('📸')),
                  FadeSlideIn(
                      delay: Duration(milliseconds: 800),
                      child: _EmojiChip('🎧')),
                  FadeSlideIn(
                      delay: Duration(milliseconds: 900),
                      child: _EmojiChip('🧰')),
                ],
              ),
              const Spacer(flex: 3),
              FadeSlideIn(
                delay: const Duration(milliseconds: 400),
                child: SizedBox(
                  width: 120,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      color: ThalabTheme.foxOrange,
                      backgroundColor: Color(0x22E86A17),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 36),
            ],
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
      margin: const EdgeInsets.symmetric(horizontal: 6),
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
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
  bool shouldRepaint(covariant _RingsPainter old) => old.progress != progress;
}
