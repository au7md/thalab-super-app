// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// هوية رفيق V6 المعتمدة: كريمي/بنفسجي/ذهبي/كحلي ليلي.
abstract final class RafiqV6 {
  static const cream = Color(0xFFFBF6EC);
  static const night = Color(0xFF100C1E);
  static const purple = Color(0xFF4B2A85);
  static const purpleLight = Color(0xFF6D4AC8);
  static const gold = Color(0xFFC9A24B);
  static const navy = Color(0xFF131E3A);
  static const navyEnd = Color(0xFF3B2A6E);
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
