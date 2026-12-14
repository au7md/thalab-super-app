// بلاطة أداة «نهاري مشمس»: قوس فوق وقاعدة شبه مستقيمة، أيقونة فوق
// وتسمية تحت، ونسخة مختارة بتدرّج ذهبي. أقل ارتفاع 68 فاللمس مريح.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

class SunnyTile extends StatelessWidget {
  const SunnyTile({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.selected = false,
    this.badge,
    this.width = 78,
    this.height = 68,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  /// عدّاد صغير فوق البلاطة (مثلًا «3» مهام).
  final String? badge;

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    final foreground = selected ? p.onGold : p.ink2;
    final tile = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: selected ? p.goldGradient : null,
        color: selected ? null : p.card,
        borderRadius: SunnyRadius.tileArch,
        border: Border.all(color: selected ? p.goldDeep : p.edge),
        boxShadow: SunnyElevation.soft(p),
      ),
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: SunnyIcon.md, color: foreground),
                const SizedBox(height: SunnySpace.xs),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SunnySpace.xs,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: SunnyType.label,
                      fontWeight: SunnyType.medium,
                      color: foreground,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (badge != null)
            Positioned(
              top: SunnySpace.sm,
              left: SunnySpace.sm,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: SunnySpace.sm,
                  vertical: SunnySpace.xxs,
                ),
                decoration: BoxDecoration(
                  color: p.olive,
                  borderRadius: SunnyRadius.pillAll,
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    fontSize: SunnyType.label - 1,
                    fontWeight: SunnyType.semibold,
                    color: p.background,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return tile;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: tile,
      ),
    );
  }
}
