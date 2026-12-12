// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/ui_kit.dart';
import 'licenses_screen.dart';

const MethodChannel _urlChannel = MethodChannel(
  'com.au7md.thalab_app/audio_studio',
);

/// يفتح رابطاً خارجياً؛ لو تعذّر (لا يوجد تطبيق) ينسخه للحافظة ويخبر المستخدم.
Future<void> openExternalLink(BuildContext context, String url) async {
  bool ok = false;
  try {
    final res = await _urlChannel.invokeMethod('openExternalUrl', {'url': url});
    ok = res == true;
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('تعذر فتح الرابط، تم نسخه للحافظة')),
      );
  }
}

/// شاشة «عن المطور» (Bottom Sheet).
void showDeveloperSheet(BuildContext context) {
  final theme = Theme.of(context);
  final primary = theme.colorScheme.primary;
  final secondary = theme.colorScheme.secondary;
  final hub = ThalabHubService.instance;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (sheetCtx) => AnimatedBuilder(
      animation: hub,
      builder: (ctx, _) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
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
                const SizedBox(height: 12),
                const Text(
                  'أحمد محمد أحمد',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(const ClipboardData(text: '@au7md'));
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(content: Text('تم نسخ المعرّف')),
                      );
                  },
                  child: Text(
                    'أحمد تعلب  •  @au7md',
                    style: TextStyle(
                      color: primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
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
                          Icon(
                            Icons.volunteer_activism_rounded,
                            color: primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'صدقة جارية ودعوة بظهر الغيب',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'اللهم اغفر لي ولوالديّ وللمسلمين أجمعين، واجعل هذا العمل خالصاً لوجهك الكريم ونافعاً لكل من يستخدمه.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: 12.5,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: ThalabTheme.onAccent,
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
                          'آمين • دعوة صادقة (${hub.sadaqahDuaCount})',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'التواصل المباشر مع المطور:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _SocialChip(
                      label: 'واتساب',
                      icon: Icons.chat_rounded,
                      color: const Color(0xFF25D366),
                      onTap: () => openExternalLink(
                        context,
                        'https://wa.me/201124539443',
                      ),
                    ),
                    _SocialChip(
                      label: 'فيسبوك',
                      icon: Icons.facebook_rounded,
                      color: const Color(0xFF1877F2),
                      onTap: () => openExternalLink(
                        context,
                        'https://www.facebook.com/au7md',
                      ),
                    ),
                    _SocialChip(
                      label: 'انستقرام',
                      icon: Icons.camera_alt_rounded,
                      color: const Color(0xFFE4405F),
                      onTap: () => openExternalLink(
                        context,
                        'https://www.instagram.com/au7md',
                      ),
                    ),
                    _SocialChip(
                      label: 'تليجرام',
                      icon: Icons.send_rounded,
                      color: const Color(0xFF0088CC),
                      onTap: () =>
                          openExternalLink(context, 'https://t.me/au7md'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(
                  child: TextButton.icon(
                    onPressed: () => showThalabLicenses(ctx),
                    icon: const Icon(Icons.description_rounded, size: 18),
                    label: const Text('التراخيص والإسناد'),
                  ),
                ),
                Center(
                  child: Text(
                    'إصدار التطبيق ${AppInfo.display}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: thalabMuted(context),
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
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _SocialChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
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
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
