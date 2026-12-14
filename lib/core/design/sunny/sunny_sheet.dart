// شيت «نهاري مشمس»: السطح اللي بيطلع فوق الهيرو ويحمل المحتوى،
// بحافة ذهبية رفيعة ومقبض اختياري. الشيت هو اللي بيميّز الهوية عن
// الكروت المسطّحة القديمة.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

class SunnySheet extends StatelessWidget {
  const SunnySheet({
    super.key,
    required this.child,
    this.lift = 0,
    this.radius = SunnyRadius.sheet,
    this.showHandle = true,
    this.showPattern = false,
    this.padding = const EdgeInsets.fromLTRB(
      SunnySpace.page,
      SunnySpace.xxl,
      SunnySpace.page,
      SunnySpace.page,
    ),
  });

  /// المحتوى جوّه الشيت.
  final Widget child;

  /// كام بكسل يطلع الشيت فوق اللي قبله. مرّر 22 مثلًا ليتداخل مع الهيرو.
  final double lift;

  final double radius;
  final bool showHandle;
  final bool showPattern;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    final shape = BorderRadius.vertical(top: Radius.circular(radius));
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHandle) const SunnySheetHandle(),
        Padding(padding: padding, child: child),
      ],
    );
    final surface = Container(
      decoration: BoxDecoration(
        color: p.sheet,
        borderRadius: shape,
        border: Border(top: BorderSide(color: p.edge)),
        boxShadow: SunnyElevation.card(p),
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: Stack(
          children: [
            if (showPattern)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [p.edgeSoft, p.edgeSoft.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
            body,
          ],
        ),
      ),
    );
    if (lift == 0) return surface;
    return Transform.translate(offset: Offset(0, -lift), child: surface);
  }
}

/// المقبض الصغير أعلى الشيت.
class SunnySheetHandle extends StatelessWidget {
  const SunnySheetHandle({super.key, this.width = 38, this.height = 4});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: SunnySpace.md, bottom: SunnySpace.sm),
      child: Center(
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: p.ink3,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      ),
    );
  }
}
