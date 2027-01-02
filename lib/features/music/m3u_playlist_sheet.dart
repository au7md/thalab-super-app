import 'dart:async';
import 'dart:io';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../more/vault2/vault2_picker.dart';
import 'm3u_playlist.dart';
import 'music_controller.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';

/// واجهة تصدير/استيراد M3U لقوائم التشغيل. المنطق كله في
/// m3u_playlist.dart؛ هنا الحوارات فقط، وبقاعدة ثابتة: كل نتيجة
/// (مُصدَّر/متخطّى، مطابَق/غير مطابَق/ملتبس/مكرر) تُعرض للمستخدم
/// صراحةً — لا نجاح صامت ولا إسقاط صامت.

/// سقف حجم ملف الاستيراد: قوائم M3U نصية صغيرة بطبيعتها، وملف
/// أكبر من ذلك ليس قائمة على الأرجح فلا نقرأه في الذاكرة.
const int m3uMaxImportBytes = 2 * 1024 * 1024;

/// سقف اللصق (حافظة أو يدوي) بنفس مقدار سقف الملف: بلا سقف كان
/// نص ضخم يدخل الذاكرة وحقل النص كاملًا ويُحلَّل عند كل حرف.
/// ملف ‎≤2MB‎ لا يتجاوز هذا السقف بعد الفكّ بأي ترميز مدعوم
/// (UTF-16: نصف العدد، UTF-8 العربي: أقل، Latin-1: مساوٍ).
const int m3uMaxPasteChars = m3uMaxImportBytes;

/// مهلة تأجيل معاينة العدد بعد آخر تغيير في المحتوى: التحليل
/// مرة واحدة بعد الهدوء، لا عند كل حرف.
const Duration m3uPreviewDebounce = Duration(milliseconds: 300);

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// حوار تصدير قائمة: يُفصح عن العددين وعن أن المسارات مسارات هذا
/// الجهاز، ثم مشاركة كملف ‎.m3u8‎ أو نسخ النص.
Future<void> showM3uExportDialog(
  BuildContext context,
  String playlistName,
) async {
  final l = AppLocalizations.of(context);
  final result = MusicController.instance.exportPlaylistM3u(playlistName);
  final canExport = result.exportedCount > 0;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.musicM3uExportTitle(playlistName)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              canExport
                  ? l.musicM3uExportBody(
                      result.exportedCount,
                      result.skippedCount,
                    )
                  : l.musicM3uExportEmpty,
            ),
            const SizedBox(height: 10),
            Text(
              l.musicM3uPathCaveat,
              style: TextStyle(color: ThalabPalette.muted(ctx), fontSize: 12.5),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l.commonClose),
        ),
        TextButton.icon(
          onPressed: canExport
              ? () async {
                  await Clipboard.setData(ClipboardData(text: result.content));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) _snack(context, l.musicM3uCopied);
                }
              : null,
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(l.musicM3uCopyText),
        ),
        FilledButton.icon(
          onPressed: canExport
              ? () async {
                  Navigator.pop(ctx);
                  File? file;
                  try {
                    final dir = await getTemporaryDirectory();
                    file = File('${dir.path}/${m3uFileNameFor(playlistName)}');
                    await file.writeAsString(result.content, flush: true);
                    await Share.shareXFiles([
                      XFile(file.path, mimeType: 'audio/x-mpegurl'),
                    ], subject: l.musicM3uExportTitle(playlistName));
                  } finally {
                    try {
                      if (file != null && await file.exists()) {
                        await file.delete();
                      }
                    } on FileSystemException {
                      // ملف مؤقت صغير؛ فشل حذفه لا يخفي نتيجة المشاركة.
                    }
                  }
                }
              : null,
          icon: const Icon(Icons.share_rounded, size: 18),
          label: Text(l.musicM3uShareFile),
        ),
      ],
    ),
  );
}

/// حوار استيراد: اختيار ملف عبر نافذة النظام (نفس قناة SAF
/// الموجودة للخزنة — بلا حزمة جديدة وبلا صلاحية تخزين) أو لصق
/// المحتوى، مع معاينة عدد المداخل قبل التنفيذ. يرجع اسم القائمة
/// المنشأة إن اختار المستخدم فتحها من حوار النتيجة، وإلا null.
Future<String?> showM3uImportDialog(BuildContext context) async {
  final outcome =
      await showDialog<
        ({String? playlistName, M3uParseResult parsed, M3uMatchResult match})
      >(context: context, builder: (ctx) => const _M3uImportDialog());
  if (outcome == null || !context.mounted) return null;
  return _showM3uResultDialog(context, outcome);
}

class _M3uImportDialog extends StatefulWidget {
  const _M3uImportDialog();

  @override
  State<_M3uImportDialog> createState() => _M3uImportDialogState();
}

class _M3uImportDialogState extends State<_M3uImportDialog> {
  final _nameCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  String? _error;
  bool _busy = false;

  /// عدد مداخل المعاينة المحسوب آخر مرة — `build` لا يحلّل أبدًا.
  int _previewCount = 0;
  Timer? _previewTimer;

  @override
  void dispose() {
    _previewTimer?.cancel();
    _nameCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  /// تأجيل تحليل المعاينة حتى يهدأ التحرير؛ كل حرف يعيد ضبط
  /// المؤقّت فلا يُحلَّل النص الكبير عند كل ضغطة.
  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer(m3uPreviewDebounce, () {
      if (!mounted) return;
      setState(
        () => _previewCount = parseM3u(_contentCtrl.text).entries.length,
      );
    });
  }

  void _adoptContent(String content, {String? suggestedName}) {
    _previewTimer?.cancel();
    final parsed = parseM3u(content);
    setState(() {
      _contentCtrl.text = content;
      _previewCount = parsed.entries.length;
      _error = null;
      if (_nameCtrl.text.trim().isEmpty) {
        _nameCtrl.text = parsed.playlistName ?? suggestedName ?? '';
      }
    });
  }

  Future<void> _pickFile() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    List<Vault2PickedFile> picked = const [];
    try {
      picked = await Vault2Picker.pick(
        imagesOnly: false,
        multiple: false,
        maxBytes: m3uMaxImportBytes,
      );
      if (picked.isEmpty || !mounted) return; // إلغاء المستخدم: لا رسالة
      final file = picked.first;
      if (file.size > m3uMaxImportBytes) {
        setState(() => _error = l.musicM3uFileTooLarge);
        return;
      }
      final bytes = await File(file.path).readAsBytes();
      if (!mounted) return;
      final baseName = file.name.replaceAll(
        RegExp(r'\.(m3u8?|txt)$', caseSensitive: false),
        '',
      );
      _adoptContent(
        decodeM3uBytes(bytes),
        suggestedName: baseName.trim().isEmpty ? null : baseName.trim(),
      );
    } catch (e) {
      ErrorLog.instance.record(
        'music: playlist file import failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:m3u-pick',
        errorType: '${e.runtimeType}',
      );
      if (mounted) setState(() => _error = l.musicM3uPickFailed);
    } finally {
      try {
        // النسخة المؤقتة في الكاش تُحذف دائمًا بعد القراءة.
        await Vault2Picker.cleanup(picked);
      } finally {
        // فشل التنظيف نفسه لا يحبس الحوار بأزرار معطّلة.
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<void> _pasteClipboard() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final text = data?.text ?? '';
      if (text.trim().isEmpty) {
        setState(() => _error = l.musicM3uClipboardEmpty);
        return;
      }
      if (text.length > m3uMaxPasteChars) {
        // رفض صريح: لا تبنٍّ ولا قصّ صامت لنص فوق السقف.
        setState(() => _error = l.musicM3uPasteTooLarge);
        return;
      }
      _adoptContent(text);
    } catch (e) {
      ErrorLog.instance.record(
        'music: playlist clipboard paste failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:m3u-paste',
        errorType: '${e.runtimeType}',
      );
      if (mounted) setState(() => _error = l.musicM3uPickFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final l = AppLocalizations.of(context);
    _previewTimer?.cancel();
    // حساب واحد عند الضغط: المعاينة قد تكون ما تزال مؤجّلة.
    if (parseM3u(_contentCtrl.text).entries.isEmpty) {
      setState(() => _error = l.musicM3uNoEntries);
      return;
    }
    setState(() => _busy = true);
    try {
      final outcome = await MusicController.instance.importM3uPlaylist(
        desiredName: _nameCtrl.text,
        fallbackName: l.musicM3uDefaultName,
        content: _contentCtrl.text,
      );
      if (mounted) Navigator.pop(context, outcome);
    } catch (e) {
      ErrorLog.instance.record(
        'music: playlist import failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:m3u-import',
        errorType: '${e.runtimeType}',
      );
      if (mounted) setState(() => _error = l.commonErrorTitle);
    } finally {
      // أي فشل يعيد فتح الحوار: إلغاء واستيراد مفعّلان من جديد.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final count = _previewCount;
    return AlertDialog(
      title: Text(l.musicM3uImportTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.musicM3uImportBody,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l.musicM3uImportNameLabel,
                hintText: l.musicPlaylistNameHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentCtrl,
              minLines: 4,
              maxLines: 8,
              // سقف اللصق اليدوي؛ بلا عدّاد ظاهر فلا تغيير شكلي.
              maxLength: m3uMaxPasteChars,
              buildCounter: (
                context, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
                _schedulePreview();
              },
              decoration: InputDecoration(
                labelText: l.musicM3uImportPasteLabel,
                hintText: l.musicM3uImportPasteHint,
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickFile,
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: Text(l.musicM3uPickFile),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pasteClipboard,
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: Text(l.musicM3uPasteClipboard),
                ),
              ],
            ),
            if (count > 0) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  l.musicM3uPreview(count),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accentReadable(context),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _import,
          icon: const Icon(Icons.playlist_add_rounded, size: 18),
          label: Text(l.musicM3uImportAction),
        ),
      ],
    );
  }
}

/// حوار نتيجة الاستيراد: العدّادات كلها وقوائم المواقع غير
/// المطابَقة/الملتبسة (بسقف عرض مع إفصاح عن الباقي) — الاستيراد
/// لا يصمت أبدًا عمّا لم يدخل القائمة.
Future<String?> _showM3uResultDialog(
  BuildContext context,
  ({String? playlistName, M3uParseResult parsed, M3uMatchResult match}) outcome,
) async {
  final l = AppLocalizations.of(context);
  final match = outcome.match;
  final created = outcome.playlistName;

  Widget locationList(String title, List<String> locations) {
    const cap = 100;
    final shown = locations.take(cap).join('\n');
    final rest = locations.length - cap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        SelectableText(
          shown,
          style: TextStyle(color: ThalabPalette.muted(context), fontSize: 12),
        ),
        if (rest > 0) Text(l.musicM3uAndMore(rest)),
      ],
    );
  }

  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.musicM3uResultTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              created != null
                  ? l.musicM3uResultCreated(
                      created,
                      match.matchedCount,
                      match.totalEntries,
                    )
                  : l.musicM3uResultNone(match.totalEntries),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            if (match.unmatchedLocations.isNotEmpty)
              Text(l.musicM3uUnmatchedCount(match.unmatchedLocations.length)),
            if (match.ambiguousLocations.isNotEmpty)
              Text(l.musicM3uAmbiguousCount(match.ambiguousLocations.length)),
            if (match.duplicateCount > 0)
              Text(l.musicM3uDuplicateCount(match.duplicateCount)),
            if (outcome.parsed.truncatedEntries > 0)
              Text(l.musicM3uTruncatedCount(outcome.parsed.truncatedEntries)),
            if (match.unmatchedLocations.isNotEmpty)
              locationList(
                l.musicM3uUnmatchedListTitle,
                match.unmatchedLocations,
              ),
            if (match.ambiguousLocations.isNotEmpty)
              locationList(
                l.musicM3uAmbiguousListTitle,
                match.ambiguousLocations,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.commonClose),
        ),
        if (created != null)
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.queue_music_rounded, size: 18),
            label: Text(l.musicM3uOpenPlaylist),
          ),
      ],
    ),
  );
  return open == true ? created : null;
}
