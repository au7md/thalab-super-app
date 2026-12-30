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

/// حالات الثعلب: كل حالة لها حركة مختلفة.
enum FoxMood { idle, happy, sleepy, praying, listening, studying, camera }

/// الثعلب الحي: شعار التطبيق بحركة تنفّس وتمايل حسب الحالة.
/// داخل التطبيق دائمًا بخلفية شفافة مندمجًا مع خلفية الشاشة؛
/// الخلفية السوداء لأيقونة التطبيق الخارجية فقط.
class FoxMascot extends StatefulWidget {
  final double size;
  final FoxMood mood;

  const FoxMascot({super.key, this.size = 120, this.mood = FoxMood.idle});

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
    // زخرفي لقارئ الشاشة: العناوين حوله تحمل المعنى.
    final sleepy = widget.mood == FoxMood.sleepy;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        // الشجرة الثابتة (الصورة) تُبنى مرة واحدة وتُمرَّر كـchild؛
        // كل إطار تنفّس يعيد بناء التحويلات الثلاثة فقط، لا الصورة
        // من جديد ٦٠ مرة في الثانية.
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
                  // فكّ الترميز بحجم العرض الفعلي لا ٥١٢×٥١٢
                  // كاملة (الأصل ٥١٢، فلا تجاوز له أبدًا).
                  cacheWidth: (s * MediaQuery.devicePixelRatioOf(context))
                      .ceil()
                      .clamp(1, 512),
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.pets_rounded,
                    size: s * 0.5,
                    color: ThalabTheme.foxOrange,
                  ),
                ),
              ),
            ],
          ),
        ),
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_c.value);
          final bob = (sleepy ? 2.0 : 6.0) * (t - 0.5);
          final tilt = widget.mood == FoxMood.happy ? (t - 0.5) * 0.16 : 0.0;
          final scale = 1.0 + (sleepy ? 0.02 : 0.035) * t;
          return Transform.translate(
            offset: Offset(0, bob),
            child: Transform.rotate(
              angle: tilt,
              child: Transform.scale(scale: scale, child: child),
            ),
          );
        },
      ),
    );
  }
}
