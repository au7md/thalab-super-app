// بطاقة «نهاري مشمس»: سطح أبيض (أو زيتوني داكن ليليًا) بحافة ذهبية
// رفيعة وظل بني دافئ، وحدود مستديرة 18. لو فيه onTap بتتحوّل لمنطقة
// لمس كاملة بحد أدنى 48.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

class SunnyCard extends StatelessWidget {
  const SunnyCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(SunnySpace.xl),
    this.radius = SunnyRadius.card,
    this.showEdge = true,
    this.selected = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// الحافة الذهبية. اقفلها للبطاقات اللي جوّه بطاقة.
  final bool showEdge;

  /// محدّد (مثلًا كارت الورد المختار): حافة أقوى وخلفية ذهبية خفيفة.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    final shape = BorderRadius.circular(radius);
    final body = Padding(padding: padding, child: child);
    final decorated = Container(
      decoration: BoxDecoration(
        color: selected ? p.gold.withValues(alpha: 0.10) : p.card,
        borderRadius: shape,
        border: Border.all(
          color: showEdge || selected ? p.edge : p.edgeSoft,
          width: selected ? 1.4 : 1,
        ),
        boxShadow: SunnyElevation.soft(p),
      ),
      child: onTap == null
          ? body
          : Material(
              color: Colors.transparent,
              borderRadius: shape,
              child: InkWell(
                borderRadius: shape,
                onTap: onTap,
                splashColor: p.gold.withValues(alpha: 0.08),
                highlightColor: p.gold.withValues(alpha: 0.04),
                child: body,
              ),
            ),
    );
    if (onTap == null) return decorated;
    return Semantics(button: true, child: decorated);
  }
}
