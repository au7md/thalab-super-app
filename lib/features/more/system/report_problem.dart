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

/// «بلّغ عن مشكلة»: المستخدم بيكتب ملاحظة، والتطبيق بيجهّز رسالة فيها
/// الملاحظة + إصدار التطبيق + سجل الأخطاء، وبيفتحها في مشاركة النظام.
/// **مفيش أي إرسال تلقائي** — المستخدم هو اللي بيختار يبعتها فين.
Future<void> showReportProblemSheet(BuildContext context) async {
  // بناخد كل حاجة من الـcontext قبل أي await.
  final platform = defaultTargetPlatform.name;
  final locale = Localizations.localeOf(context).toString();
  final controller = TextEditingController();

  final send = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) {
      final inset = MediaQuery.of(ctx).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('بلّغ عن مشكلة',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'اكتب اللي حصل. الرسالة هتتفتح في مشاركة الموبايل ومعاها سجل الأخطاء — مفيش حاجة بتتبعت لوحدها.',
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
                hintText:
                    'مثال: لما بفتح المصحف وبضغط على السورة التطبيق بيقفل',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: ThalabTheme.foxOrange),
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text('تجهيز الرسالة'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  final note = controller.text.trim();
  controller.dispose();
  if (send != true) return;

  final log = await ErrorLog.instance.exportText();
  final body = StringBuffer()
    ..writeln('بلاغ عن مشكلة في تطبيق الثعلب')
    ..writeln('')
    ..writeln('الوصف:')
    ..writeln(note.isEmpty ? '(بدون وصف)' : note)
    ..writeln('')
    ..writeln('بيانات الجهاز:')
    ..writeln('إصدار التطبيق: ${AppInfo.display}')
    ..writeln('النظام: $platform')
    ..writeln('اللغة: $locale')
    ..writeln('')
    ..writeln(log);

  await Share.share(body.toString(), subject: 'بلاغ عن مشكلة — الثعلب');
}
