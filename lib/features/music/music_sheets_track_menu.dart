part of 'music_sheets.dart';

/// قائمة المسار: تشغيل، إضافة، معلومات، وحذف.
/// اتقصّت من music_sheets.dart زي ما هي، بلا أي تغيير.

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
                            color: ThalabPalette.ivory,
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
                            color: ThalabPalette.muted(ctx),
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
                    ? ThalabPalette.readable(
                        context,
                        ThalabPalette.accentReadable(context),
                      )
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
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentReadable(context),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
