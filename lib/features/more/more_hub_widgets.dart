// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'more_registry.dart';

/// عناصر واجهة «المزيد» القابلة للاختبار وحدها: ترويسة قسم، نجمة
/// التثبيت، قسم المفضلة (بحالة فارغة صادقة)، قسم «استخدمتها مؤخرًا»،
/// وبطاقة أداة/وحدة. الشاشة نفسها تملك الحالة والتخزين فقط.

class MoreSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  /// إجراء اختياري في طرف الترويسة (مثل مسح الأخيرة).
  final Widget? trailing;

  const MoreSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, color: primary, size: 20),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 1.4,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withValues(alpha: 0.35),
                  primary.withValues(alpha: 0.0),
                ],
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
              ),
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ],
    );
  }
}

/// نجمة التثبيت: زر مستقل واضح (لا ضغط مطوّل فقط) بتسمية قارئ شاشة
/// تسمي الأداة والفعل، وحالة ممتلئة/فارغة لا لون فقط.
class MoreFavoriteStarButton extends StatelessWidget {
  final MoreTool tool;
  final bool isFavorite;
  final VoidCallback onPressed;

  const MoreFavoriteStarButton({
    super.key,
    required this.tool,
    required this.isFavorite,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = isFavorite
        ? l10n.moreFavoriteRemove(tool.titleFor(l10n))
        : l10n.moreFavoriteAdd(tool.titleFor(l10n));
    // دلالة صريحة: تلميح IconButton وحده لا يضمن تسمية زر لقارئ الشاشة.
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: IconButton(
          tooltip: label,
          icon: Icon(
            isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
            color: thalabColorOnSurface(tool.color,
                Theme.of(context).brightness == Brightness.dark, 3.2),
            size: 20,
          ),
          constraints: const BoxConstraints(
            minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
          padding: EdgeInsets.zero,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

/// رقاقة أداة في المفضلة/الأخيرة: نقر يفتح، ضغط مطوّل يثبّت/يلغي.
class _MoreToolChip extends StatelessWidget {
  final MoreTool tool;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _MoreToolChip({
    required this.tool,
    required this.isFavorite,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PressableScale(
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: isFavorite
          ? '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${l10n.moreFavoriteState}'
          : tool.titleFor(l10n),
      child: Container(
        constraints: const BoxConstraints(minHeight: ThalabTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: tool.color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: tool.color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tool.icon,
                color: thalabColorOnSurface(tool.color,
                    Theme.of(context).brightness == Brightness.dark, 3.2),
                size: 16),
            const SizedBox(width: 6),
            Text(
              tool.titleFor(l10n),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            if (isFavorite) ...[
              const SizedBox(width: 4),
              Icon(Icons.star_rounded,
                  color: thalabColorOnSurface(tool.color,
                      Theme.of(context).brightness == Brightness.dark, 3.2),
                  size: 13),
            ],
          ],
        ),
      ),
    );
  }
}

Widget _animatedChips(BuildContext context, List<Widget> chips, String key) {
  // تبديل هادئ عند تغيّر القائمة (تثبيت/فتح أداة) يحترم تقليل الحركة.
  final duration = ThalabMotion.effective(context, ThalabMotion.navItem);
  return AnimatedSize(
    duration: duration,
    curve: ThalabMotion.enter,
    alignment: AlignmentDirectional.topStart,
    child: AnimatedSwitcher(
      duration: duration,
      switchInCurve: ThalabMotion.enter,
      switchOutCurve: ThalabMotion.exit,
      child: Wrap(
        key: ValueKey<String>(key),
        spacing: 8,
        runSpacing: 8,
        children: chips,
      ),
    ),
  );
}

/// قسم المفضلة أعلى «المزيد»: يظهر دائمًا؛ فارغًا يقول ذلك صراحةً
/// ويشرح التثبيت بدل اقتراحات مزيّفة أو اختفاء صامت.
class MoreFavoritesSection extends StatelessWidget {
  final List<MoreTool> tools;
  final void Function(MoreTool tool) onOpen;
  final void Function(MoreTool tool) onToggleFavorite;

  const MoreFavoritesSection({
    super.key,
    required this.tools,
    required this.onOpen,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoreSectionHeader(
          title: l10n.moreFavoritesTitle,
          icon: Icons.star_rounded,
        ),
        const SizedBox(height: 10),
        if (tools.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.star_border_rounded,
                  color: thalabMuted(context),
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.moreFavoritesEmptyTitle,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.moreFavoritesEmptyHint,
                        style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          _animatedChips(
              context,
              [
                for (final t in tools)
                  _MoreToolChip(
                    tool: t,
                    isFavorite: true,
                    onTap: () => onOpen(t),
                    onLongPress: () => onToggleFavorite(t),
                  ),
              ],
              'fav:${tools.map((t) => t.id).join(',')}'),
      ],
    );
  }
}

/// قسم «استخدمتها مؤخرًا»: آخر أدوات فُتحت فعلًا (الأحدث أولًا)، مع
/// مسح صريح. لا يظهر قبل أول استعمال — قسم فارغ ثانٍ ضجيج لا صدق.
class MoreRecentsSection extends StatelessWidget {
  final List<MoreTool> tools;
  final Set<String> favoriteIds;
  final void Function(MoreTool tool) onOpen;
  final void Function(MoreTool tool) onToggleFavorite;
  final VoidCallback onClear;

  const MoreRecentsSection({
    super.key,
    required this.tools,
    required this.favoriteIds,
    required this.onOpen,
    required this.onToggleFavorite,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    if (tools.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoreSectionHeader(
          title: l10n.moreRecentsTitle,
          icon: Icons.history_rounded,
          trailing: TextButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.delete_sweep_rounded, size: 16),
            label: Text(l10n.moreRecentsClear),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, ThalabTouch.min),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _animatedChips(
            context,
            [
              for (final t in tools)
                _MoreToolChip(
                  tool: t,
                  isFavorite: favoriteIds.contains(t.id),
                  onTap: () => onOpen(t),
                  onLongPress: () => onToggleFavorite(t),
                ),
            ],
            'recent:${tools.map((t) => t.id).join(',')}'),
      ],
    );
  }
}

/// بطاقة أداة في الشبكة: نقر يفتح، نجمة أو ضغط مطوّل يثبّت.
///
/// النجمة أخت البطاقة في Stack لا ابنتها: PressableScale بتسمية صريحة
/// يستبعد دلالات أبنائه، فنجمة داخله كانت ستختفي عن قارئ الشاشة.
class MoreToolTile extends StatelessWidget {
  final MoreTool tool;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const MoreToolTile({
    super.key,
    required this.tool,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: PressableScale(
            onTap: onTap,
            onLongPress: onToggleFavorite,
            semanticLabel: isFavorite
                ? '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}${l10n.commonSemanticSeparator}${l10n.moreFavoriteState}'
                : '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: tool.color.withValues(alpha: 0.28)),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tool.color.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(tool.icon,
                          color: thalabColorOnSurface(tool.color,
                              theme.brightness == Brightness.dark, 3.2),
                          size: 22),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tool.titleFor(l10n),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // النجمة زر مستقل فوق البطاقة: نقرها يثبّت فقط ولا يفتح.
        PositionedDirectional(
          top: -10,
          end: -10,
          child: MoreFavoriteStarButton(
            tool: tool,
            isFavorite: isFavorite,
            onPressed: onToggleFavorite,
          ),
        ),
      ],
    );
  }
}

/// بطاقة وحدة كبيرة (Bento): نقر يفتح، نجمة أو ضغط مطوّل يثبّت —
/// الوحدات الكبيرة كانت خارج المفضلة قبل هذه الوحدة. النجمة أخت
/// البطاقة لنفس سبب دلالات الوصول في [MoreToolTile].
class MoreModuleCard extends StatelessWidget {
  final MoreTool tool;
  final String badge;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const MoreModuleCard({
    super.key,
    required this.tool,
    required this.badge,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = tool.color;
    return Stack(
      children: [
        Positioned.fill(
          child: PressableScale(
            onTap: onTap,
            onLongPress: onToggleFavorite,
            semanticLabel: isFavorite
                ? '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}${l10n.commonSemanticSeparator}${l10n.moreFavoriteState}'
                : '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: isDark ? 0.22 : 0.11),
                    theme.cardColor,
                  ],
                  begin: AlignmentDirectional.topEnd,
                  end: AlignmentDirectional.bottomStart,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.35 : 0.26),
                ),
              ),
              child: Stack(
                children: [
                  PositionedDirectional(
                    start: -10,
                    bottom: -14,
                    child: Icon(
                      tool.icon,
                      size: 74,
                      color: accent.withValues(alpha: 0.09),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(tool.icon,
                                  color: thalabColorOnSurface(
                                      accent, isDark, 3.2),
                                  size: 21),
                            ),
                            const SizedBox(width: 6),
                            if (badge.isNotEmpty)
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    badge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      // لون الأداة الخام فوق صبغته يهبط
                                      // تحت AA نصًا صغيرًا؛ onSurface آمن.
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            // مكان النجمة الأخت حتى لا يغطي الشارة.
                            const SizedBox(width: ThalabTouch.min),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          tool.titleFor(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tool.subtitleFor(l10n),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: thalabMuted(context),
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 4,
          end: 4,
          child: MoreFavoriteStarButton(
            tool: tool,
            isFavorite: isFavorite,
            onPressed: onToggleFavorite,
          ),
        ),
      ],
    );
  }
}
