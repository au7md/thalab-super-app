import 'dart:io' show Platform;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/error_log.dart';
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'gallery_trash.dart';
import 'media_events.dart';

/// شاشة سلة محذوفات المعرض: ما نقله الثعلب لسلة نظام أندرويد، مع
/// استعادة وحذف نهائي صريح ونسيان سجل. كل عملية تعلن نتيجتها بصدق
/// (نجاح كامل/جزئي/لا شيء) اعتمادًا على المعرّفات التي يعيدها النظام،
/// والسجلات لا تُزال إلا لما نجح فعلًا.
class GalleryTrashScreen extends StatefulWidget {
  const GalleryTrashScreen({super.key});

  @override
  State<GalleryTrashScreen> createState() => _GalleryTrashScreenState();
}

class _GalleryTrashScreenState extends State<GalleryTrashScreen> {
  static const GalleryTrashStore _store = GalleryTrashStore();

  List<TrashRecord> _records = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // GAL-15: حسم أي سجل معلّق نجا من انقطاع قبل العرض — حيّ غير
    // منقول يُنظَّف، ومنقول/مجهول يُؤكَّد، فلا فقد ولا تكرار.
    // فشل حفظ الحسم لا يعلّق الشاشة في التحميل: تُعرض السجلات
    // كما هي ويُعاد الحسم عند الفتح التالي.
    List<TrashRecord> records;
    try {
      records = await _store.recoverPending(
        isTrashedLookup: (id) async {
          final asset = await AssetEntity.fromId(id);
          return asset?.isTrashed;
        },
      );
    } catch (e) {
      debugPrint('gallery trash recover: $e');
      records = await _store.load();
    }
    if (!mounted) return;
    setState(() {
      _records = records;
      _loading = false;
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _restore(List<TrashRecord> targets) async {
    if (_busy || targets.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      List<String> restored = const [];
      if (Platform.isAndroid) {
        restored = await PhotoManager.editor.android.restoreFromTrash(
          targets.map((r) => r.toAsset()).toList(),
        );
      }
      final outcome = bulkOutcome(targets.map((r) => r.id).toList(), restored);
      if (outcome.done > 0) {
        _records = await _store.removeIds(outcome.doneIds);
        MediaEvents.bump();
      }
      if (!mounted) return;
      setState(() {});
      _snack(
        outcome.allDone
            ? l10n.galleryRestoredDone(outcome.done)
            : outcome.partial
            ? l10n.galleryRestoredPartial(outcome.done, outcome.remaining)
            : l10n.galleryRestoredNone,
      );
    } catch (e) {
      ErrorLog.instance.record(
        'gallery trash restore failed: $e',
        StackTrace.current,
        kind: 'media',
        where: 'gallery:trash-restore',
        errorType: '${e.runtimeType}',
      );
      _snack(l10n.galleryRestoredNone);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteForever(List<TrashRecord> targets) async {
    if (_busy || targets.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.galleryTrashDeleteConfirmTitle,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(l10n.galleryTrashDeleteConfirmContent(targets.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.galleryTrashDeleteForever,
              style: TextStyle(
                color: thalabDangerOnSurface(
                  isDark: Theme.of(ctx).brightness == Brightness.dark,
                ),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final deleted = await PhotoManager.editor.deleteWithIds(
        targets.map((r) => r.id).toList(),
      );
      final outcome = bulkOutcome(targets.map((r) => r.id).toList(), deleted);
      if (outcome.done > 0) {
        _records = await _store.removeIds(outcome.doneIds);
        // الحذف النهائي وحده ينسى الوسوم والمفضلة والإخفاء والمصغّرات.
        await cleanupDeletedForever(outcome.doneIds);
        MediaEvents.bump();
      }
      if (!mounted) return;
      setState(() {});
      _snack(
        outcome.allDone
            ? l10n.galleryDeletedDone(outcome.done)
            : outcome.partial
            ? l10n.galleryDeletedPartial(outcome.done, outcome.remaining)
            : l10n.galleryDeletedNone,
      );
    } catch (e) {
      ErrorLog.instance.record(
        'gallery trash delete failed: $e',
        StackTrace.current,
        kind: 'media',
        where: 'gallery:trash-delete',
        errorType: '${e.runtimeType}',
      );
      _snack(l10n.galleryDeletedNone);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forget(TrashRecord record) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.galleryTrashForget,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(l10n.galleryTrashForgetHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.galleryTrashForget,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      _records = await _store.removeIds([record.id]);
    } catch (e) {
      ErrorLog.instance.record(
        'gallery trash delete failed: $e',
        StackTrace.current,
        kind: 'media',
        where: 'gallery:trash-delete',
        errorType: '${e.runtimeType}',
      );
      _snack(l10n.galleryDeletedNone);
      return;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      appBar: AppBar(
        title: Text(l10n.galleryTrashTitle),
        actions: [
          if (_records.length > 1) ...[
            IconButton(
              tooltip: l10n.galleryTrashRestoreAll,
              icon: const Icon(Icons.restore_from_trash_rounded),
              onPressed: _busy ? null : () => _restore(_records),
            ),
            IconButton(
              tooltip: l10n.galleryTrashDeleteForever,
              icon: Icon(
                Icons.delete_forever_rounded,
                color: thalabDangerOnSurface(
                  isDark: Theme.of(context).brightness == Brightness.dark,
                ),
              ),
              onPressed: _busy ? null : () => _deleteForever(_records),
            ),
          ],
        ],
      ),
      body: _loading
          ? const ThalabLoading()
          : _records.isEmpty
          ? FoxEmptyState(
              mood: FoxMood.sleepy,
              title: l10n.galleryTrashEmptyTitle,
              subtitle: l10n.galleryTrashEmptySubtitle,
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              itemCount: _records.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    children: [_noteCard(l10n), const SizedBox(height: 12)],
                  );
                }
                final record = _records[i - 1];
                return FadeSlideIn(
                  key: ValueKey(record.id),
                  delay: ThalabMotion.stagger * ((i - 1) % 6),
                  child: _recordTile(l10n, record),
                );
              },
            ),
    );
  }

  Widget _noteCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ThalabPalette.accent(context).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ThalabPalette.accent(context).withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: thalabReadableOnSurface(
              ThalabPalette.accent(context),
              isDark: Theme.of(context).brightness == Brightness.dark,
            ),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.galleryTrashNote,
              style: const TextStyle(fontSize: 12.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recordTile(AppLocalizations l10n, TrashRecord record) {
    final now = DateTime.now();
    final generic = record.isVideo
        ? l10n.galleryTrashItemVideo
        : l10n.galleryTrashItemImage;
    final title = record.title.isEmpty ? generic : record.title;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: ThalabPalette.accent(context)
              .withValues(alpha: 0.14),
          child: Icon(
            record.isVideo ? Icons.videocam_rounded : Icons.photo_rounded,
            color: thalabReadableOnSurface(
              ThalabPalette.accent(context),
              isDark: Theme.of(context).brightness == Brightness.dark,
            ),
          ),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          l10n.galleryTrashDaysLeft(record.estimatedDaysLeft(now)),
          style: TextStyle(color: thalabMuted(context), fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.galleryTrashRestore,
              icon: const Icon(Icons.restore_from_trash_rounded),
              onPressed: _busy ? null : () => _restore([record]),
            ),
            PopupMenuButton<String>(
              tooltip: l10n.galleryViewerMore,
              enabled: !_busy,
              onSelected: (v) {
                if (v == 'delete') _deleteForever([record]);
                if (v == 'forget') _forget(record);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_forever_rounded,
                        size: 20,
                        color: thalabDangerOnSurface(
                          isDark:
                              Theme.of(context).brightness == Brightness.dark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(l10n.galleryTrashDeleteForever),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'forget',
                  child: Row(
                    children: [
                      const Icon(Icons.visibility_off_rounded, size: 20),
                      const SizedBox(width: 10),
                      Text(l10n.galleryTrashForget),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
