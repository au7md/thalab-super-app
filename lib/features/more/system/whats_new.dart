// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_info.dart';
import '../../../core/release_notes.dart';
import '../../../core/theme.dart';

const String _kLastSeenVersion = 'last_seen_version';

/// يعرض «الجديد في النسخة» مرة واحدة بعد كل تحديث، ويحفظ الإصدار
/// اللي المستخدم شافه. أول تشغيل على الإطلاق مابيعرضش حاجة.
Future<void> maybeShowWhatsNew(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final lastSeen = prefs.getString(_kLastSeenVersion);

  if (!isNewVersion(lastSeen)) {
    await prefs.setString(_kLastSeenVersion, AppInfo.version);
    return;
  }

  final notes = releaseNotesFor(AppInfo.version);
  await prefs.setString(_kLastSeenVersion, AppInfo.version);
  if (notes == null || notes.isEmpty) return;
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded,
              color: ThalabTheme.foxOrange, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'الجديد في ${AppInfo.version}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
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
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ThalabTheme.foxOrange),
          onPressed: () => Navigator.pop(ctx),
          child: const Text('تمام'),
        ),
      ],
    ),
  );
}
