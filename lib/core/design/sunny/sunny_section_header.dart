// عنوان قسم بهوية «نهاري مشمس»: علامة معيّن ذهبية صغيرة، العنوان،
// خط رفيع يكمّل السطر، وآخر السطر عدّاد أو رابط اختياري.
//
// ignore: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

class SunnySectionHeader extends StatelessWidget {
  const SunnySectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.showRule = true,
    this.diamondSize = 7,
  });

  final String title;
  final Widget? trailing;
  final bool showRule;
  final double diamondSize;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    return Semantics(
      header: true,
      child: Row(
        children: [
          SunnyDiamond(size: diamondSize),
          const SizedBox(width: SunnySpace.sm),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: SunnyType.title,
                fontWeight: SunnyType.bold,
                color: p.ink,
                height: 1.3,
              ),
            ),
          ),
          if (showRule) ...[
            const SizedBox(width: SunnySpace.md),
            Expanded(child: Container(height: 1, color: p.edgeSoft)),
          ],
          if (trailing != null) ...[
            const SizedBox(width: SunnySpace.md),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// علامة المعيّن الذهبية اللي بتسبق عنوان القسم.
class SunnyDiamond extends StatelessWidget {
  const SunnyDiamond({super.key, this.size = 7});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    return SizedBox(
      width: size * 1.6,
      height: size * 1.6,
      child: Center(
        child: Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              gradient: p.diamondGradient,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      ),
    );
  }
}
