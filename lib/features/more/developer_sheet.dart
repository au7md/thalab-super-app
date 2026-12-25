// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';
import 'developer_link_policy.dart';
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

/// بطاقة تعريف المطوّر (Bottom Sheet) — تفتح من بطاقة
/// «عن المطوّر» الخضراء أسفل «المزيد» ومن الإعدادات
/// بالبطاقة نفسها لا نسختين، وبهوية خضراء وثعلب يلوّح.
///
/// تعريف واقعي محدّث بواقع التطبيق الحالي (أقسامه الأربعة، بلا
/// حساب وبلا إعلانات، البيانات على الجهاز، بالعربية والإنجليزية)
/// من بيانات app_info القائمة (الإصدار وبريد المطوّر) — لا ادعاءات
/// مخترعة. هنا دعاء «صدقة جارية» فقط بلا عدّاد، والتراخيص مكانها
/// الإعدادات والمصادر لا هذا الكارت. لا تشخيص ولا بيانات مستخدم.
void showDeveloperSheet(BuildContext context) {
  final theme = Theme.of(context);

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
    builder: (ctx) {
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
                    accent: MoreCornerColors.developer,
                    emphasized: true,
                  ),
                  child: Column(
                    children: [
                      ExcludeSemantics(
                        child: Image.asset(
                          'assets/images/onboarding/fox_wave.webp',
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
                            MoreCornerColors.developer,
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
                                    color: moreCornerReadable(
                                      ctx,
                                      MoreCornerColors.developer,
                                    ),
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
                                color: MoreCornerColors.developer.withValues(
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
                                      MoreCornerColors.developer,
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
                // دعاء صدقة جارية فقط، بلا عدّاد آمين.
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: moreCornerCardDecoration(
                    ctx,
                    accent: MoreCornerColors.developer,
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
                                MoreCornerColors.developer,
                              ),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              l10n.developerDuaTitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: ThalabType.bold,
                                fontSize: ThalabType.bodyLg,
                                color: ThalabPalette.text(ctx),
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
                          color: ThalabPalette.muted(ctx),
                          fontSize: ThalabType.body,
                          height: ThalabType.bodyLineHeight,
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
                    style: TextStyle(
                      fontWeight: ThalabType.heavy,
                      fontSize: ThalabType.body,
                      color: ThalabPalette.text(ctx),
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
                        brand: _SocialBrand.whatsapp,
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
                        brand: _SocialBrand.facebook,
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
                        brand: _SocialBrand.instagram,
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
                        brand: _SocialBrand.telegram,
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
                  accent: MoreCornerColors.developer,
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
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    l10n.developerAppVersion(AppInfo.display),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      fontWeight: ThalabType.semibold,
                      color: ThalabPalette.muted(ctx),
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
  );
}

enum _SocialBrand { whatsapp, facebook, instagram, telegram }

class _SocialChip extends StatelessWidget {
  final String label;
  final String semanticLabel;
  final _SocialBrand brand;
  final VoidCallback onTap;

  const _SocialChip({
    required this.label,
    required this.semanticLabel,
    required this.brand,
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
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BrandBadge(brand: brand),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      fontWeight: ThalabType.bold,
                      color: ThalabPalette.text(context),
                      height: 1.35,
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

/// شارة البراند الحقيقية: ألوان وشكل كل وسيلة كما يعرفها الناس،
/// مرسومة محليًا بلا حزمة أيقونات جديدة وبلا صور خارجية.
class _BrandBadge extends StatelessWidget {
  final _SocialBrand brand;

  const _BrandBadge({required this.brand});

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    switch (brand) {
      case _SocialBrand.whatsapp:
        return Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            color: Color(0xFF25D366),
            shape: BoxShape.circle,
          ),
          child: const CustomPaint(painter: _WhatsappPainter()),
        );
      case _SocialBrand.facebook:
        return Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            color: Color(0xFF1877F2),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.facebook_rounded,
            color: Colors.white,
            size: 32,
          ),
        );
      case _SocialBrand.instagram:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [
                Color(0xFFFEDA75),
                Color(0xFFFA7E1E),
                Color(0xFFD62976),
                Color(0xFF962FBF),
                Color(0xFF4F5BD5),
              ],
            ),
          ),
          child: const CustomPaint(painter: _InstagramPainter()),
        );
      case _SocialBrand.telegram:
        return Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF37AEE2), Color(0xFF1E96C8)],
            ),
          ),
          child: const CustomPaint(painter: _TelegramPainter()),
        );
    }
  }
}

class _WhatsappPainter extends CustomPainter {
  const _WhatsappPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final center = Offset(size.width * 0.52, size.height * 0.47);
    final radius = size.width * 0.30;
    // فقاعة الكلام وذيلها أسفل اليسار كما في شعار واتساب.
    final bubble = Path()
      ..addArc(Rect.fromCircle(center: center, radius: radius), 2.25, 5.15)
      ..lineTo(size.width * 0.20, size.height * 0.82)
      ..lineTo(size.width * 0.34, size.height * 0.70);
    canvas.drawPath(bubble, stroke);
    // سماعة الهاتف داخل الفقاعة.
    final phone = Path()
      ..moveTo(0.40, 0.34)
      ..quadraticBezierTo(0.38, 0.32, 0.36, 0.36)
      ..quadraticBezierTo(0.33, 0.44, 0.40, 0.53)
      ..quadraticBezierTo(0.47, 0.62, 0.56, 0.65)
      ..quadraticBezierTo(0.60, 0.66, 0.62, 0.63)
      ..lineTo(0.64, 0.59)
      ..quadraticBezierTo(0.65, 0.56, 0.61, 0.54)
      ..lineTo(0.55, 0.51)
      ..quadraticBezierTo(0.52, 0.50, 0.50, 0.52)
      ..lineTo(0.47, 0.55)
      ..quadraticBezierTo(0.43, 0.51, 0.41, 0.46)
      ..lineTo(0.44, 0.43)
      ..quadraticBezierTo(0.46, 0.41, 0.45, 0.38)
      ..close();
    final scaled = phone.transform(
      Matrix4.diagonal3Values(size.width, size.height, 1).storage,
    );
    canvas.drawPath(scaled, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _InstagramPainter extends CustomPainter {
  const _InstagramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.055;
    final rect = Rect.fromLTWH(
      size.width * 0.24,
      size.height * 0.24,
      size.width * 0.52,
      size.height * 0.52,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.16)),
      stroke,
    );
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width * 0.13,
      stroke,
    );
    canvas.drawCircle(
      Offset(size.width * 0.67, size.height * 0.33),
      size.width * 0.035,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TelegramPainter extends CustomPainter {
  const _TelegramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    double x(double v) => size.width * v;
    double y(double v) => size.height * v;
    // طائرة تليجرام الورقية البيضاء.
    final plane = Path()
      ..moveTo(x(0.20), y(0.48))
      ..lineTo(x(0.82), y(0.24))
      ..quadraticBezierTo(x(0.86), y(0.23), x(0.85), y(0.28))
      ..lineTo(x(0.74), y(0.78))
      ..quadraticBezierTo(x(0.73), y(0.83), x(0.68), y(0.80))
      ..lineTo(x(0.53), y(0.68))
      ..lineTo(x(0.45), y(0.77))
      ..quadraticBezierTo(x(0.42), y(0.80), x(0.42), y(0.74))
      ..lineTo(x(0.43), y(0.60))
      ..lineTo(x(0.70), y(0.37))
      ..lineTo(x(0.35), y(0.58))
      ..quadraticBezierTo(x(0.28), y(0.60), x(0.20), y(0.48))
      ..close();
    canvas.drawPath(plane, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
