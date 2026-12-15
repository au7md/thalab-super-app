// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// هوية رفيق النهارية المشمسة المعتمدة: برتقالي/جمر/عاجي/مريمية/ذهبي هادئ،
/// وليلي دافئ. أسماء الحقول تاريخية (purple/navy) وقيمها مشمسة.
abstract final class RafiqV6 {
  static const cream = Color(0xFFFFF7ED);
  static const night = Color(0xFF211E1A);
  static const purple = Color(0xFFB83A18);
  static const purpleLight = Color(0xFFF36B21);
  static const gold = Color(0xFFD59A2A);
  static const navy = Color(0xFFB83A18);
  static const navyEnd = Color(0xFFF18A3C);
  static Color background(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : cream;
}

/// دخول متتابع مميز: تلاشي + انزلاق، ويتوقف مع تقليل حركة النظام.
class V6Entrance extends StatelessWidget {
  const V6Entrance({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 520 + index * 55),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
