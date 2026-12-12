// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../core/update_checker.dart';

/// شريط صغير بيتعرض بس لما يكون فيه نسخة أحدث، وبيقدر المستخدم يخفيه
/// للنسخة دي. مفيش فحص متكرر ولا إشعارات.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({
    super.key,
    required this.version,
    required this.onDismiss,
  });

  final String version;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final muted = thalabMuted(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.system_update_rounded,
              size: 20, color: Color(0xFFE86A17)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'نسخة $version متاحة',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800),
                ),
                Text(
                  'التحديث بينزّل من صفحة الإصدارات.',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'انسخ رابط التحميل',
            icon: const Icon(Icons.link_rounded, size: 20),
            onPressed: () async {
              await Clipboard.setData(
                  const ClipboardData(text: UpdateChecker.releasesUrl));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('اتنسخ رابط صفحة الإصدارات')),
              );
            },
          ),
          IconButton(
            tooltip: 'إخفاء',
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
