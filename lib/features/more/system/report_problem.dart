// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app_info.dart';
import '../../../core/ui_kit.dart';
import '../../../core/error_log.dart';
import '../../../core/theme.dart';
import '../../../l10n/app_localizations.dart';
import 'error_log_screen.dart';

enum _ReportAction { cancel, prepare, viewLog }

/// «بلّغ عن مشكلة»: المستخدم بيكتب ملاحظة، والتطبيق بيجهّز رسالة فيها
/// الملاحظة + إصدار التطبيق + سجل الأخطاء (منقّح، وباختيار المستخدم)،
/// وبيفتحها في مشاركة النظام. **مفيش أي إرسال تلقائي** — المستخدم هو
/// اللي بيختار يبعتها فين، ويقدر يشوف السجل قبل ما يرفقه.
Future<void> showReportProblemSheet(BuildContext context) async {
  // بناخد كل حاجة من الـcontext قبل أي await.
  final l10n = AppLocalizations.of(context);
  final platform = defaultTargetPlatform.name;
  final locale = Localizations.localeOf(context).toString();
  final navigator = Navigator.of(context);
  final controller = TextEditingController();
  final logCount = (await ErrorLog.instance.entries()).length;
  var includeLog = logCount > 0;
  if (!context.mounted) {
    controller.dispose();
    return;
  }

  final action = await showModalBottomSheet<_ReportAction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) {
      final inset = MediaQuery.of(ctx).viewInsets.bottom;
      return StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + inset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.reportTitle,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(
                l10n.reportIntro,
                style: TextStyle(
                    fontSize: 12.5, color: thalabMuted(ctx), height: 1.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 6,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.reportNoteLabel,
                  hintText: l10n.reportNoteHint,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.reportIncludeLog),
                subtitle: Text(
                  logCount > 0
                      ? l10n.reportIncludeLogSub(logCount)
                      : l10n.reportIncludeLogEmpty,
                ),
                value: includeLog,
                onChanged: logCount == 0
                    ? null
                    : (v) => setSheetState(() => includeLog = v),
              ),
              if (logCount > 0)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(ctx, _ReportAction.viewLog),
                    icon: const Icon(Icons.bug_report_rounded, size: 18),
                    label: Text(l10n.reportViewLog),
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, _ReportAction.cancel),
                      child: Text(l10n.commonCancel),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: ThalabTheme.foxOrange),
                      onPressed: () =>
                          Navigator.pop(ctx, _ReportAction.prepare),
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      label: Text(l10n.reportPrepare),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  final note = controller.text.trim();
  controller.dispose();

  if (action == _ReportAction.viewLog) {
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => const ErrorLogScreen()),
    );
    return;
  }
  if (action != _ReportAction.prepare) return;

  final body = StringBuffer()
    ..writeln(l10n.reportBodyTitle)
    ..writeln('')
    ..writeln(l10n.reportDescriptionLabel)
    ..writeln(note.isEmpty ? l10n.reportNoDescription : note)
    ..writeln('')
    ..writeln(l10n.reportDeviceLabel)
    ..writeln(l10n.reportAppVersion(AppInfo.display))
    ..writeln(l10n.reportPlatform(platform))
    ..writeln(l10n.reportLocale(locale))
    ..writeln('');
  if (includeLog) {
    body.writeln(await ErrorLog.instance.exportText(
      title: l10n.errorLogExportTitle,
      emptyText: l10n.errorLogExportEmpty,
    ));
  } else {
    body.writeln(l10n.reportLogNotIncluded);
  }

  await Share.share(body.toString(), subject: l10n.reportSubject);
}
