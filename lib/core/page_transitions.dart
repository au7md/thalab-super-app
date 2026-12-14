// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'motion.dart';

/// انتقال موحّد بين كل الشاشات: تلاشي + انزلاق خفيف يحترم اتجاه RTL.
class ThalabPageTransitionsBuilder extends PageTransitionsBuilder {
  const ThalabPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // تقليل الحركة من النظام: انتقال فوري بلا تلاشٍ/انزلاق.
    if (ThalabMotion.reduced(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: ThalabMotion.enter,
      reverseCurve: ThalabMotion.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        textDirection: Directionality.of(context),
        position: Tween<Offset>(
          begin: const Offset(0.06, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
