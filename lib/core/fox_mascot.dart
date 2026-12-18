// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'theme.dart';

/// أصل الثعلب الشفاف داخل التطبيق: قصّة شفافة تمامًا بلا قرص أو
/// مربع أسود/أبيض خلفها، تندمج مع أي خلفية شاشة. الخلفية السوداء
/// لأيقونة التطبيق الخارجية (اللانشر) فقط، ولا تُستخدم هنا أبدًا.
const String foxTransparentAsset = 'assets/images/fox_icon.webp';

/// حالات الثعلب: كل حالة لها حركة وشارة تعبيرية مختلفة.
enum FoxMood { idle, happy, sleepy, praying, listening, studying, camera }

String foxBadgeFor(FoxMood mood) {
  switch (mood) {
    case FoxMood.happy:
      return '';
    case FoxMood.sleepy:
      return '';
    case FoxMood.praying:
      return '';
    case FoxMood.listening:
      return '';
    case FoxMood.studying:
      return '';
    case FoxMood.camera:
      return '';
    case FoxMood.idle:
      return '';
  }
}

/// الثعلب الحي: شعار التطبيق بحركة تنفّس وتمايل وشارة حسب الحالة.
/// داخل التطبيق دائمًا بخلفية شفافة مندمجًا مع خلفية الشاشة؛
/// الخلفية السوداء لأيقونة التطبيق الخارجية فقط.
class FoxMascot extends StatefulWidget {
  final double size;
  final FoxMood mood;
  final bool showBadge;

  const FoxMascot({
    super.key,
    this.size = 120,
    this.mood = FoxMood.idle,
    this.showBadge = true,
  });

  @override
  State<FoxMascot> createState() => _FoxMascotState();
}

class _FoxMascotState extends State<FoxMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  /// تقليل الحركة من النظام: الثعلب يقف ثابتًا في وضع محايد بدل
  /// التنفس والتمايل المستمرين.
  bool _reducedMotion = false;

  /// الشاشة مغطاة بركن مدفوع: التنفّس يقف حتى تعود للواجهة.
  bool _covered = false;

  Duration _durationFor(FoxMood m) {
    switch (m) {
      case FoxMood.sleepy:
        return const Duration(milliseconds: 3600);
      case FoxMood.happy:
        return const Duration(milliseconds: 650);
      default:
        return const Duration(milliseconds: 2200);
    }
  }

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _durationFor(widget.mood))
      ..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _covered = !(ModalRoute.isCurrentOf(context) ?? true);
    if (_reducedMotion) {
      _c.stop();
      _c.value = 0.5;
    } else if (_covered) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant FoxMascot old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) {
      _c.duration = _durationFor(widget.mood);
      if (!_reducedMotion && !_covered) _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    // زخرفي لقارئ الشاشة: العناوين حوله تحمل المعنى، وشارة الحالة
    // رمز تعبيري كان سيُقرأ بصوت عالٍ بلا فائدة.
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          final sleepy = widget.mood == FoxMood.sleepy;
          final bob = (sleepy ? 2.0 : 6.0) * (t - 0.5);
          final tilt = widget.mood == FoxMood.happy ? (t - 0.5) * 0.16 : 0.0;
          final scale = 1.0 + (sleepy ? 0.02 : 0.035) * t;
          return Transform.translate(
            offset: Offset(0, bob),
            child: Transform.rotate(
              angle: tilt,
              child: Transform.scale(
                scale: scale,
                child: SizedBox(
                  width: s,
                  height: s,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Opacity(
                        opacity: sleepy ? 0.86 : 1.0,
                        child: Image.asset(
                          foxTransparentAsset,
                          width: s,
                          height: s,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Icon(
                            Icons.pets_rounded,
                            size: s * 0.5,
                            color: ThalabTheme.foxOrange,
                          ),
                        ),
                      ),
                      if (widget.showBadge &&
                          foxBadgeFor(widget.mood).isNotEmpty)
                        PositionedDirectional(
                          end: -s * 0.02,
                          bottom: -s * 0.02,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Container(
                              key: ValueKey(widget.mood),
                              width: s * 0.30,
                              height: s * 0.30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.12),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Text(
                                foxBadgeFor(widget.mood),
                                style: TextStyle(fontSize: s * 0.17),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
