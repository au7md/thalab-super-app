// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// عناصر واجهة رئيسية «المزيد» المتكاملة: ورقة مشاركة
/// التطبيق ودخول العناصر المتتابع. بطاقات المشهد القديمة
/// خرجت مع التصميم المتكامل فلا كود ميت لها هنا.

/// مشاركة محسّنة: بطاقة بالثعلب ونص المشاركة ورابط التحميل،
/// بمشاركة نظام أو نسخ الرابط — لا إرسال تلقائي لأي مكان.
/// تُفتح من كبسولة «شارك» في بطاقة حول التطبيق.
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
                          text: 'https://au7md.github.io/thalab/',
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
