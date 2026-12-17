// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'more_registry.dart';

/// عناصر واجهة «المزيد» الجديد كما في المحاكاة المعتمدة: ترويسة
/// قسم، بطاقة ركن، بطاقة «جيب الثعلب السري» الداكنة العريضة،
/// بلاطة أداة صغيرة، صف قائمة، ورقة الأدوات الصغيرة، وبطاقة
/// مشاركة التطبيق. لا مفضلة ولا أخيرة ولا نجمة تثبيت.

class MoreSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const MoreSectionHeader({
    super.key,
    required this.title,
    required this.icon,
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
      ],
    );
  }
}

Widget _iconBadge(BuildContext context, IconData icon, Color color,
    {double size = 38, Color? background, Color? foreground}) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background ?? color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(
      icon,
      size: size * 0.52,
      color: foreground ??
          thalabColorOnSurface(
              color, Theme.of(context).brightness == Brightness.dark, 3.2),
    ),
  );
}

IconData _chevron(BuildContext context) =>
    Directionality.of(context) == TextDirection.rtl
        ? Icons.chevron_left_rounded
        : Icons.chevron_right_rounded;

/// بطاقة ركن كبيرة (طلاب/تركيز): أيقونة وعنوان ووصف وشارة حالة
/// حقيقية من مصدرها، بلا نجمة ولا ضغط مطوّل.
class MoreCornerCard extends StatelessWidget {
  final MoreTool tool;
  final String badge;
  final VoidCallback onTap;

  const MoreCornerCard({
    super.key,
    required this.tool,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel:
          '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _iconBadge(context, tool.icon, tool.color),
            const SizedBox(height: 8),
            Text(
              tool.titleFor(l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              tool.subtitleFor(l10n),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: thalabMuted(context), fontSize: 11.5),
            ),
            if (badge.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tool.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: thalabColorOnSurface(tool.color,
                        theme.brightness == Brightness.dark, 4.5),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// «جيب الثعلب السري»: بطاقة داكنة بعرض كامل تسكن «المزيد»،
/// الثعلب شفاف بلا خلفية، ولا عدّاد محتوى وهي مقفولة — محتويات
/// الجيب لا تظهر لأحد من هنا.
class MorePocketCard extends StatelessWidget {
  final MoreTool tool;
  final VoidCallback onTap;

  const MorePocketCard({
    super.key,
    required this.tool,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel:
          '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 88),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [MoreSunny.ink, MoreSunny.emberDeep],
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: MoreSunny.ink.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            const FoxMascot(size: 52, mood: FoxMood.idle, showBadge: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tool.titleFor(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MoreSunny.ivory,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tool.subtitleFor(l10n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MoreSunny.mutedDark,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.lock_rounded,
                color: MoreSunny.peach, size: 20),
            Icon(_chevron(context),
                color: MoreSunny.mutedDark, textDirection: TextDirection.ltr),
          ],
        ),
      ),
    );
  }
}

/// بلاطة أداة في صف الأدوات (QR/أدوات صغيرة/نسخ/مشاركة).
class MoreToolTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const MoreToolTile({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _iconBadge(context, icon, color, size: 38),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// صف قائمة أخير (إعدادات/ملف شخصي) داخل بطاقة واحدة.
class MoreListRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool showDivider;

  const MoreListRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(bottom: BorderSide(color: theme.dividerColor))
              : null,
        ),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
            Icon(_chevron(context),
                color: thalabMuted(context), textDirection: TextDirection.ltr),
          ],
        ),
      ),
    );
  }
}

/// ورقة الأدوات الصغيرة الخمس: كل أداة بحسابها الفعلي كما هي،
/// والاختيار يغلق الورقة ثم يفتح الأداة من سياق الشاشة الأم.
Future<void> showSmallToolsSheet(
  BuildContext context, {
  required Future<void> Function(MoreTool tool) onOpen,
}) async {
  final l10n = AppLocalizations.of(context);
  Haptics.selectionClick();
  final picked = await showModalBottomSheet<MoreTool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(ctx).dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.moreHubToolbox,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          for (final tool in MoreRegistry.smallTools)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PressableScale(
                onTap: () => Navigator.pop(ctx, tool),
                semanticLabel:
                    '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(ctx).dividerColor),
                  ),
                  child: Row(
                    children: [
                      _iconBadge(ctx, tool.icon, tool.color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tool.titleFor(l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              tool.subtitleFor(l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: thalabMuted(ctx), fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      Icon(_chevron(ctx),
                          color: thalabMuted(ctx),
                          textDirection: TextDirection.ltr),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
  if (picked != null && context.mounted) await onOpen(picked);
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
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
                gradient: MoreSunny.heroTextGradient,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  const FoxMascot(
                      size: 76, mood: FoxMood.idle, showBadge: false),
                  const SizedBox(height: 8),
                  Text(
                    l10n.moreHubShareSubject,
                    style: const TextStyle(
                      color: MoreSunny.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.moreHubShareText,
              style: TextStyle(
                  color: thalabMuted(ctx), fontSize: 12.5, height: 1.7),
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
