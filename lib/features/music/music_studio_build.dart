part of 'music_studio_screen.dart';

/// بناء الشاشة والشرائط — اتقصّت من music_studio_screen.dart زي ما هي.
extension _MusicStudioBuild on _MusicStudioScreenState {
  PreferredSizeWidget _buildAppBar() {
    if (_searching) {
      return AppBar(
        leading: IconButton(
          tooltip: l10n.commonBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _stopSearch,
        ),
        title: TextField(
          controller: _search,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: _folder != null
                ? l10n.musicSearchInFolder(_folder!)
                : l10n.musicSearchHint,
            hintStyle: TextStyle(
              fontSize: 12.5,
              color: ThalabPalette.muted(context),
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          onChanged: (v) => _refresh(() => _query = v),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              tooltip: l10n.musicClearSearch,
              icon: const Icon(Icons.clear_rounded),
              onPressed: () {
                _search.clear();
                _refresh(() => _query = '');
              },
            ),
        ],
      );
    }
    return AppBar(
      // العنوان عند حافة البداية يمينًا مثل «المعرض»، لا منتصف الشريط
      // فلا ينزاح نحو الاختصارات.
      centerTitle: false,
      titleSpacing: _inSubView ? 0 : 16,
      leading: _inSubView
          ? IconButton(
              tooltip: l10n.commonBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _backOut,
            )
          : null,
      title: Text(_title),
      actions: [
        if (_tab == 3 && _playlist != null)
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert_rounded,
              color: ThalabPalette.accent(context),
            ),
            onSelected: (v) async {
              final name = _playlist!;
              final l = AppLocalizations.of(context);
              if (v == 'prune') {
                final removed = await c.prunePlaylist(name);
                if (mounted && removed > 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l.musicPlaylistPruned(removed))),
                  );
                }
              } else if (v == 'rename') {
                final n = await askPlaylistName(context, initial: name);
                if (n == null || n.isEmpty) return;
                final ok = await c.renamePlaylist(name, n);
                if (ok && mounted) _refresh(() => _playlist = n);
              } else if (v == 'exportM3u') {
                await showM3uExportDialog(context, name);
              } else if (v == 'delete') {
                await _confirmDeletePlaylist(name);
                if (mounted && !c.playlists.containsKey(name)) _backOut();
              }
            },
            itemBuilder: (ctx) {
              final l = AppLocalizations.of(ctx);
              final unavailable = c.playlistUnavailable(_playlist!);
              return [
                PopupMenuItem(
                  value: 'rename',
                  child: Text(l.musicPlaylistRename),
                ),
                if (unavailable > 0)
                  PopupMenuItem(
                    value: 'prune',
                    child: Text('${l.musicPlaylistPrune} ($unavailable)'),
                  ),
                PopupMenuItem(
                  value: 'exportM3u',
                  child: Text(l.musicM3uExport),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(l.musicPlaylistDelete),
                ),
              ];
            },
          ),
        // ثلاثة اختصارات فقط فوق يسارًا بصريًا: الفرز أقصى اليسار
        // مكان القمر المحذوف، ثم التحديث، ثم البحث أقرب للعنوان.
        // (ترتيب القائمة معكوس بصريًا في RTL.)
        if (_smart != 'stats')
          IconButton(
            tooltip: l10n.commonSearch,
            icon: Icon(
              Icons.search_rounded,
              color: ThalabPalette.accent(context),
            ),
            onPressed: _startSearch,
          ),
        IconButton(
          tooltip: l10n.musicRefreshLibrary,
          icon: Icon(
            Icons.refresh_rounded,
            color: ThalabPalette.accentIcon(context),
          ),
          onPressed: () => c.loadLibrary(),
        ),
        PopupMenuButton<String>(
          tooltip: l10n.musicSortTooltip,
          icon: Icon(
            Icons.sort_rounded,
            color: ThalabPalette.accentIcon(context),
          ),
          color: _cardBg,
          initialValue: _sort,
          onSelected: _setSort,
          itemBuilder: (ctx) => [
            PopupMenuItem(value: 'newest', child: Text(l10n.musicSortNewest)),
            PopupMenuItem(value: 'oldest', child: Text(l10n.musicSortOldest)),
            PopupMenuItem(value: 'name', child: Text(l10n.musicSortName)),
            PopupMenuItem(
              value: 'duration',
              child: Text(l10n.musicSortLongest),
            ),
            PopupMenuItem(
              value: 'shortest',
              child: Text(l10n.musicSortShortest),
            ),
            PopupMenuItem(
              value: 'artist',
              child: Text(AppLocalizations.of(ctx).musicSortByArtist),
            ),
            PopupMenuItem(
              value: 'album',
              child: Text(AppLocalizations.of(ctx).musicSortByAlbum),
            ),
            PopupMenuItem(
              value: 'plays',
              child: Text(l10n.musicSortMostPlayed),
            ),
          ],
        ),
      ],
    );
  }

  PreferredSizeWidget _buildSelectionBar() {
    final sel = _selectedTracks();
    return AppBar(
      leading: IconButton(
        tooltip: l10n.musicClearSelection,
        icon: const Icon(Icons.close_rounded),
        onPressed: () => _refresh(_selected.clear),
      ),
      title: Text(l10n.musicSelectedCount(_selected.length)),
      actions: [
        IconButton(
          tooltip: l10n.musicSelectAll,
          icon: Icon(
            Icons.select_all_rounded,
            color: ThalabPalette.accent(context),
          ),
          onPressed: () => _refresh(
            () => _selected.addAll(_visibleTracks().map((t) => t.id)),
          ),
        ),
        IconButton(
          tooltip: l10n.musicPlaySelected,
          icon: Icon(
            Icons.play_arrow_rounded,
            color: ThalabPalette.accent(context),
          ),
          onPressed: () {
            c.playList(sel, 0);
            _refresh(_selected.clear);
          },
        ),
        IconButton(
          tooltip: l10n.musicAddToPlaylistShort,
          icon: Icon(
            Icons.playlist_add_rounded,
            color: ThalabPalette.accent(context),
          ),
          onPressed: () async {
            await showAddToPlaylistSheet(context, sel);
            if (mounted) _refresh(_selected.clear);
          },
        ),
        PopupMenuButton<String>(
          icon: Icon(
            Icons.more_vert_rounded,
            color: ThalabPalette.accent(context),
          ),
          onSelected: (v) async {
            if (v == 'queue') {
              for (final t in sel) {
                c.addToQueue(t);
              }
            } else if (v == 'fav') {
              await c.setFavorites(sel.map((t) => t.id), true);
            } else if (v == 'unfav') {
              await c.setFavorites(sel.map((t) => t.id), false);
            } else if (v == 'share') {
              await Share.shareXFiles(sel.map((t) => XFile(t.path)).toList());
            } else if (v == 'export') {
              final n = await c.exportToMusicFolder(sel);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.musicSavedFilesCount(n))),
                );
              }
            } else if (v == 'delete') {
              final done = await confirmDeleteTracks(context, sel);
              if (!done) return;
            }
            if (mounted) _refresh(_selected.clear);
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'queue', child: Text(l10n.musicAddToQueue)),
            PopupMenuItem(value: 'fav', child: Text(l10n.musicAddToFavorites)),
            PopupMenuItem(
              value: 'unfav',
              child: Text(l10n.musicRemoveFromFavorites),
            ),
            PopupMenuItem(value: 'share', child: Text(l10n.commonShare)),
            PopupMenuItem(
              value: 'export',
              child: Text(l10n.musicSaveCopyToMusic),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(
                l10n.commonDelete,
                style: TextStyle(
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accentReadable(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickCards() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: ThalabEntrance(
              index: 0,
              child: _TopActionCard(
                title: l10n.musicRecorderTitle,
                subtitle: l10n.musicRecorderSub,
                icon: Icons.mic_rounded,
                accent: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentReadable(context),
                ),
                onTap: _openRecorder,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ThalabEntrance(
              index: 1,
              child: AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[
                  c.sleepLeft,
                  c.sleepLabel,
                ]),
                builder: (context, _) => _TopActionCard(
                  title: l10n.musicRelaxMode,
                  subtitle: c.sleepActive
                      ? (c.sleepAtTrackEnd
                            ? l10n.musicUntilTrackEnd
                            : '${c.sleepLabel.value} • ${fmtClockSeconds(c.sleepLeft.value)}')
                      : l10n.musicSleepTimer,
                  icon: Icons.spa_rounded,
                  accent: ThalabPalette.sageDeep,
                  onTap: () => showRelaxSheet(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabsRow() {
    final preset = ThemeController.instance.accent.value;
    return SizedBox(
      height: ThalabTouch.min,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _MusicStudioScreenState._tabIcons.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final active = _tab == idx;
          return ChoiceChip(
            avatar: Icon(
              _MusicStudioScreenState._tabIcons[idx],
              size: 18,
              color: active
                  ? preset.onAccent
                  : ThalabPalette.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
            ),
            label: Text(
              _tabLabels(AppLocalizations.of(context))[idx],
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? preset.onAccent : null,
              ),
            ),
            showCheckmark: false,
            selected: active,
            selectedColor: preset.primary,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            backgroundColor: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: active ? ThalabPalette.accent(context) : _border,
              ),
            ),
            onSelected: (_) => _refresh(() {
              _tab = idx;
              _folder = null;
              _playlist = null;
              _smart = null;
              _selected.clear();
            }),
          );
        },
      ),
    );
  }

  Widget _buildSummaryStrip(List<ThalabAudioTrack> tracks) {
    final secs = tracks.fold<int>(0, (a, t) => a + t.durationSeconds);
    return Padding(
      // مرفوع لأعلى: بلا حشوة علوية (الفراغ فوقه في الشاشة 2 فقط).
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${l10n.musicSummaryTracks(tracks.length)}${secs > 0 ? ' • ${fmtTotalLocalized(l10n, secs)}' : ''}',
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: ThalabType.captionLg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _PillButton(
            icon: Icons.play_arrow_rounded,
            label: l10n.musicPlaylistPlay,
            onTap: () => c.playList(tracks, 0),
          ),
          const SizedBox(width: 8),
          _PillButton(
            icon: Icons.shuffle_rounded,
            label: l10n.musicShuffleAction,
            onTap: () => c.playShuffled(tracks),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(List<ThalabAudioTrack> tracks, bool hasMini) {
    final bottomPad =
        (Navigator.canPop(context) ? 24.0 : 110.0) + (hasMini ? 76.0 : 0.0);
    if (_tab == 1 && _folder == null) return _buildFolders(bottomPad);
    if (_tab == 3 && _smart == 'stats') return _buildStats(bottomPad);
    if (_tab == 3 && _smart == 'radio') return _buildRadio(bottomPad);
    if (_tab == 3 && _smart == 'shelf') return _buildShelf(bottomPad);
    if (_tab == 3 && _playlist == null && _smart == null) {
      return _buildPlaylists(bottomPad);
    }
    if (tracks.isEmpty) return _buildEmpty();
    return RefreshIndicator(
      color: ThalabPalette.accent(context),
      onRefresh: () => c.loadLibrary(silent: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
        itemCount: tracks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, idx) {
          final t = tracks[idx];
          final isCur = c.current?.id == t.id;
          return FadeSlideIn(
            delay: Duration(milliseconds: 20 + (idx < 8 ? idx : 8) * 30),
            child: _TrackTile(
              track: t,
              title: c.titleOf(t),
              isCurrent: isCur,
              isPlaying: isCur && c.playing.value,
              isLoading: isCur && c.loadingSource.value,
              isFav: c.favorites.contains(t.id),
              selected: _selected.contains(t.id),
              selectionMode: _selecting,
              onTap: () {
                if (_selecting) {
                  _toggleSelect(t.id);
                } else if (isCur) {
                  c.togglePlay();
                } else {
                  c.playList(tracks, idx);
                }
              },
              onLongPress: () => _toggleSelect(t.id),
              onFav: () => c.toggleFavorite(t.id),
              onMenu: () => showTrackMenu(
                context,
                t,
                inPlaylist: (_tab == 3) ? _playlist : null,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmpty() {
    if (c.permissionDenied && c.tracks.isEmpty) {
      return FoxEmptyState(
        mood: FoxMood.listening,
        title: l10n.musicPermissionTitle,
        subtitle: l10n.musicPermissionSub,
        action: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
          ),
          onPressed: () => c.loadLibrary(),
          icon: const Icon(Icons.lock_open_rounded),
          label: Text(l10n.musicGrantPermission),
        ),
      );
    }
    String title = l10n.musicEmptySectionTitle;
    String sub = l10n.musicEmptySectionSub;
    if (_tab == 2) {
      title = l10n.musicEmptyFavoritesTitle;
      sub = l10n.musicEmptyFavoritesSub;
    } else if (_tab == 3) {
      title = l10n.musicEmptyPlaylistTitle;
      sub = l10n.musicEmptyPlaylistSub;
    } else if (_tab == 4) {
      title = l10n.musicEmptyRecordingsTitle;
      sub = l10n.musicEmptyRecordingsSub;
    }
    return FoxEmptyState(
      mood: FoxMood.listening,
      title: title,
      subtitle: sub,
      action: OutlinedButton.icon(
        onPressed: () => c.loadLibrary(),
        icon: Icon(
          Icons.refresh_rounded,
          color: ThalabPalette.accentIcon(context),
        ),
        label: Text(
          l10n.musicRescanDevice,
          style: TextStyle(color: ThalabPalette.accent(context)),
        ),
      ),
    );
  }
}
