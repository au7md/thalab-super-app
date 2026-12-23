// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_info.dart';
import '../../../core/motion.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../core/update_checker.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/design/thalab_design.dart';

/// شريط حالة التحديث بكل حالاته الصادقة: بيفحص / نسخة أحدث متاحة /
/// إنت على أحدث نسخة / الفحص فشل / الفحص التلقائي مقفول.
///
/// في «المزيد» يظهر فقط عند [UpdateCheckState.available] (فحص هادي
/// بلا إزعاج)؛ باقي الحالات تظهر حيث طلب المستخدم الفحص بنفسه
/// (الإعدادات). الإخفاء لنسخة بعينها، ومفيش إشعارات.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({
    super.key,
    required this.version,
    required this.onDismiss,
  }) : state = UpdateCheckState.available,
       onRetry = null;

  const UpdateBanner.status({
    super.key,
    required this.state,
    this.version,
    this.onDismiss,
    this.onRetry,
  });

  final UpdateCheckState state;

  /// رقم النسخة الأحدث عند التوفر.
  final String? version;
  final VoidCallback? onDismiss;

  /// إعادة الفحص اليدوي عند الفشل.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final muted = thalabMuted(context);
    final reduced = ThalabMotion.reduced(context);

    final (Widget leading, String title, String? sub) = switch (state) {
      UpdateCheckState.checking => (
        // تقليل الحركة: أيقونة ثابتة بدل مؤشر دوّار.
        reduced
            ? const Icon(Icons.hourglass_top_rounded, size: 20)
            : const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
        l10n.updateChecking,
        null,
      ),
      UpdateCheckState.available => (
        Icon(
          Icons.system_update_rounded,
          size: 20,
          color: ThalabPalette.accent(context),
        ),
        l10n.updateAvailableTitle(version ?? ''),
        l10n.updateAvailableSub,
      ),
      UpdateCheckState.upToDate => (
        const Icon(
          Icons.check_circle_rounded,
          size: 20,
          color: MoreSunny.sageDeep,
        ),
        l10n.updateUpToDate(AppInfo.version),
        null,
      ),
      UpdateCheckState.error => (
        const Icon(Icons.cloud_off_rounded, size: 20),
        l10n.updateError,
        null,
      ),
      UpdateCheckState.disabled => (
        const Icon(Icons.notifications_off_rounded, size: 20),
        l10n.updateDisabled,
        null,
      ),
    };

    return Semantics(
      // قارئ الشاشة يسمع تغيّر الحالة (فحص ← نتيجة) دون نقل التركيز.
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: ThalabTheme.foxOrange.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (sub != null)
                    Text(sub, style: TextStyle(fontSize: 11, color: muted)),
                ],
              ),
            ),
            if (state == UpdateCheckState.error && onRetry != null)
              TextButton(onPressed: onRetry, child: Text(l10n.updateRetry)),
            if (state == UpdateCheckState.available)
              IconButton(
                tooltip: l10n.updateCopyLink,
                icon: const Icon(Icons.link_rounded, size: 20),
                onPressed: () async {
                  await Clipboard.setData(
                    const ClipboardData(text: UpdateChecker.releasesUrl),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.updateLinkCopied)),
                  );
                },
              ),
            if (onDismiss != null && state != UpdateCheckState.checking)
              IconButton(
                tooltip: l10n.updateDismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onDismiss,
              ),
          ],
        ),
      ),
    );
  }
}
