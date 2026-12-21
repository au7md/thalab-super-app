part of 'music_studio_screen.dart';

/// المجلدات وقوائم التشغيل والرف — اتقصّت من music_studio_screen.dart زي ما هي.
extension _MusicStudioLists on _MusicStudioScreenState {
  Widget _buildFolders(double bottomPad) {
    final groups = _folderGroups();
    final q = normalizeArabic(_query.trim());
    final names =
        groups.keys
            .where((n) => q.isEmpty || normalizeArabic(n).contains(q))
            .toList()
          ..sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));
    if (names.isEmpty) {
      return FoxEmptyState(
        mood: FoxMood.listening,
        title: l10n.musicEmptyFoldersTitle,
        subtitle: l10n.musicEmptyFoldersSub,
      );
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
      itemCount: names.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.05,
      ),
      itemBuilder: (context, idx) {
        final name = names[idx];
        final list = groups[name]!;
        final colors = audioCoverColors(name);
        final secs = list.fold<int>(0, (a, t) => a + t.durationSeconds);
        return FadeSlideIn(
          delay: Duration(milliseconds: 30 + (idx < 8 ? idx : 8) * 40),
          child: PressableScale(
            onTap: () => _refresh(() => _folder = name),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: colors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: colors[0].withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _FolderMosaic(tracks: list),
                      const Spacer(),
                      PressableScale(
                        semanticLabel: l10n.musicPlaylistPlay,
                        onTap: () => c.playList(list, 0),
                        child: Container(
                          width: ThalabTouch.min,
                          height: ThalabTouch.min,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: MusicSunny.ivory.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: MusicSunny.ivory,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MusicSunny.ivory,
                      fontWeight: FontWeight.w900,
                      fontSize: 14.5,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: MusicSunny.ivory.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${tracksCountLocalized(l10n, list.length)}${secs > 0 ? ' • ${fmtTotalLocalized(l10n, secs)}' : ''}',
                      style: const TextStyle(
                        color: MusicSunny.ivory,
                        fontSize: ThalabType.captionLg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeletePlaylist(String name) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.musicPlaylistDeleteTitle),
        content: Text(l.musicPlaylistDeleteBody(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    Haptics.mediumImpact();
    await c.deletePlaylist(name);
  }

  Widget _buildPlaylists(double bottomPad) {
    final l = AppLocalizations.of(context);
    final names = c.playlists.keys.toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
      children: [
        Row(
          children: [
            Expanded(
              child: _SmartCard(
                icon: Icons.history_rounded,
                title: l.musicSmartRecent,
                count: c.recentTracks.length,
                color: MusicSunny.goldDeep,
                onTap: () => _refresh(() => _smart = 'recent'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SmartCard(
                icon: Icons.trending_up_rounded,
                title: l.musicSmartTop,
                count: c.topTracks.length,
                color: ThalabPalette.readable(context, MusicSunny.ember),
                onTap: () => _refresh(() => _smart = 'top'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _SmartCard(
          icon: Icons.new_releases_rounded,
          title: l.musicSmartAdded,
          count: c.recentlyAddedTracks.length,
          color: MusicSunny.sageDeep,
          onTap: () => _refresh(() => _smart = 'added'),
        ),
        // مكتبة الموسيقى: الإحصاء والمحطة والرف الطويل مجموعة واحدة.
        _buildCornerSectionHeader(
          Icons.library_music_rounded,
          l.musicLibraryTitle,
        ),
        _buildStatsEntry(),
        const SizedBox(height: 10),
        _buildRadioEntry(),
        const SizedBox(height: 10),
        _buildShelfEntry(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  side: BorderSide(color: ThalabPalette.accent(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  final n = await askPlaylistName(context);
                  if (n == null || n.isEmpty) return;
                  final ok = await c.createPlaylist(n);
                  if (!ok && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l.musicPlaylistNameTaken)),
                    );
                  }
                },
                icon: Icon(
                  Icons.add_rounded,
                  color: MusicSunny.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
                label: Text(
                  l.musicPlaylistCreate,
                  style: TextStyle(
                    color: MusicSunny.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  side: BorderSide(color: ThalabPalette.accent(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  final created = await showM3uImportDialog(context);
                  if (created != null && mounted) {
                    _refresh(() => _playlist = created);
                  }
                },
                icon: Icon(
                  Icons.playlist_add_rounded,
                  color: MusicSunny.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
                label: Text(
                  l.musicM3uImport,
                  style: TextStyle(
                    color: MusicSunny.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (names.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: FoxEmptyState(
              mood: FoxMood.listening,
              title: l.musicPlaylistEmptyTitle,
              subtitle: l.musicPlaylistEmptyBody,
            ),
          )
        else
          ...names.map((name) {
            final list = c.playlistTracks(name);
            final secs = list.fold<int>(0, (a, t) => a + t.durationSeconds);
            final unavailable = c.playlistUnavailable(name);
            return Semantics(
              button: true,
              label:
                  '${l.musicPlaylistSemanticsFull(l.musicPlaylistCardSemantics(name), tracksCountLocalized(l, list.length))}'
                  '${unavailable > 0 ? l.musicPlaylistSemanticsUnavailable(l.musicPlaylistUnavailable(unavailable)) : ''}',
              child: PressableScale(
                onTap: () => _refresh(() => _playlist = name),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        ThalabPalette.accent(context)
                            .withValues(alpha: _isDark ? 0.18 : 0.09),
                        _cardBg,
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: ThalabPalette.accent(context)
                          .withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      _FolderMosaic(tracks: list, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${tracksCountLocalized(l, list.length)}${secs > 0 ? ' • ${fmtTotalLocalized(l, secs)}' : ''}'
                              '${unavailable > 0 ? ' • ${l.musicPlaylistUnavailable(unavailable)}' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                color: MusicSunny.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l.musicPlaylistPlay,
                        icon: Icon(
                          Icons.play_circle_fill_rounded,
                          color: ThalabPalette.accentIcon(context),
                          size: 32,
                        ),
                        onPressed: () {
                          if (list.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(l.musicPlaylistNoAvailable),
                              ),
                            );
                          } else {
                            c.playList(list, 0);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: l.musicPlaylistDelete,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: ThalabPalette.readable(
                            context,
                            MusicSunny.ember,
                          ),
                        ),
                        onPressed: () => _confirmDeletePlaylist(name),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildShelf(double bottomPad) {
    final playing = c.current;
    return LongAudioShelfView(
      shelf: c.longShelf,
      tracks: c.tracks,
      titleOf: c.titleOf,
      query: _query,
      bottomPadding: bottomPad,
      playingKey: playing == null
          ? null
          : c.longShelfItemForTrack(playing)?.key,
      onPlayItem: c.playLongShelfItem,
      onAddTrack: c.addToLongShelf,
      onRemoveItem: c.removeFromLongShelf,
      onSetSpeed: c.setLongShelfSpeed,
      onBookmarkHere: c.addLongShelfBookmarkHere,
      onDeleteBookmark: c.deleteLongShelfBookmark,
    );
  }
}
