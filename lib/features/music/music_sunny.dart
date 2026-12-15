// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// هوية الموسيقى والمسجّل النهارية المشمسة المعتمدة (التصور
/// البصري الكامل، شاشات 25–28 و34): برتقالي وجمر وعاجي وحبر
/// ومريمية وذهبي هادئ، وليلي دافئ بدل البنفسجي والأزرق
/// والزمردي والوردي والأسود البارد.
///
/// قواعد التباين المحسوبة والمختبَرة: الحبر فوق البرتقالي
/// 5.91:1 وفوق الخوخي 7.19:1، والعاجي فوق الجمر 5.41:1،
/// و[goldDeep] فوق العاجي 5.57:1، و[sageDeep] فوق العاجي
/// 9.27:1. البرتقالي والمريمية والذهبي الخام لا تحمل نصًا
/// صغيرًا فوق العاجي أبدًا؛ تُستخدم خلفياتٍ بمقدمة حبر أو
/// أيقوناتٍ كبيرة، والنص الصغير بلون [readable].
abstract final class MusicSunny {
  static const orange = Color(0xFFF36B21);
  static const ember = Color(0xFFB83A18);
  static const emberDeep = Color(0xFF8A2E14);
  static const clay = Color(0xFF9A4A2F);
  static const peach = Color(0xFFF18A3C);
  static const peachSoft = Color(0xFFFFE7D6);
  static const ivory = Color(0xFFFFF7ED);
  static const cardLight = Color(0xFFFFFFFF);
  static const ink = Color(0xFF191714);
  static const sage = Color(0xFF78836A);
  static const sageDeep = Color(0xFF3E4636);
  static const sageSoft = Color(0xFFEDF1E8);
  static const gold = Color(0xFFD59A2A);
  static const goldDeep = Color(0xFF8A5A12);
  static const night = Color(0xFF211E1A);
  static const nightCard = Color(0xFF2B2721);
  static const nightSoft = Color(0xFF3D362C);
  static const mutedLight = Color(0xFF65594D);
  static const mutedDark = Color(0xFFCBB9A4);
  static const borderLight = Color(0xFFF0E4D8);
  static const borderDark = Color(0xFF3D362C);

  /// تدرّج البطل الموحّد: جمر ← برتقالي ← خوخي. لا يحمل نصًا
  /// صغيرًا؛ الأبطال النصية تستخدم [heroTextGradient] بحبر.
  static const heroGradient = LinearGradient(
    colors: [ember, orange, peach],
    begin: AlignmentDirectional.topEnd,
    end: AlignmentDirectional.bottomStart,
  );

  /// تدرّج بطل نصي آمن: برتقالي ← خوخي، والحبر فوق طرفيه
  /// يجتاز 4.5:1 (5.91 و7.19).
  static const heroTextGradient = LinearGradient(
    colors: [orange, peach],
    begin: AlignmentDirectional.topEnd,
    end: AlignmentDirectional.bottomStart,
  );

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color background(BuildContext context) =>
      isDark(context) ? night : ivory;

  static Color card(BuildContext context) =>
      isDark(context) ? nightCard : const Color(0xFFFFFFFF);

  static Color border(BuildContext context) =>
      isDark(context) ? borderDark : borderLight;

  static Color text(BuildContext context) => isDark(context) ? ivory : ink;

  static Color muted(BuildContext context) =>
      isDark(context) ? mutedDark : mutedLight;

  /// لون فئة/شارة قابل للقراءة نصًا صغيرًا في الوضعين.
  static Color readable(BuildContext context, Color sunny) {
    if (!isDark(context)) {
      return switch (sunny) {
        orange => ember,
        peach => ember,
        sage => sageDeep,
        gold => goldDeep,
        _ => sunny,
      };
    }
    return switch (sunny) {
      orange => peach,
      ember => const Color(0xFFF5A36D),
      sage => const Color(0xFFA9B79A),
      sageDeep => const Color(0xFFA9B79A),
      goldDeep => const Color(0xFFE9C37A),
      gold => const Color(0xFFE9C37A),
      _ => sunny,
    };
  }
}

/// دخول الموسيقى المميز: تلاشي وصعود خفيف وتكبير طفيف متتابع
/// (55ms بين العناصر كما في المواصفة)، ويتوقف كاملًا مع تقليل
/// حركة النظام فلا يبقى أي إزاحة أو شفافية.
class MusicSunnyEntrance extends StatelessWidget {
  const MusicSunnyEntrance({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 480 + index * 55),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: Transform.scale(scale: 0.98 + 0.02 * t, child: child),
        ),
      ),
      child: child,
    );
  }
}
