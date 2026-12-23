// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'more_registry.dart';

/// عناصر واجهة «المزيد» — «لوحة حية»: ترويسة قسم، بطاقة ركن
/// بسهم في ركنها، بطاقة «صدقة جارية» الخضراء العريضة، بطاقة
/// «جيب الثعلب السري» الداكنة العريضة، كارت أداة مستقل مفرود
/// بسهم فتح دائري، وبطاقة مشاركة التطبيق. لا مفضلة ولا أخيرة
/// ولا نجمة تثبيت ولا بلاطات ملتصقة.

class MoreSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const MoreSectionHeader({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final primary = ThalabPalette.accentReadable(context);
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
                  primary.withValues(alpha: 0.18),
                  primary.withValues(alpha: 0.0),
                ],
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// شارة أيقونة واحدة لكل بطاقات الصفحة: مقاس وزاوية وصبغة
/// هادئة موحّدة، والأيقونة بلون مقروء في الوضعين.
Widget _iconBadge(BuildContext context, IconData icon, Color color) {
  final calm = ThalabCardSurface.calmColor(context, color);
  return Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: Color.alphaBlend(
        calm.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? 0.20 : 0.14,
        ),
        ThalabPalette.card(context),
      ),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(
      icon,
      size: 23,
      color: thalabColorOnSurface(
        calm,
        Theme.of(context).brightness == Brightness.dark,
        3.2,
      ),
    ),
  );
}

IconData _chevron(BuildContext context) =>
    Directionality.of(context) == TextDirection.rtl
    ? Icons.chevron_left_rounded
    : Icons.chevron_right_rounded;

/// بطاقة ركن (طلاب/تركيز): نفس سطح وشكل كل بطاقات الصفحة،
/// وتملأ ارتفاع صفّها كاملًا فتتساوى البطاقتان مهما اختلف
/// طول الوصف أو الشارة (الصف IntrinsicHeight + stretch).
class MoreCornerCard extends StatelessWidget {
  final MoreTool tool;
  final String badge;
  final VoidCallback onTap;
  final int? pattern;

  const MoreCornerCard({
    super.key,
    required this.tool,
    required this.badge,
    required this.onTap,
    this.pattern,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel:
          '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
      child: ThalabCardSurface(
        color: tool.color,
        seed: tool.id,
        pattern: pattern,
        minHeight: 150,
        child: Stack(
          children: [
            PositionedDirectional(
              top: 0,
              end: 0,
              child: MoreOpenArrow(color: tool.color),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _iconBadge(context, tool.icon, tool.color),
                const SizedBox(height: 10),
                Text(
                  tool.titleFor(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tool.subtitleFor(l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 8),
                // موضع شارة ثابت الارتفاع في البطاقتين حتى لو
                // فرغت واحدة: لا قفز ولا اختلاف حجم.
                SizedBox(
                  height: 24,
                  child: badge.isEmpty
                      ? null
                      : Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ThalabCardSurface.calmColor(
                                context,
                                tool.color,
                              ).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: thalabColorOnSurface(
                                  ThalabCardSurface.calmColor(
                                    context,
                                    tool.color,
                                  ),
                                  theme.brightness == Brightness.dark,
                                  4.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// سهم فتح دائري في الجنب الفاضي من الكارت.
class MoreOpenArrow extends StatelessWidget {
  final Color color;

  const MoreOpenArrow({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = ThalabPalette.identity(context, this.color);
    return Container(
      width: 31,
      height: 31,
      decoration: BoxDecoration(
        color: theme.cardColor.withValues(alpha: 0.85),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Icon(
        _chevron(context),
        size: 18,
        color: thalabColorOnSurface(
          color,
          theme.brightness == Brightness.dark,
          3.2,
        ),
        textDirection: TextDirection.ltr,
      ),
    );
  }
}

/// كارت أداة/ركن عريض: نفس قالب كل بطاقات الصفحة — سطح
/// موحّد بنقش مميز من [seed]، شارة أيقونة 44، عنوان ووصف،
/// وسهم فتح دائري في الجنب الفاضي.
class MoreToolCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// بذرة نقش الخلفية (معرّف البطاقة)؛ غيابها يأخذ العنوان.
  final String? seed;
  final int? pattern;

  const MoreToolCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.seed,
    this.pattern,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: '$title${l10n.commonSemanticSeparator}$subtitle',
      child: ThalabCardSurface(
        color: color,
        seed: seed ?? title,
        pattern: pattern,
        minHeight: 76,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            _iconBadge(context, icon, color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: thalabMuted(context),
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            MoreOpenArrow(color: color),
          ],
        ),
      ),
    );
  }
}

/// «جيب الثعلب السري»: بطاقة ككل بطاقات الصفحة بنفس القالب
/// حرفيًا (لا ثعلب كبير ولا قفل زائد ولا سطح مختلف).
class MorePocketCard extends StatelessWidget {
  final MoreTool tool;
  final VoidCallback onTap;
  final int? pattern;

  const MorePocketCard({
    super.key,
    required this.tool,
    required this.onTap,
    this.pattern,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreToolCard(
      icon: Icons.lock_rounded,
      color: tool.color,
      title: tool.titleFor(l10n),
      subtitle: tool.subtitleFor(l10n),
      seed: tool.id,
      pattern: pattern,
      onTap: onTap,
    );
  }
}

/// مشاركة محسّنة: بطاقة بالثعلب ونص المشاركة ورابط التحميل،
/// بمشاركة نظام أو نسخ الرابط — لا إرسال تلقائي لأي مكان.
Future<void> showShareAppSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  Haptics.selectionClick();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ThalabPalette.background(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: ThalabPalette.heroGradient(ctx),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  const FoxMascot(
                    size: 76,
                    mood: FoxMood.idle,
                    showBadge: false,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.moreHubShareSubject,
                    style: TextStyle(
                      color: ThalabPalette.onHero(ctx),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.moreHubShareText,
              style: TextStyle(
                color: thalabMuted(ctx),
                fontSize: 12.5,
                height: 1.7,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Share.share(
                        l10n.moreHubShareText,
                        subject: l10n.moreHubShareSubject,
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(l10n.commonShare),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(
                          text:
                              'https://github.com/au7md/thalab/releases/latest',
                        ),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(l10n.commonCopied)),
                        );
                    },
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: Text(l10n.commonCopy),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// دخول متتابع خفيف لعناصر «المزيد» (حركة مميزة لا صامتة،
/// وتتوقف مع تقليل حركة النظام عبر [FadeSlideIn]).
class MoreEntrance extends StatelessWidget {
  final int index;
  final Widget child;

  const MoreEntrance({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: index * 55),
      child: child,
    );
  }
}
