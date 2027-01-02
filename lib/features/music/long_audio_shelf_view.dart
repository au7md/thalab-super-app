// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/fox_mascot.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'long_audio_shelf.dart';
import 'music_models.dart';

/// عرض «رفّ الصوتيات الطويلة» (Mu2): عناصر بموضع استئناف وشريط
/// تقدّم وسرعة خاصة وعلامات استماع كفصول، واقتراح مقاطع طويلة
/// من المكتبة للإضافة. البيانات والفعل من المتحكم حتى يُختبر
/// العرض وحده بلغتين — كعرض «محطة مكتبتي».
class LongAudioShelfView extends StatefulWidget {
  final List<LongShelfItem> shelf;
  final List<ThalabAudioTrack> tracks;
  final String Function(ThalabAudioTrack) titleOf;
  final String query;
  final double bottomPadding;

  /// مفتاح العنصر الجاري تشغيله الآن، أو null — لزر «علامة هنا».
  final String? playingKey;

  final Future<bool> Function(LongShelfItem item, {int? fromSeconds})
  onPlayItem;
  final Future<bool> Function(ThalabAudioTrack track) onAddTrack;
  final Future<void> Function(String key) onRemoveItem;
  final Future<void> Function(LongShelfItem item, double speed) onSetSpeed;
  final Future<LongShelfBookmark?> Function(LongShelfItem item, String note)
  onBookmarkHere;
  final Future<void> Function(LongShelfItem item, int positionSeconds)
  onDeleteBookmark;

  const LongAudioShelfView({
    super.key,
    required this.shelf,
    required this.tracks,
    required this.titleOf,
    required this.onPlayItem,
    required this.onAddTrack,
    required this.onRemoveItem,
    required this.onSetSpeed,
    required this.onBookmarkHere,
    required this.onDeleteBookmark,
    this.query = '',
    this.bottomPadding = 24,
    this.playingKey,
  });

  @override
  State<LongAudioShelfView> createState() => _LongAudioShelfViewState();
}

class _LongAudioShelfViewState extends State<LongAudioShelfView> {
  String? _expandedKey;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _play(LongShelfItem item, {int? fromSeconds}) async {
    final l10n = AppLocalizations.of(context);
    final ok = await widget.onPlayItem(item, fromSeconds: fromSeconds);
    if (!ok) _snack(l10n.musicShelfNotFound);
  }

  Future<void> _askBookmark(LongShelfItem item) async {
    final l10n = AppLocalizations.of(context);
    if (widget.playingKey != item.key) {
      _snack(l10n.musicShelfBookmarkNeedsPlaying);
      return;
    }
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.musicShelfBookmarkAdd),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n.musicShelfBookmarkNoteHint,
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    final bookmark = await widget.onBookmarkHere(item, note);
    if (!mounted) return;
    _snack(
      bookmark == null
          ? l10n.musicShelfBookmarkNeedsPlaying
          : l10n.musicShelfBookmarkSaved(
              fmtClockSeconds(bookmark.positionSeconds),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = normalizeArabic(widget.query.trim());
    final items = sortedLongShelf(widget.shelf)
        .where((item) => q.isEmpty || normalizeArabic(item.title).contains(q))
        .toList();
    final candidates =
        longShelfCandidates(
              widget.tracks,
              widget.shelf,
              titleOf: widget.titleOf,
            )
            .where(
              (track) =>
                  q.isEmpty ||
                  trackMatchesQuery(track, widget.titleOf(track), q),
            )
            .take(10)
            .toList();

    if (items.isEmpty && candidates.isEmpty) {
      return FoxEmptyState(
        mood: FoxMood.listening,
        title: l10n.musicShelfEmptyTitle,
        subtitle: l10n.musicShelfEmptySub,
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(18, 8, 18, widget.bottomPadding),
      children: [
        for (final item in items) _itemCard(l10n, item),
        if (candidates.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            l10n.musicShelfCandidates,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          for (final track in candidates)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.headphones_rounded,
                color: ThalabPalette.accent(context),
              ),
              title: Text(
                widget.titleOf(track),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(fmtClockSeconds(track.durationSeconds)),
              trailing: IconButton(
                tooltip: l10n.musicShelfAdd,
                icon: Icon(
                  Icons.add_circle_outline_rounded,
                  color: ThalabPalette.accent(context),
                ),
                onPressed: () async {
                  final ok = await widget.onAddTrack(track);
                  if (ok) {
                    _snack(l10n.musicShelfAdded(widget.titleOf(track)));
                  }
                },
              ),
            ),
        ],
        const SizedBox(height: 18),
        Text(
          l10n.musicShelfHonestyNote,
          style: TextStyle(
            fontSize: 12,
            color: ThalabPalette.muted(context),
            height: 1.6,
          ),
        ),
      ],
    );
  }

  Widget _itemCard(AppLocalizations l10n, LongShelfItem item) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolved = resolveLongShelfTrack(
      item,
      widget.tracks,
      titleOf: widget.titleOf,
    );
    final expanded = _expandedKey == item.key;
    final playing = widget.playingKey == item.key;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? ThalabPalette.nightCard : ThalabPalette.cardLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: playing
              ? ThalabPalette.accent(context).withValues(alpha: 0.6)
              : (isDark ? ThalabPalette.borderDark : ThalabPalette.borderLight),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.finished
                          ? l10n.musicShelfFinished
                          : item.started
                          ? '${l10n.musicShelfResume(fmtClockSeconds(item.positionSeconds))}'
                                ' • ${l10n.musicShelfRemaining(fmtClockSeconds(item.remainingSeconds))}'
                          : fmtClockSeconds(item.durationSeconds),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.musicShelfRemove,
                icon: Icon(
                  Icons.bookmark_remove_outlined,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accentReadable(context),
                  ),
                ),
                onPressed: () async {
                  // الإزالة تفقد موضع الاستئناف والسرعة والعلامات
                  // والملاحظات المرتبطة، لا الملف: تأكيد بعنوانه
                  // أولًا بدل ضغطة واحدة بلا تراجع.
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: Text(l10n.musicShelfRemove),
                      content: Text(item.title),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: Text(l10n.commonCancel),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: Text(l10n.commonDelete),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || !mounted) return;
                  await widget.onRemoveItem(item.key);
                  _snack(l10n.musicShelfRemoved(item.title));
                },
              ),
            ],
          ),
          if (item.started && !item.finished) ...[
            const SizedBox(height: 10),
            Semantics(
              label: l10n.musicShelfResume(
                fmtClockSeconds(item.positionSeconds),
              ),
              child: LinearProgressIndicator(
                value: item.progress,
                color: ThalabPalette.accent(context),
                backgroundColor: ThalabPalette.accent(context)
                    .withValues(alpha: 0.15),
              ),
            ),
          ],
          if (resolved == null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 16,
                  color: ThalabPalette.goldDeep,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.musicShelfNotFound,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ThalabPalette.goldDeep,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                ),
                onPressed: resolved == null
                    ? null
                    : () => _play(item, fromSeconds: item.finished ? 0 : null),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  item.finished
                      ? l10n.musicShelfRestart
                      : item.started
                      ? l10n.musicShelfResume(
                          fmtClockSeconds(item.positionSeconds),
                        )
                      : l10n.musicShelfStart,
                ),
              ),
              if (item.started && !item.finished)
                OutlinedButton(
                  onPressed: resolved == null
                      ? null
                      : () => _play(item, fromSeconds: 0),
                  child: Text(l10n.musicShelfRestart),
                ),
              OutlinedButton.icon(
                onPressed: () => _askBookmark(item),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(l10n.musicShelfBookmarkAdd),
              ),
              TextButton.icon(
                onPressed: () =>
                    setState(() => _expandedKey = expanded ? null : item.key),
                icon: Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                label: Text(
                  '${l10n.musicShelfBookmarks} (${item.bookmarks.length})',
                ),
              ),
            ],
          ),
          if (expanded) ...[
            const SizedBox(height: 12),
            Text(
              l10n.musicShelfSpeed,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final speed in longShelfSpeeds)
                  ChoiceChip(
                    label: Text('$speed×'),
                    selected: item.speed == speed,
                    onSelected: (_) => widget.onSetSpeed(item, speed),
                  ),
              ],
            ),
            if (item.bookmarks.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final bookmark in item.bookmarks)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.bookmark_rounded,
                    color: ThalabPalette.accent(context),
                  ),
                  title: Text(
                    bookmark.note.isEmpty
                        ? l10n.musicShelfBookmarkAt(
                            fmtClockSeconds(bookmark.positionSeconds),
                          )
                        : bookmark.note,
                  ),
                  subtitle: Text(fmtClockSeconds(bookmark.positionSeconds)),
                  trailing: IconButton(
                    tooltip: l10n.musicShelfBookmarkDelete(
                      fmtClockSeconds(bookmark.positionSeconds),
                    ),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accentReadable(context),
                      ),
                    ),
                    onPressed: () async {
                      // العلامة قد تحمل ملاحظة المستخدم: حذفها
                      // بضغطة واحدة بلا تراجع كان يفقدها فورًا.
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (dCtx) => AlertDialog(
                          title: Text(
                            l10n.musicShelfBookmarkDelete(
                              fmtClockSeconds(bookmark.positionSeconds),
                            ),
                          ),
                          content: bookmark.note.isEmpty
                              ? null
                              : Text(bookmark.note),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dCtx, false),
                              child: Text(l10n.commonCancel),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(dCtx, true),
                              child: Text(l10n.commonDelete),
                            ),
                          ],
                        ),
                      );
                      if (ok != true || !mounted) return;
                      widget.onDeleteBookmark(item, bookmark.positionSeconds);
                    },
                  ),
                  onTap: resolved == null
                      ? null
                      : () =>
                            _play(item, fromSeconds: bookmark.positionSeconds),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
