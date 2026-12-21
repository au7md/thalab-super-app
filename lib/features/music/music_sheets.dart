import 'dart:io';
import 'dart:math' as math;

// material_ui migration is blocked: see the note in lib/main.dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    hide RepeatMode; // <--- تم إضافة hide RepeatMode هنا
import 'package:share_plus/share_plus.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'audio_trimmer_screen.dart';
import 'music_controller.dart';
import 'music_lyrics_eq_sheet.dart';
import 'music_models.dart';
import 'music_stats_view.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';

RoundedRectangleBorder _sheetShape([double r = 28]) => RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(r)),
);

Widget _handle(BuildContext context) => Center(
  child: Container(
    width: 42,
    height: 4,
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? MusicSunny.borderDark
          : MusicSunny.borderLight,
      borderRadius: BorderRadius.circular(4),
    ),
  ),
);

// =====================================================================
// قائمة خيارات المقطع
// =====================================================================
Future<void> showTrackMenu(
  BuildContext context,
  ThalabAudioTrack track, {
  String? inPlaylist,
}) {
  final c = MusicController.instance;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final l10n = AppLocalizations.of(ctx);
      Widget item(
        IconData icon,
        String label,
        VoidCallback onTap, {
        Color? color,
      }) {
        return ListTile(
          dense: true,
          minTileHeight: 48,
          leading: Icon(icon, color: color ?? ThalabPalette.accent(context)),
          title: Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w700, color: color),
          ),
          onTap: () {
            Navigator.pop(ctx);
            onTap();
          },
        );
      }

      final isFav = c.favorites.contains(track.id);
      final colors = audioCoverColors(track.coverSeed);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _handle(ctx),
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: colors),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ExcludeSemantics(
                      child: Center(
                        child: Text(
                          track.coverInitial,
                          style: const TextStyle(
                            color: MusicSunny.ivory,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.titleOf(track),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${track.metadataLine} • ${fmtClockSeconds(track.durationSeconds)}',
                          style: TextStyle(
                            color: MusicSunny.muted(ctx),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 22),
              item(
                Icons.skip_next_rounded,
                l10n.musicPlayNext,
                () => c.playNext(track),
              ),
              item(
                Icons.queue_music_rounded,
                l10n.musicAddToQueueEnd,
                () => c.addToQueue(track),
              ),
              item(
                Icons.playlist_add_rounded,
                AppLocalizations.of(ctx).musicAddToPlaylist,
                () =>
                    showAddToPlaylistSheet(context, <ThalabAudioTrack>[track]),
              ),
              if (inPlaylist != null) ...[
                item(
                  Icons.arrow_upward_rounded,
                  AppLocalizations.of(ctx).musicMoveUpInPlaylist,
                  () => c.moveInPlaylist(inPlaylist, track.id, -1),
                ),
                item(
                  Icons.arrow_downward_rounded,
                  AppLocalizations.of(ctx).musicMoveDownInPlaylist,
                  () => c.moveInPlaylist(inPlaylist, track.id, 1),
                ),
                item(
                  Icons.playlist_remove_rounded,
                  AppLocalizations.of(ctx)
                      .musicRemoveFromNamedPlaylist(inPlaylist),
                  () => c.removeFromPlaylist(inPlaylist, track.id),
                ),
              ],
              item(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                isFav
                    ? l10n.musicRemoveFromFavorites
                    : l10n.musicAddToFavorites,
                () => c.toggleFavorite(track.id),
                color: isFav
                    ? ThalabPalette.readable(context, MusicSunny.ember)
                    : null,
              ),
              item(
                Icons.content_cut_rounded,
                l10n.trimmerTitle,
                () => openTrimmerFor(context, track),
              ),
              item(
                Icons.edit_rounded,
                l10n.musicTrackRename,
                () => showRenameDialog(context, track),
              ),
              item(
                c.hasLyrics(track.id)
                    ? Icons.lyrics_rounded
                    : Icons.lyrics_outlined,
                c.hasLyrics(track.id)
                    ? AppLocalizations.of(ctx).musicLyrics
                    : AppLocalizations.of(ctx).musicLyricsAttach,
                () => showLyricsSheet(context, track),
              ),
              item(
                Icons.equalizer_rounded,
                AppLocalizations.of(ctx).musicEq,
                () => showEqualizerSheet(context),
              ),
              item(
                Icons.share_rounded,
                l10n.commonShare,
                () => Share.shareXFiles([XFile(track.path)]),
              ),
              item(
                Icons.drive_file_move_rounded,
                l10n.musicSaveCopyToRecordings,
                () async {
                  final n = await c.exportToMusicFolder(<ThalabAudioTrack>[
                    track,
                  ]);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          n > 0 ? l10n.musicSavedCheck : l10n.musicSaveFailed,
                        ),
                      ),
                    );
                  }
                },
              ),
              item(
                Icons.info_outline_rounded,
                l10n.musicTrackDetails,
                () => showTrackInfo(context, track),
              ),
              item(
                Icons.delete_outline_rounded,
                l10n.musicDeleteFromDevice,
                () => confirmDeleteTracks(context, <ThalabAudioTrack>[track]),
                color: ThalabPalette.readable(context, MusicSunny.ember),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> openTrimmerFor(
  BuildContext context,
  ThalabAudioTrack track,
) async {
  final c = MusicController.instance;
  await c.pause();
  if (!context.mounted) return;
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute<bool>(
      builder: (_) => AudioTrimmerStudioScreen(
        filePath: track.path,
        initialTitle: c.titleOf(track),
      ),
    ),
  );
  if (saved == true) await c.loadLibrary(silent: true);
}

// =====================================================================
// إعادة التسمية / الحذف / التفاصيل
// =====================================================================
Future<void> showRenameDialog(
  BuildContext context,
  ThalabAudioTrack track,
) async {
  final c = MusicController.instance;
  final ctrl = TextEditingController(text: c.titleOf(track));
  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(AppLocalizations.of(ctx).musicTrackRename),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: ctrl, autofocus: true),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(ctx).musicRenameNote,
            style: TextStyle(color: MusicSunny.muted(ctx), fontSize: 11.5),
          ),
        ],
      ),
      actions: [
        if (c.customTitles.containsKey(track.id))
          TextButton(
            onPressed: () => Navigator.pop(ctx, '\u0000reset'),
            child: Text(AppLocalizations.of(ctx).musicOriginalName),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(AppLocalizations.of(ctx).commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
          ),
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: Text(AppLocalizations.of(ctx).commonSave),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (res == null || res.isEmpty) return;
  if (res == '\u0000reset') {
    await c.resetTitle(track);
  } else {
    await c.renameTrack(track, res);
  }
}

Future<bool> confirmDeleteTracks(
  BuildContext context,
  List<ThalabAudioTrack> list,
) async {
  final c = MusicController.instance;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        list.length == 1
            ? l10n.musicDeleteTrackTitle
            : l10n.musicDeleteTracksTitle(list.length),
      ),
      content: Text(
        list.length == 1
            ? l10n.musicDeleteTrackBody(c.titleOf(list.first))
            : l10n.musicDeleteTracksBody,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  Haptics.mediumImpact();
  final n = await c.deleteTracks(list);
  messenger.showSnackBar(
    SnackBar(
      content: Text(n > 0 ? l10n.musicDeletedCount(n) : l10n.musicDeleteFailed),
    ),
  );
  return n > 0;
}

Future<void> showTrackInfo(BuildContext context, ThalabAudioTrack t) {
  final c = MusicController.instance;
  var size = t.sizeBytes;
  if (size <= 0) {
    try {
      size = File(t.path).lengthSync();
    } catch (e) {
      ErrorLog.instance.record(
        'music: file size probe failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:file-size-probe',
        errorType: '${e.runtimeType}',
      );
    }
  }
  final sizeText = size <= 0
      ? '—'
      : (size >= 1024 * 1024
            ? '${(size / (1024 * 1024)).toStringAsFixed(1)} MB'
            : '${(size / 1024).toStringAsFixed(0)} KB');
  final added = DateTime.fromMillisecondsSinceEpoch(t.dateAdded);
  String two(int v) => v.toString().padLeft(2, '0');
  final plays = c.playCounts[t.id] ?? 0;
  final l10n = AppLocalizations.of(context);
  final rows = <List<String>>[
    [l10n.musicInfoName, c.titleOf(t)],
    // بصدق: لا صف لفنان/ألبوم غير موجود في وسوم الملف.
    if (t.hasArtist) [l10n.musicArtist, t.artist],
    if (t.hasAlbum) [l10n.musicAlbum, t.album],
    [l10n.musicInfoDuration, fmtClockSeconds(t.durationSeconds)],
    [l10n.musicInfoSize, sizeText],
    [l10n.musicInfoFolder, t.folder],
    [
      l10n.musicInfoSource,
      t.sourceType == 'device'
          ? l10n.musicSourceDevice
          : (t.sourceType == 'recording'
                ? l10n.musicSourceRecording
                : l10n.musicSourceVideo),
    ],
    [
      l10n.musicInfoAdded,
      '${added.year}/${two(added.month)}/${two(added.day)}',
    ],
    [l10n.musicStatsTotalPlays, l10n.musicStatsPlayCount(plays)],
    [
      l10n.musicStatsListenedTime,
      formatListenedDuration(l10n, c.listenedSecondsOf(t)),
    ],
    [l10n.musicStatsLastPlayed, formatLastPlayed(l10n, c.lastPlayedMsOf(t))],
    [l10n.musicInfoLocation, t.path],
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(26),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _handle(ctx),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        r[0],
                        style: TextStyle(
                          fontSize: 12,
                          color: MusicSunny.muted(ctx),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        r[1],
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

// =====================================================================
// إضافة لقائمة تشغيل
// =====================================================================
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  List<ThalabAudioTrack> list,
) {
  final c = MusicController.instance;
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(26),
    builder: (ctx) => AnimatedBuilder(
      animation: c,
      builder: (ctx, _) {
        final l = AppLocalizations.of(ctx);
        final names = c.playlists.keys.toList();
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.7,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _handle(ctx),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          list.length == 1
                              ? l.musicAddToPlaylist
                              : l.musicAddManyToPlaylist(list.length),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final name = await _askName(
                            ctx,
                            l.musicPlaylistNew,
                            '',
                            l.musicPlaylistNameHint,
                          );
                          if (name == null || name.isEmpty) return;
                          final ok = await c.createPlaylist(name);
                          if (!ok) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(l.musicPlaylistNameTaken)),
                            );
                            return;
                          }
                          await c.addToPlaylist(name, list.map((t) => t.id));
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(l.musicAddedToPlaylist(name)),
                            ),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        icon: Icon(
                          Icons.add_rounded,
                          color: ThalabPalette.accent(context),
                        ),
                        label: Text(
                          l.musicPlaylistNewShort,
                          style: TextStyle(
                            color: ThalabPalette.accent(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (names.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          l.musicNoPlaylistsYet,
                          style: TextStyle(color: MusicSunny.muted(ctx)),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: names.map((n) {
                          final ids = c.playlists[n] ?? <String>[];
                          final all = list.every((t) => ids.contains(t.id));
                          return ListTile(
                            leading: Icon(
                              all
                                  ? Icons.check_circle_rounded
                                  : Icons.queue_music_rounded,
                              color: ThalabPalette.accent(context),
                            ),
                            title: Text(
                              n,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              tracksCountLocalized(
                                AppLocalizations.of(ctx),
                                ids.length,
                              ),
                            ),
                            onTap: () async {
                              if (list.length == 1 && all) {
                                await c.removeFromPlaylist(n, list.first.id);
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      l.musicRemovedFromPlaylist(n),
                                    ),
                                  ),
                                );
                              } else {
                                await c.addToPlaylist(n, list.map((t) => t.id));
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(l.musicAddedToPlaylist(n)),
                                  ),
                                );
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<String?> _askName(
  BuildContext context,
  String title,
  String initial,
  String hint,
) async {
  final ctrl = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(AppLocalizations.of(ctx).commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
          ),
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: Text(AppLocalizations.of(ctx).commonSave),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

Future<String?> askPlaylistName(BuildContext context, {String initial = ''}) {
  final l = AppLocalizations.of(context);
  return _askName(
    context,
    initial.isEmpty ? l.musicPlaylistNew : l.musicPlaylistRename,
    initial,
    l.musicPlaylistNameHint,
  );
}

// =====================================================================
// مؤقّت النوم
// =====================================================================
Future<void> showSleepSheet(BuildContext context) {
  final c = MusicController.instance;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _handle(ctx),
            Text(
              AppLocalizations.of(ctx).musicSleepTimer,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(ctx).musicSleepTimerNote,
              style: TextStyle(color: MusicSunny.muted(ctx), fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final m in <int>[10, 15, 30, 45, 60, 90])
                  ActionChip(
                    label: Text(
                      AppLocalizations.of(ctx).musicMinutesCount(m),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: () {
                      c.startSleep(m, AppLocalizations.of(ctx).musicSleepTimer);
                      Navigator.pop(ctx);
                    },
                  ),
                ActionChip(
                  avatar: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: Text(
                    AppLocalizations.of(ctx).musicUntilTrackEnd,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onPressed: () {
                    c.startSleepAtTrackEnd();
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
            AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[
                c.sleepLeft,
                c.sleepLabel,
              ]),
              builder: (context, _) {
                if (!c.sleepActive) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextButton.icon(
                    onPressed: () {
                      c.cancelSleep();
                      Navigator.pop(ctx);
                    },
                    icon: Icon(
                      Icons.timer_off_rounded,
                      color: ThalabPalette.readable(context, MusicSunny.ember),
                    ),
                    label: Text(
                      AppLocalizations.of(ctx).musicStopSleepTimer,
                      style: TextStyle(
                        color: ThalabPalette.readable(
                          context,
                          MusicSunny.ember,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// =====================================================================
// وضع الاسترخاء (نوم/قراءة/خلط — بلا وضع تركيز)
// =====================================================================
Future<void> showRelaxSheet(BuildContext context) {
  final c = MusicController.instance;
  Widget preset(
    BuildContext ctx,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    return PressableScale(
      onTap: () {
        onTap();
        Navigator.pop(ctx);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: ThalabPalette.accent(context).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: ThalabPalette.accent(context).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: ThalabPalette.accentIcon(context), size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
                maxLines: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _handle(ctx),
            Row(
              children: [
                Icon(
                  Icons.spa_rounded,
                  color: ThalabPalette.accentIcon(context),
                ),
                SizedBox(width: 8),
                Text(
                  AppLocalizations.of(ctx).musicRelaxTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(ctx).musicRelaxNote,
              style: TextStyle(color: MusicSunny.muted(ctx), fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: preset(
                      ctx,
                      AppLocalizations.of(ctx).musicPresetSleepLabel,
                      Icons.nights_stay_rounded,
                      () => c.startSleep(
                        30,
                        AppLocalizations.of(ctx).musicPresetSleep,
                        autoPlay: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: preset(
                      ctx,
                      AppLocalizations.of(ctx).musicPresetReadingLabel,
                      Icons.menu_book_rounded,
                      () => c.startSleep(
                        45,
                        AppLocalizations.of(ctx).musicPresetReading,
                        autoPlay: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 64,
              child: preset(
                ctx,
                AppLocalizations.of(ctx).musicShuffleContinuous,
                Icons.shuffle_rounded,
                () {
                  c.cancelSleep(silent: true);
                  c.repeat = RepeatMode.all;
                  c.playShuffled(c.tracks);
                },
              ),
            ),
            const SizedBox(height: 6),
            AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[
                c.sleepLeft,
                c.sleepLabel,
              ]),
              builder: (context, _) {
                if (!c.sleepActive) return const SizedBox.shrink();
                return TextButton.icon(
                  onPressed: () {
                    c.cancelSleep();
                    Navigator.pop(ctx);
                  },
                  icon: Icon(
                    Icons.timer_off_rounded,
                    color: ThalabPalette.readable(context, MusicSunny.ember),
                  ),
                  label: Text(
                    AppLocalizations.of(ctx).musicStopSleepTimer,
                    style: TextStyle(
                      color: ThalabPalette.readable(context, MusicSunny.ember),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// =====================================================================
// الطابور
// =====================================================================
Future<void> showQueueSheet(BuildContext context) {
  final c = MusicController.instance;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (ctx) => AnimatedBuilder(
      animation: c,
      builder: (ctx, _) {
        final list = c.queueInPlayOrder;
        final pos = c.currentOrderPos;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.82,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _handle(ctx),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppLocalizations.of(ctx).musicQueueTitle(list.length),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (list.length > 1)
                        TextButton(
                          onPressed: c.clearQueueExceptCurrent,
                          child: Text(
                            AppLocalizations.of(ctx).musicClearRest,
                            style: TextStyle(
                              color: ThalabPalette.readable(
                                context,
                                MusicSunny.ember,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    AppLocalizations.of(ctx).musicQueueHint,
                    style: TextStyle(
                      color: MusicSunny.muted(ctx),
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: list.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(30),
                            child: Text(
                              AppLocalizations.of(ctx).musicQueueEmpty,
                            ),
                          )
                        : ReorderableListView.builder(
                            shrinkWrap: true,
                            buildDefaultDragHandles: false,
                            itemCount: list.length,
                            onReorderItem: c.moveInQueue,
                            itemBuilder: (context, i) {
                              final t = list[i];
                              final isCur = i == pos;
                              return ListTile(
                                key: ValueKey('${t.id}#$i'),
                                dense: true,
                                minTileHeight: 48,
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: audioCoverColors(t.coverSeed),
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: ExcludeSemantics(
                                    child: Center(
                                      child: isCur
                                          ? const Icon(
                                              Icons.graphic_eq_rounded,
                                              color: MusicSunny.ivory,
                                              size: 20,
                                            )
                                          : Text(
                                              t.coverInitial,
                                              style: const TextStyle(
                                                color: MusicSunny.ivory,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  c.titleOf(t),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: isCur
                                        ? MusicSunny.readable(
                                            context,
                                            ThalabPalette.accent(context),
                                          )
                                        : null,
                                  ),
                                ),
                                subtitle: Text(
                                  fmtClockSeconds(t.durationSeconds),
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onTap: () => c.jumpToOrderPos(i),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!isCur)
                                      IconButton(
                                        tooltip: AppLocalizations.of(ctx)
                                            .musicRemoveFromQueue,
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 20,
                                        ),
                                        onPressed: () => c.removeFromQueueAt(i),
                                      ),
                                    ReorderableDragStartListener(
                                      index: i,
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Icon(Icons.drag_handle_rounded),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

// =====================================================================
// المشغّل الكامل
// =====================================================================
Future<void> showFullPlayer(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _FullPlayer(),
  );
}

class _FullPlayer extends StatefulWidget {
  const _FullPlayer();

  @override
  State<_FullPlayer> createState() => _FullPlayerState();
}

class _FullPlayerState extends State<_FullPlayer>
    with SingleTickerProviderStateMixin {
  AppLocalizations get l10n => AppLocalizations.of(context);
  final MusicController c = MusicController.instance;
  late final AnimationController _disc;
  double? _dragMs;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _disc = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    c.playing.addListener(_syncDisc);
    _syncDisc();
  }

  void _syncDisc() {
    if (!mounted) return;
    // تقليل الحركة: القرص لا يدور (مرحلة 5).
    if (c.playing.value && !_reducedMotion) {
      _disc.repeat();
    } else {
      _disc.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = ThalabMotion.reduced(context);
    _syncDisc();
  }

  @override
  void dispose() {
    c.playing.removeListener(_syncDisc);
    _disc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: ThalabPalette.background(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final t = c.current;
          if (t == null) {
            return SizedBox(
              height: 200,
              child: Center(child: Text(l10n.musicNothingPlaying)),
            );
          }
          final isFav = c.favorites.contains(t.id);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
            child: Column(
              children: [
                _handle(context),
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.commonClose,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 32,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            l10n.musicNowPlaying,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            t.folder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ThalabPalette.accent(context),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.trimmerTitle,
                      icon: Icon(
                        Icons.content_cut_rounded,
                        color: ThalabPalette.accent(context),
                      ),
                      onPressed: () {
                        final nav = Navigator.of(context);
                        nav.pop();
                        openTrimmerFor(nav.context, t);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildDisc(dark, t),
                const SizedBox(height: 22),
                Text(
                  c.titleOf(t),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t.metadataLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: MusicSunny.muted(context),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: l10n.musicTabFavorites,
                      icon: Icon(
                        isFav
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFav
                            ? ThalabPalette.readable(context, MusicSunny.ember)
                            : MusicSunny.muted(context),
                      ),
                      onPressed: () => c.toggleFavorite(t.id),
                    ),
                    IconButton(
                      tooltip: l10n.musicAddToPlaylist,
                      icon: Icon(
                        Icons.playlist_add_rounded,
                        color: ThalabPalette.accent(context),
                      ),
                      onPressed: () => showAddToPlaylistSheet(
                        context,
                        <ThalabAudioTrack>[t],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.commonShare,
                      icon: Icon(
                        Icons.share_rounded,
                        color: MusicSunny.muted(context),
                      ),
                      onPressed: () => Share.shareXFiles([XFile(t.path)]),
                    ),
                    IconButton(
                      tooltip: l10n.musicTrackInfoTooltip,
                      icon: Icon(
                        Icons.info_outline_rounded,
                        color: MusicSunny.muted(context),
                      ),
                      onPressed: () => showTrackInfo(context, t),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.of(context).musicLyrics,
                      icon: Icon(
                        c.hasLyrics(t.id)
                            ? Icons.lyrics_rounded
                            : Icons.lyrics_outlined,
                        color: c.hasLyrics(t.id)
                            ? ThalabPalette.accent(context)
                            : MusicSunny.muted(context),
                      ),
                      onPressed: () => showLyricsSheet(context, t),
                    ),
                  ],
                ),
                _buildSeek(),
                const SizedBox(height: 6),
                _buildSleepChip(),
                const SizedBox(height: 8),
                _buildMainTransport(),
                const SizedBox(height: 14),
                _buildSecondaryRow(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDisc(bool dark, ThalabAudioTrack t) {
    // قرص المشغّل يأخذ ألوان غلاف الألبوم المولّد نفسه، وشارة الثعلب ثابتة.
    final colors = audioCoverColors(t.coverSeed);
    return Container(
      width: 220,
      height: 220,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ThalabPalette.accent(context).withValues(alpha: 0.12),
        border: Border.all(
          color: ThalabPalette.accent(context).withValues(alpha: 0.35),
          width: 2,
        ),
      ),
      child: RotationTransition(
        turns: _disc,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            boxShadow: [
              BoxShadow(
                color: colors[0].withValues(alpha: 0.32),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: ThalabPalette.background(context),
                shape: BoxShape.circle,
              ),
              child: AnimatedBuilder(
                animation: _disc,
                builder: (_, child) => Transform.rotate(
                  angle: -_disc.value * 2 * math.pi,
                  child: child,
                ),
                child: const _FoxBadge(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSeek() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[c.position, c.duration]),
        builder: (context, _) {
          final total = c.duration.value.inMilliseconds.toDouble();
          final maxMs = total < 1 ? 1.0 : total;
          final cur = (_dragMs ?? c.position.value.inMilliseconds.toDouble())
              .clamp(0.0, maxMs)
              .toDouble();
          return Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                ),
                child: Slider(
                  value: cur,
                  min: 0,
                  max: maxMs,
                  activeColor: ThalabPalette.accent(context),
                  inactiveColor: ThalabPalette.accent(context)
                      .withValues(alpha: 0.18),
                  onChanged: (v) => setState(() => _dragMs = v),
                  onChangeEnd: (v) {
                    c.seek(Duration(milliseconds: v.round()));
                    setState(() => _dragMs = null);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      fmtClockSeconds((cur / 1000).floor()),
                      style: TextStyle(
                        fontSize: 12,
                        color: MusicSunny.muted(context),
                      ),
                    ),
                    Text(
                      fmtClockSeconds((maxMs / 1000).floor()),
                      style: TextStyle(
                        fontSize: 12,
                        color: MusicSunny.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSleepChip() {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[c.sleepLeft, c.sleepLabel]),
      builder: (context, _) {
        if (!c.sleepActive) return const SizedBox.shrink();
        final txt = c.sleepAtTrackEnd
            ? l10n.musicSleepAtTrackEnd
            : '${c.sleepLabel.value} • ${fmtClockSeconds(c.sleepLeft.value)}';
        return PressableScale(
          semanticLabel: txt,
          onTap: () => showSleepSheet(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: ThalabPalette.accent(context).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bedtime_rounded,
                  size: 18,
                  color: MusicSunny.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  txt,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: MusicSunny.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainTransport() {
    final repeatIcon = c.repeat == RepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: l10n.musicShuffleTooltip,
          icon: Icon(
            Icons.shuffle_rounded,
            color: c.shuffle
                ? ThalabPalette.accent(context)
                : MusicSunny.muted(context),
          ),
          onPressed: c.toggleShuffle,
        ),
        IconButton(
          tooltip: l10n.musicPreviousTrack,
          iconSize: 38,
          icon: const Icon(Icons.skip_previous_rounded),
          onPressed: c.previous,
        ),
        PressableScale(
          semanticLabel: l10n.musicPlayPauseTooltip,
          onTap: () {
            Haptics.selectionClick();
            c.togglePlay();
          },
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              // النشط الفعلي: بني دافئ هادئ ليلًا بظل أسود،
              // وخام فاتحًا كما كان.
              color: ThalabTheme.foxOrange,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.black.withValues(alpha: 0.36)
                      : ThalabTheme.foxOrange.withValues(alpha: 0.38),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: c.loadingSource,
              builder: (context, loading, _) => loading
                  ? SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: ThalabTheme.onAccent,
                      ),
                    )
                  : ValueListenableBuilder<bool>(
                      valueListenable: c.playing,
                      builder: (context, p, _) => Icon(
                        p ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: ThalabTheme.onAccent,
                        size: 42,
                      ),
                    ),
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.musicNextTrack,
          iconSize: 38,
          icon: const Icon(Icons.skip_next_rounded),
          onPressed: () => c.next(),
        ),
        IconButton(
          tooltip: l10n.musicRepeatTooltip,
          icon: Icon(
            repeatIcon,
            color: c.repeat != RepeatMode.off
                ? ThalabPalette.accent(context)
                : MusicSunny.muted(context),
          ),
          onPressed: c.cycleRepeat,
        ),
      ],
    );
  }

  Widget _buildSecondaryRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: l10n.musicBack10,
          iconSize: 28,
          icon: const Icon(Icons.replay_10_rounded),
          onPressed: () => c.seekRelative(-10),
        ),
        PopupMenuButton<double>(
          tooltip: l10n.musicSpeedTooltip,
          onSelected: c.setSpeed,
          itemBuilder: (_) => <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
              .map(
                (s) => PopupMenuItem<double>(
                  value: s,
                  child: Text('${s}x', textDirection: TextDirection.ltr),
                ),
              )
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: c.speed == 1.0
                    ? MusicSunny.borderLight
                    : ThalabPalette.accent(context),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.speed_rounded,
                  size: 18,
                  color: c.speed == 1.0 ? null : ThalabPalette.accent(context),
                ),
                const SizedBox(width: 4),
                Text(
                  '${c.speed}x',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: c.speed == 1.0
                        ? null
                        : ThalabPalette.accent(context),
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.musicSleepTimer,
          icon: Icon(
            Icons.bedtime_rounded,
            color: c.sleepActive
                ? ThalabPalette.accent(context)
                : MusicSunny.muted(context),
          ),
          onPressed: () => showSleepSheet(context),
        ),
        IconButton(
          tooltip: AppLocalizations.of(context).musicEq,
          icon: Icon(
            Icons.equalizer_rounded,
            color: c.eqSettings.enabled
                ? ThalabPalette.accent(context)
                : MusicSunny.muted(context),
          ),
          onPressed: () => showEqualizerSheet(context),
        ),
        IconButton(
          tooltip: l10n.musicQueueTooltip,
          icon: Icon(
            Icons.queue_music_rounded,
            color: ThalabPalette.accent(context),
          ),
          onPressed: () => showQueueSheet(context),
        ),
        IconButton(
          tooltip: l10n.musicForward10,
          iconSize: 28,
          icon: const Icon(Icons.forward_10_rounded),
          onPressed: () => c.seekRelative(10),
        ),
      ],
    );
  }
}

class _FoxBadge extends StatelessWidget {
  const _FoxBadge();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: FoxMascot(size: 56, mood: FoxMood.happy, showBadge: false),
    );
  }
}
