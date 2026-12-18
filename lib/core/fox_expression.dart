// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// حالات الثعلب التعبيرية للملف الشخصي: رسوم مستقلة معتمدة من
/// أحمد من ثعلب اللوجو الحقيقي، كل تعبير أصل شفاف منفصل بلا
/// وسم نصي، تنعكس على الهوية وشارة المزاج وكارت التعريف
/// وويدجت «المزيد».
enum FoxExpression {
  laughing,
  sad,
  tender,
  angry,
  sleepy,
  surprised,
  confident,
  shy;

  String get id => name;

  String get asset => 'assets/images/fox_moods/fox_$name.webp';

  static FoxExpression fromId(String? raw) => FoxExpression.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => FoxExpression.laughing,
      );

  String labelFor(AppLocalizations l10n) => switch (this) {
        FoxExpression.laughing => l10n.profileMoodLaughing,
        FoxExpression.sad => l10n.profileMoodSad,
        FoxExpression.tender => l10n.profileMoodTender,
        FoxExpression.angry => l10n.profileMoodAngry,
        FoxExpression.sleepy => l10n.profileMoodSleepy,
        FoxExpression.surprised => l10n.profileMoodSurprised,
        FoxExpression.confident => l10n.profileMoodConfident,
        FoxExpression.shy => l10n.profileMoodShy,
      };

  IconData get badgeIcon => switch (this) {
        FoxExpression.laughing => Icons.sentiment_very_satisfied_rounded,
        FoxExpression.sad => Icons.sentiment_dissatisfied_rounded,
        FoxExpression.tender => Icons.favorite_rounded,
        FoxExpression.angry => Icons.whatshot_rounded,
        FoxExpression.sleepy => Icons.bedtime_rounded,
        FoxExpression.surprised => Icons.auto_awesome_rounded,
        FoxExpression.confident => Icons.workspace_premium_rounded,
        FoxExpression.shy => Icons.spa_rounded,
      };

  Color get badgeColor => switch (this) {
        FoxExpression.laughing => const Color(0xFFF36B21),
        FoxExpression.sad => const Color(0xFF5B7C99),
        FoxExpression.tender => const Color(0xFFE05260),
        FoxExpression.angry => const Color(0xFFC0392B),
        FoxExpression.sleepy => const Color(0xFF5B5BD6),
        FoxExpression.surprised => const Color(0xFFF2A93B),
        FoxExpression.confident => const Color(0xFFB45309),
        FoxExpression.shy => const Color(0xFFE88CA0),
      };
}

/// ثعلب اللوجو بحالته التعبيرية المستقلة وشارتها، وبلا أي
/// خلفية سوداء/بيضاء خلفه.
class FoxExpressionAvatar extends StatelessWidget {
  final FoxExpression expression;
  final double size;
  final bool showBadge;

  const FoxExpressionAvatar({
    super.key,
    required this.expression,
    this.size = 96,
    this.showBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    Widget fox = Image.asset(
      expression.asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      // الأصل ٥١٢×٥١٢ ويُعرض أصغر بكثير: فكّ بحجم العرض الفعلي.
      cacheWidth:
          (size * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, 512),
      errorBuilder: (_, __, ___) => Icon(
        Icons.pets_rounded,
        size: size * 0.55,
        color: expression.badgeColor,
      ),
    );
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 320),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(anim),
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: SizedBox(
          key: ValueKey(expression),
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (expression == FoxExpression.tender ||
                  expression == FoxExpression.shy)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          expression.badgeColor.withValues(alpha: 0.20),
                          expression.badgeColor.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              fox,
              if (showBadge)
                PositionedDirectional(
                  end: -size * 0.02,
                  bottom: -size * 0.02,
                  child: Container(
                    width: size * 0.34,
                    height: size * 0.34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: expression.badgeColor.withValues(alpha: 0.45),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      expression.badgeIcon,
                      size: size * 0.20,
                      color: expression.badgeColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
