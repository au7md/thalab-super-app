// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_info.dart';
import '../../../core/motion.dart';
import '../../../core/release_notes.dart';
import '../../../core/theme.dart';
import '../../../l10n/app_localizations.dart';

const String _kLastSeenVersion = 'last_seen_version';

/// يعرض «الجديد في النسخة» مرة واحدة بعد كل ترقية، ويحفظ الإصدار
/// اللي المستخدم شافه. أول تشغيل على الإطلاق مابيعرضش حاجة، والرجوع
/// لإصدار أقدم أو إصدار بلا نصوص مسجلة مابيعرضش حاجة برضه — الصمت
/// الصادق بدل ادعاء جديد غير موجود.
///
/// «شوهد» يتسجل بعد إغلاق الحوار فعلًا، لا قبله: لو الشاشة اتقفلت
/// قبل العرض ما يضيعش الحوار للأبد، ولو التطبيق اتقفل والحوار مفتوح
/// يظهر تاني مرة جاية (أهون من فقدانه).
Future<void> maybeShowWhatsNew(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final lastSeen = prefs.getString(_kLastSeenVersion);
  if (!context.mounted) return;

  final languageCode = Localizations.localeOf(context).languageCode;
  final notes = releaseNotesFor(AppInfo.version, languageCode: languageCode);
  final decision = whatsNewDecision(
    lastSeen: lastSeen,
    current: AppInfo.version,
    notes: notes,
  );

  if (decision != WhatsNewDecision.show) {
    // نسجّل الإصدار الجاري في كل الحالات الصامتة حتى لا نعيد الحساب
    // كل فتحة، وحتى تظهر نصوص الترقية القادمة مرة واحدة بدورها.
    await prefs.setString(_kLastSeenVersion, AppInfo.version);
    return;
  }

  final l10n = AppLocalizations.of(context);
  final reduced = ThalabMotion.reduced(context);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.updateDismiss,
    // تقليل الحركة: ظهور فوري بلا تلاشي/تكبير.
    transitionDuration:
        reduced ? Duration.zero : const Duration(milliseconds: 220),
    transitionBuilder: (ctx, animation, _, child) =>
        reduced ? child : FadeTransition(opacity: animation, child: child),
    pageBuilder: (ctx, _, __) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded,
              color: ThalabTheme.foxOrange, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.whatsNewTitle(AppInfo.version),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
      // قابل للتمرير: خط كبير أو نصوص كتير ما تكسرش الحوار.
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in notes!)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // النقطة زينة بصرية؛ قارئ الشاشة يسمع النص فقط.
                    const ExcludeSemantics(child: Text('•  ')),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(fontSize: 13.5, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ThalabTheme.foxOrange),
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.whatsNewOk),
        ),
      ],
    ),
  );
  await prefs.setString(_kLastSeenVersion, AppInfo.version);
}
