// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'developer_link_policy.dart';
import 'licenses_screen.dart';
import 'more_corner_design.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';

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
  } catch (e) {
    ErrorLog.instance.record(
      'tools: open external URL failed',
      StackTrace.current,
      kind: 'tools',
      where: 'tools:open-external-url',
      errorType: '${e.runtimeType}',
    );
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

/// بطاقة تعريف المطوّر (Bottom Sheet) — تفتح من اختصار 🌿 أعلى
/// «المزيد» ومن إعدادات «عن المطوّر» بالبطاقة نفسها لا نسختين.
///
/// تعريف واقعي محدّث بواقع التطبيق الحالي (أقسامه الأربعة، بلا
/// حساب وبلا إعلانات، البيانات على الجهاز) من بيانات app_info
/// القائمة (الإصدار وبريد المطوّر) — لا ادعاءات مخترعة. «صدقة
/// جارية» تبقى بكارتها المستقل في «المزيد»؛ هنا دعاؤها وعدّاد
/// «آمين» نفسه فقط. لا تشخيص ولا بيانات مستخدم.
void showDeveloperSheet(BuildContext context) {
  final theme = Theme.of(context);
  final primary = theme.colorScheme.primary;
  final hub = ThalabHubService.instance;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ThalabPalette.background(context),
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
        final dark = ThalabPalette.isDark(ctx);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.92,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ExcludeSemantics(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.dividerColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // بطاقة الهوية: الثعلب الشفاف (بلا خلفية، كما كل
                  // ثعلب داخل التطبيق) والاسم والمعرّف والتعريف.
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    decoration: moreCornerCardDecoration(
                      ctx,
                      accent: MoreCornerColors.sadaqah,
                      emphasized: true,
                    ),
                    child: Column(
                      children: [
                        ExcludeSemantics(
                          child: Image.asset(
                            foxTransparentAsset,
                            width: 84,
                            height: 84,
                            cacheWidth:
                                (84 * MediaQuery.devicePixelRatioOf(context))
                                    .ceil()
                                    .clamp(1, 512),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.developerAboutTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            fontWeight: ThalabType.heavy,
                            color: moreCornerReadable(
                              ctx,
                              MoreCornerColors.sadaqah,
                            ),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.developerName,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: ThalabPalette.text(ctx),
                            height: 1.35,
                          ),
                        ),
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
                                  SnackBar(
                                    content: Text(l10n.developerHandleCopied),
                                  ),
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
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          l10n.developerAboutBody,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ThalabPalette.muted(ctx),
                            fontSize: ThalabType.body,
                            height: ThalabType.bodyLineHeight,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.developerSectionsTitle,
                          style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            fontWeight: ThalabType.heavy,
                            color: ThalabPalette.text(ctx),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (icon, label) in [
                              (Icons.mosque_rounded, l10n.navRafiq),
                              (Icons.photo_library_rounded, l10n.navGallery),
                              (Icons.headphones_rounded, l10n.navMusic),
                              (Icons.apps_rounded, l10n.navMore),
                            ])
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: MoreCornerColors.sadaqah.withValues(
                                    alpha: dark ? 0.24 : 0.13,
                                  ),
                                  borderRadius: ThalabRadius.pillAll,
                                  border: Border.all(
                                    color: ThalabPalette.border(ctx),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      icon,
                                      size: 16,
                                      color: moreCornerReadable(
                                        ctx,
                                        MoreCornerColors.sadaqah,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: ThalabType.bodySm,
                                        fontWeight: ThalabType.heavy,
                                        color: ThalabPalette.text(ctx),
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // دعاء صدقة جارية وعدّاد آمين نفسه (مصدر واحد).
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: moreCornerCardDecoration(
                      ctx,
                      accent: MoreCornerColors.sadaqah,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.volunteer_activism_rounded,
                                color: moreCornerReadable(
                                  ctx,
                                  MoreCornerColors.sadaqah,
                                ),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                l10n.developerDuaTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  height: 1.45,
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
                            height: 1.6,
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
                        height: 1.4,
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
                  const SizedBox(height: 10),
                  // بريد المطوّر من app_info: نسخ صريح بضغطة،
                  // بلا فتح رابط حر.
                  MoreCornerCard(
                    icon: Icons.mail_outline_rounded,
                    accent: MoreCornerColors.sadaqah,
                    title: l10n.developerEmailLabel,
                    subtitle: AppInfo.developerEmail,
                    onTap: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: AppInfo.developerEmail),
                      );
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(l10n.developerEmailCopied)),
                        );
                    },
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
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
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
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
