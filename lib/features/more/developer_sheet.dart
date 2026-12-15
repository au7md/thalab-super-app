// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'developer_link_policy.dart';
import 'licenses_screen.dart';
import '../../core/design/thalab_design.dart';

const MethodChannel _urlChannel = MethodChannel(
  'com.au7md.thalab_app/audio_studio',
);

/// يفتح وسيلة تواصل معلنة في تطبيق خارجي؛ لو تعذّر (لا يوجد تطبيق)
/// ينسخ رابطها العام للحافظة ويخبر المستخدم.
///
/// مفيش مدخل لروابط حرة هنا: الوسيلة من [DeveloperContact]، والرابط
/// بيعدّي على قائمة السماح في developer_link_policy قبل ما يوصل لقناة
/// النظام أو للحافظة، فمستحيل الشاشة تفتح أو تنسخ سرًا أو رابطًا
/// شايل توكن أو محتوى خزنة أو موقعًا.
Future<void> _openDeveloperContact(
  BuildContext context,
  DeveloperContact contact,
) async {
  final l10n = AppLocalizations.of(context);
  final uri = allowedDeveloperUri(contact.url);
  if (uri == null) {
    // ما بيحصلش مع القائمة الحالية؛ لو حصل، نرفض بصوت عالٍ ولا ننسخ شيئًا.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.developerLinkFailed)));
    return;
  }
  bool ok = false;
  try {
    final res = await _urlChannel.invokeMethod('openExternalUrl', {
      'url': '$uri',
    });
    ok = res == true;
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) {
    await Clipboard.setData(ClipboardData(text: '$uri'));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.developerLinkCopied)));
  }
}

/// شاشة «عن المطور» (Bottom Sheet).
///
/// واجهة تعريف وتواصل عامة بس: اسم ومعرّف عام وروابط تواصل معلنة
/// ورقم إصدار التطبيق. ما فيهاش أي تشخيص أو بيانات مستخدم، ومدخلها
/// زرار ظاهر في آخر قسم «المزيد» — مش مخفية ولا معتمدة على الإخفاء
/// كحماية.
void showDeveloperSheet(BuildContext context) {
  final theme = Theme.of(context);
  final primary = theme.colorScheme.primary;
  final secondary = theme.colorScheme.secondary;
  final hub = ThalabHubService.instance;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    // تقليل الحركة: ظهور فوري بلا انزلاق.
    sheetAnimationStyle: ThalabMotion.reduced(context)
        ? const AnimationStyle(
            duration: Duration.zero,
            reverseDuration: Duration.zero,
          )
        : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (sheetCtx) => AnimatedBuilder(
      animation: hub,
      builder: (ctx, _) {
        final l10n = AppLocalizations.of(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ExcludeSemantics(
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [primary, secondary]),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: 0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.code_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.developerName,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  button: true,
                  label: l10n.developerCopyHandle(developerHandle),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: developerHandle),
                      );
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(l10n.developerHandleCopied)),
                        );
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Center(
                        widthFactor: 1,
                        child: ExcludeSemantics(
                          child: Text(
                            l10n.developerNickname(developerHandle),
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ExcludeSemantics(
                            child: Icon(
                              Icons.volunteer_activism_rounded,
                              color: primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              l10n.developerDuaTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.developerDuaBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: thalabMuted(ctx),
                          fontSize: 12.5,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: ThalabTheme.onAccent,
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Haptics.lightImpact();
                          hub.incrementDua();
                        },
                        icon: const Icon(Icons.favorite_rounded, size: 18),
                        label: Text(
                          l10n.developerDuaButton(hub.sadaqahDuaCount),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    l10n.developerContactTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _SocialChip(
                        label: l10n.developerWhatsapp,
                        semanticLabel: l10n.developerOpensExternally(
                          l10n.developerWhatsapp,
                        ),
                        icon: Icons.chat_rounded,
                        color: const Color(0xFF25D366),
                        onTap: () => _openDeveloperContact(
                          ctx,
                          DeveloperContact.whatsapp,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _SocialChip(
                        label: l10n.developerFacebook,
                        semanticLabel: l10n.developerOpensExternally(
                          l10n.developerFacebook,
                        ),
                        icon: Icons.facebook_rounded,
                        color: const Color(0xFF1877F2),
                        onTap: () => _openDeveloperContact(
                          ctx,
                          DeveloperContact.facebook,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _SocialChip(
                        label: l10n.developerInstagram,
                        semanticLabel: l10n.developerOpensExternally(
                          l10n.developerInstagram,
                        ),
                        icon: Icons.camera_alt_rounded,
                        color: MoreSunny.ember,
                        onTap: () => _openDeveloperContact(
                          ctx,
                          DeveloperContact.instagram,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _SocialChip(
                        label: l10n.developerTelegram,
                        semanticLabel: l10n.developerOpensExternally(
                          l10n.developerTelegram,
                        ),
                        icon: Icons.send_rounded,
                        color: const Color(0xFF0088CC),
                        onTap: () => _openDeveloperContact(
                          ctx,
                          DeveloperContact.telegram,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () => showThalabLicenses(ctx),
                    icon: const Icon(Icons.description_rounded, size: 18),
                    label: Text(l10n.developerLicenses),
                  ),
                ),
                Center(
                  child: Text(
                    l10n.developerAppVersion(AppInfo.display),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: thalabMuted(ctx),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SocialChip extends StatelessWidget {
  final String label;
  final String semanticLabel;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _SocialChip({
    required this.label,
    required this.semanticLabel,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 24),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
