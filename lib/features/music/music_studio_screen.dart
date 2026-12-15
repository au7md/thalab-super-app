import 'dart:async';
import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/tab_back_guard.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../core/ui_kit.dart';
import 'library_radio_view.dart';
import 'long_audio_shelf_view.dart';
import 'm3u_playlist_sheet.dart';
import 'music_controller.dart';
import 'music_models.dart';
import 'music_sheets.dart';
import 'music_stats_view.dart';
import 'practice_transcript_screens.dart';
import 'ringtone_maker_screen.dart';
import 'voice_recorder_screen.dart';
import 'music_sunny.dart';

// نصدّر هذه الأنواع لأن ملفات أخرى (المزيد/المعرض) كانت تستوردها من هنا.
export 'audio_trimmer_screen.dart' show AudioTrimmerStudioScreen;
export 'music_models.dart' show ThalabAudioTrack, cleanAudioTitle;

part 'music_studio_widgets.dart';

class MusicStudioScreen extends StatefulWidget {
  /// 0 كل الصوتيات • 1 المجلدات • 2 المفضلة • 3 القوائم • 4 التسجيلات والمستخرج
  final int initialTabIndex;

  /// عرض فرعي داخل تبويب القوائم عند الفتح (مثل 'radio' لمحطة
  /// مكتبتي من البحث الشامل/المزيد)؛ null = قائمة القوائم نفسها.
  final String? initialSmart;
  const MusicStudioScreen(
      {super.key, this.initialTabIndex = 0, this.initialSmart});

  @override
  State<MusicStudioScreen> createState() => _MusicStudioScreenState();
}

class _MusicStudioScreenState extends State<MusicStudioScreen>
    with WidgetsBindingObserver {
  final MusicController c = MusicController.instance;
  final TextEditingController _search = TextEditingController();
  StreamSubscription<String>? _msgSub;

  List<String> _tabLabels(AppLocalizations l) => <String>[
        l.musicTabAll,
        l.musicTabFolders,
        l.musicTabFavorites,
        l.musicTabPlaylists,
        l.musicTabRecordings,
      ];
  static const List<IconData> _tabIcons = <IconData>[
    Icons.library_music_rounded,
    Icons.folder_rounded,
    Icons.favorite_rounded,
    Icons.queue_music_rounded,
    Icons.mic_rounded,
  ];

  int _tab = 0;
  String _query = '';
  String _sort = 'newest';
  String? _folder;
  String? _playlist;
  String? _smart; // recent | top | added | stats | radio | shelf
  final Set<String> _selected = <String>{};

  bool get _selecting => _selected.isNotEmpty;
  AppLocalizations get l10n => AppLocalizations.of(context);
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border =>
      _isDark ? MusicSunny.borderDark : MusicSunny.borderLight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = widget.initialTabIndex.clamp(0, _tabIcons.length - 1);
    _smart = widget.initialSmart;
    c.init();
    _msgSub = c.messages.listen((m) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
    });
    SharedPreferences.getInstance().then((p) {
      final s = p.getString('audio_sort');
      if (s != null && mounted) setState(() => _sort = s);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgSub?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) c.loadLibrary(silent: true);
  }

  // ------------------------------------------------------------------
  // القوائم المشتقة
  // ------------------------------------------------------------------
  bool get _inSubView =>
      (_tab == 1 && _folder != null) ||
      (_tab == 3 && (_playlist != null || _smart != null));

  bool get _showsTrackList => !((_tab == 1 && _folder == null) ||
      (_tab == 3 && _playlist == null && _smart == null) ||
      _smart == 'stats' ||
      _smart == 'radio' ||
      _smart == 'shelf');

  List<ThalabAudioTrack> _visibleTracks() {
    List<ThalabAudioTrack> base;
    var keepOrder = false;
    if (_tab == 1 && _folder != null) {
      base = c.tracks.where((t) => t.folder == _folder).toList();
    } else if (_tab == 2) {
      base = c.favoriteTracks;
    } else if (_tab == 3 && _playlist != null) {
      base = c.playlistTracks(_playlist!);
      keepOrder = true;
    } else if (_tab == 3 && _smart == 'recent') {
      base = c.recentTracks;
      keepOrder = true;
    } else if (_tab == 3 && _smart == 'top') {
      base = c.topTracks;
      keepOrder = true;
    } else if (_tab == 3 && _smart == 'added') {
      base = c.recentlyAddedTracks;
      keepOrder = true;
    } else if (_tab == 4) {
      base = c.tracks
          .where(
              (t) => t.sourceType == 'recording' || t.sourceType == 'extracted')
          .toList();
    } else {
      base = List<ThalabAudioTrack>.from(c.tracks);
    }

    final q = normalizeArabic(_query.trim());
    if (q.isNotEmpty) {
      base = base.where((t) => trackMatchesQuery(t, c.titleOf(t), q)).toList();
    }

    if (!keepOrder) {
      switch (_sort) {
        case 'oldest':
          base.sort((a, b) => a.dateAdded.compareTo(b.dateAdded));
          break;
        case 'name':
          base.sort((a, b) => normalizeArabic(c.titleOf(a))
              .compareTo(normalizeArabic(c.titleOf(b))));
          break;
        case 'duration':
          base.sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
          break;
        case 'shortest':
          base.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
          break;
        case 'artist':
          base.sort((a, b) =>
              compareTracksByMeta(a, b, byAlbum: false, titleOf: c.titleOf));
          break;
        case 'album':
          base.sort((a, b) =>
              compareTracksByMeta(a, b, byAlbum: true, titleOf: c.titleOf));
          break;
        case 'plays':
          base.sort((a, b) =>
              (c.playCounts[b.id] ?? 0).compareTo(c.playCounts[a.id] ?? 0));
          break;
        default:
          base.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
      }
    }
    return base;
  }

  Map<String, List<ThalabAudioTrack>> _folderGroups() {
    final groups = <String, List<ThalabAudioTrack>>{};
    for (final t in c.tracks) {
      groups.putIfAbsent(t.folder, () => <ThalabAudioTrack>[]).add(t);
    }
    return groups;
  }

  String get _title {
    if (_tab == 1 && _folder != null) return _folder!;
    if (_tab == 3 && _playlist != null) return _playlist!;
    final l = AppLocalizations.of(context);
    if (_tab == 3 && _smart == 'recent') return l.musicSmartRecent;
    if (_tab == 3 && _smart == 'top') return l.musicSmartTop;
    if (_tab == 3 && _smart == 'added') return l.musicSmartAdded;
    if (_tab == 3 && _smart == 'stats') return l.musicStatsTitle;
    if (_tab == 3 && _smart == 'radio') return l.musicRadioTitle;
    if (_tab == 3 && _smart == 'shelf') return l.musicShelfTitle;
    return l.musicAudioTitleCount(c.tracks.length);
  }

  void _backOut() {
    setState(() {
      _folder = null;
      _playlist = null;
      _smart = null;
    });
  }

  // ------------------------------------------------------------------
  // الاختيار المتعدد
  // ------------------------------------------------------------------
  void _toggleSelect(String id) {
    Haptics.mediumImpact();
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  List<ThalabAudioTrack> _selectedTracks() =>
      c.tracks.where((t) => _selected.contains(t.id)).toList();

  Future<void> _openRecorder() async {
    await c.pause();
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const VoiceRecorderScreen()),
    );
    if (mounted) await c.loadLibrary(silent: true);
  }

  Future<void> _setSort(String s) async {
    setState(() => _sort = s);
    final p = await SharedPreferences.getInstance();
    await p.setString('audio_sort', s);
  }

  // ------------------------------------------------------------------
  // البناء
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final tracks =
            _showsTrackList ? _visibleTracks() : <ThalabAudioTrack>[];
        final hasMini = c.current != null;
        TabBackGuard.mark(
          2,
          _selecting || (_inSubView && Navigator.canPop(context) == false),
        );
        return PopScope(
          canPop: !_selecting &&
              !(_inSubView && Navigator.canPop(context) == false),
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            if (_selecting) {
              setState(_selected.clear);
            } else if (_inSubView) {
              _backOut();
            }
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: _selecting ? _buildSelectionBar() : _buildAppBar(),
            body: c.isLoading && c.tracks.isEmpty
                ? ThalabLoading(label: l10n.musicLoadingLibrary)
                : Column(
                    children: [
                      if (!_inSubView) _buildQuickCards(),
                      if (_smart != 'stats') _buildSearchField(),
                      _buildTabsRow(),
                      const SizedBox(height: 6),
                      if (_showsTrackList && tracks.isNotEmpty)
                        _buildSummaryStrip(tracks),
                      Expanded(child: _buildBody(tracks, hasMini)),
                    ],
                  ),
            bottomSheet: hasMini ? _buildMiniPlayer() : null,
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      leading: _inSubView
          ? IconButton(
              tooltip: l10n.commonBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _backOut)
          : null,
      title: Text(_title),
      actions: [
        if (_tab == 3 && _playlist != null)
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: MusicSunny.orange),
            onSelected: (v) async {
              final name = _playlist!;
              final l = AppLocalizations.of(context);
              if (v == 'prune') {
                final removed = await c.prunePlaylist(name);
                if (mounted && removed > 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l.musicPlaylistPruned(removed))));
                }
              } else if (v == 'rename') {
                final n = await askPlaylistName(context, initial: name);
                if (n == null || n.isEmpty) return;
                final ok = await c.renamePlaylist(name, n);
                if (ok && mounted) setState(() => _playlist = n);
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
                    value: 'rename', child: Text(l.musicPlaylistRename)),
                if (unavailable > 0)
                  PopupMenuItem(
                      value: 'prune',
                      child: Text('${l.musicPlaylistPrune} ($unavailable)')),
                PopupMenuItem(
                    value: 'exportM3u', child: Text(l.musicM3uExport)),
                PopupMenuItem(
                    value: 'delete', child: Text(l.musicPlaylistDelete)),
              ];
            },
          ),
        PopupMenuButton<String>(
          tooltip: l10n.musicSortTooltip,
          icon: Icon(Icons.sort_rounded, color: MusicSunny.orange),
          color: _cardBg,
          initialValue: _sort,
          onSelected: _setSort,
          itemBuilder: (ctx) => [
            PopupMenuItem(value: 'newest', child: Text(l10n.musicSortNewest)),
            PopupMenuItem(value: 'oldest', child: Text(l10n.musicSortOldest)),
            PopupMenuItem(value: 'name', child: Text(l10n.musicSortName)),
            PopupMenuItem(
                value: 'duration', child: Text(l10n.musicSortLongest)),
            PopupMenuItem(
                value: 'shortest', child: Text(l10n.musicSortShortest)),
            PopupMenuItem(
                value: 'artist',
                child: Text(AppLocalizations.of(ctx).musicSortByArtist)),
            PopupMenuItem(
                value: 'album',
                child: Text(AppLocalizations.of(ctx).musicSortByAlbum)),
            PopupMenuItem(
                value: 'plays', child: Text(l10n.musicSortMostPlayed)),
          ],
        ),
        IconButton(
          tooltip: l10n.musicRefreshLibrary,
          icon: Icon(Icons.refresh_rounded, color: MusicSunny.orange),
          onPressed: () => c.loadLibrary(),
        ),
        AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[c.sleepLeft, c.sleepLabel]),
          builder: (context, _) => IconButton(
            tooltip: l10n.musicSleepTimer,
            icon: Icon(Icons.bedtime_rounded,
                color: c.sleepActive
                    ? MusicSunny.orange
                    : MusicSunny.muted(context)),
            onPressed: () => showSleepSheet(context),
          ),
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
          onPressed: () => setState(_selected.clear)),
      title: Text(l10n.musicSelectedCount(_selected.length)),
      actions: [
        IconButton(
          tooltip: l10n.musicSelectAll,
          icon: Icon(Icons.select_all_rounded, color: MusicSunny.orange),
          onPressed: () => setState(
              () => _selected.addAll(_visibleTracks().map((t) => t.id))),
        ),
        IconButton(
          tooltip: l10n.musicPlaySelected,
          icon: Icon(Icons.play_arrow_rounded, color: MusicSunny.orange),
          onPressed: () {
            c.playList(sel, 0);
            setState(_selected.clear);
          },
        ),
        IconButton(
          tooltip: l10n.musicAddToPlaylistShort,
          icon: Icon(Icons.playlist_add_rounded, color: MusicSunny.orange),
          onPressed: () async {
            await showAddToPlaylistSheet(context, sel);
            if (mounted) setState(_selected.clear);
          },
        ),
        PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, color: MusicSunny.orange),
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
            if (mounted) setState(_selected.clear);
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'queue', child: Text(l10n.musicAddToQueue)),
            PopupMenuItem(value: 'fav', child: Text(l10n.musicAddToFavorites)),
            PopupMenuItem(
                value: 'unfav', child: Text(l10n.musicRemoveFromFavorites)),
            PopupMenuItem(value: 'share', child: Text(l10n.commonShare)),
            PopupMenuItem(
                value: 'export', child: Text(l10n.musicSaveCopyToMusic)),
            PopupMenuItem(
                value: 'delete',
                child: Text(l10n.commonDelete,
                    style: const TextStyle(color: MusicSunny.ember))),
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
            child: MusicSunnyEntrance(
              index: 0,
              child: _TopActionCard(
              title: l10n.musicRecorderTitle,
              subtitle: l10n.musicRecorderSub,
              icon: Icons.mic_rounded,
              accent: MusicSunny.ember,
              onTap: _openRecorder,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MusicSunnyEntrance(
              index: 1,
              child: AnimatedBuilder(
              animation:
                  Listenable.merge(<Listenable>[c.sleepLeft, c.sleepLabel]),
              builder: (context, _) => _TopActionCard(
                title: l10n.musicRelaxMode,
                subtitle: c.sleepActive
                    ? (c.sleepAtTrackEnd
                        ? l10n.musicUntilTrackEnd
                        : '${c.sleepLabel.value} • ${fmtClockSeconds(c.sleepLeft.value)}')
                    : l10n.musicSleepFocusTimer,
                icon: Icons.spa_rounded,
                accent: MusicSunny.sageDeep,
                onTap: () => showRelaxSheet(context),
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: TextField(
        controller: _search,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: _folder != null
              ? l10n.musicSearchInFolder(_folder!)
              : l10n.musicSearchHint,
          hintStyle: TextStyle(fontSize: 12.5, color: MusicSunny.muted(context)),
          prefixIcon: Icon(Icons.search_rounded, color: MusicSunny.orange),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  tooltip: l10n.musicClearSearch,
                  constraints: const BoxConstraints(
                      minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
                  icon: const Icon(Icons.clear_rounded, size: 20),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: _cardBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: _border)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: _border)),
        ),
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
        itemCount: _tabIcons.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final active = _tab == idx;
          return ChoiceChip(
            avatar: Icon(_tabIcons[idx],
                size: 18,
                color: active ? preset.onAccent : MusicSunny.readable(context, MusicSunny.orange)),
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
              side: BorderSide(color: active ? MusicSunny.orange : _border),
            ),
            onSelected: (_) => setState(() {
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
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${l10n.musicSummaryTracks(tracks.length)}${secs > 0 ? ' • ${fmtTotalLocalized(l10n, secs)}' : ''}',
              style: TextStyle(
                  color: MusicSunny.muted(context),
                  fontSize: ThalabType.captionLg,
                  fontWeight: FontWeight.w600),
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
      color: MusicSunny.orange,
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
              onMenu: () => showTrackMenu(context, t,
                  inPlaylist: (_tab == 3) ? _playlist : null),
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
                    backgroundColor: MusicSunny.orange,
                    foregroundColor: MusicSunny.ink),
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
        icon: Icon(Icons.refresh_rounded, color: MusicSunny.orange),
        label: Text(l10n.musicRescanDevice,
            style: TextStyle(color: MusicSunny.orange)),
      ),
    );
  }

  // ------------------------------------------------------------------
  // المجلدات
  // ------------------------------------------------------------------
  Widget _buildFolders(double bottomPad) {
    final groups = _folderGroups();
    final q = normalizeArabic(_query.trim());
    final names = groups.keys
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
            onTap: () => setState(() => _folder = name),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                      color: colors[0].withValues(alpha: 0.3),
                      blurRadius: 14,
                      offset: const Offset(0, 6))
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
                              shape: BoxShape.circle),
                          child: const Icon(Icons.play_arrow_rounded,
                              color: MusicSunny.ivory, size: 22),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: MusicSunny.ivory,
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                          height: 1.3)),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                        color: MusicSunny.ivory.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '${tracksCountLocalized(l10n, list.length)}${secs > 0 ? ' • ${fmtTotalLocalized(l10n, secs)}' : ''}',
                      style: const TextStyle(
                          color: MusicSunny.ivory,
                          fontSize: ThalabType.captionLg,
                          fontWeight: FontWeight.w800),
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

  // ------------------------------------------------------------------
  // قوائم التشغيل
  // ------------------------------------------------------------------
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
              child: Text(l.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(
                    backgroundColor: MusicSunny.ember,
                    foregroundColor: MusicSunny.ivory),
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
                onTap: () => setState(() => _smart = 'recent'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SmartCard(
                icon: Icons.trending_up_rounded,
                title: l.musicSmartTop,
                count: c.topTracks.length,
                color: MusicSunny.ember,
                onTap: () => setState(() => _smart = 'top'),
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
          onTap: () => setState(() => _smart = 'added'),
        ),
        _buildStatsEntry(),
        const SizedBox(height: 10),
        _buildRadioEntry(),
        const SizedBox(height: 10),
        _buildShelfEntry(),
        const SizedBox(height: 10),
        _buildRingtoneEntry(),
        const SizedBox(height: 10),
        _buildPracticeEntry(),
        const SizedBox(height: 10),
        _buildTranscriptEntry(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  side: BorderSide(color: MusicSunny.orange),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () async {
                  final n = await askPlaylistName(context);
                  if (n == null || n.isEmpty) return;
                  final ok = await c.createPlaylist(n);
                  if (!ok && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l.musicPlaylistNameTaken)));
                  }
                },
                icon: Icon(Icons.add_rounded, color: MusicSunny.readable(context, MusicSunny.orange)),
                label: Text(l.musicPlaylistCreate,
                    style: TextStyle(
                        color: MusicSunny.readable(context, MusicSunny.orange),
                        fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  side: BorderSide(color: MusicSunny.orange),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () async {
                  final created = await showM3uImportDialog(context);
                  if (created != null && mounted) {
                    setState(() => _playlist = created);
                  }
                },
                icon: Icon(Icons.playlist_add_rounded,
                    color: MusicSunny.readable(context, MusicSunny.orange)),
                label: Text(l.musicM3uImport,
                    style: TextStyle(
                        color: MusicSunny.readable(context, MusicSunny.orange),
                        fontWeight: FontWeight.w800)),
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
                onTap: () => setState(() => _playlist = name),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        MusicSunny.orange
                            .withValues(alpha: _isDark ? 0.18 : 0.09),
                        _cardBg
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: MusicSunny.orange.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      _FolderMosaic(tracks: list, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5)),
                            const SizedBox(height: 2),
                            Text(
                                '${tracksCountLocalized(l, list.length)}${secs > 0 ? ' • ${fmtTotalLocalized(l, secs)}' : ''}'
                                '${unavailable > 0 ? ' • ${l.musicPlaylistUnavailable(unavailable)}' : ''}',
                                style: TextStyle(
                                    fontSize: 12, color: MusicSunny.muted(context))),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l.musicPlaylistPlay,
                        icon: Icon(Icons.play_circle_fill_rounded,
                            color: MusicSunny.orange, size: 32),
                        onPressed: () {
                          if (list.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text(l.musicPlaylistNoAvailable)));
                          } else {
                            c.playList(list, 0);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: l.musicPlaylistDelete,
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: MusicSunny.ember),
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

  /// مدخل إحصاء الاستماع من تبويب القوائم (بجانب القائمتين الذكيتين
  /// اللتين تعرضان نفس البيانات بلا أرقام).
  Widget _buildStatsEntry() {
    final l10n = AppLocalizations.of(context);
    final summary = c.listeningSummary;
    return Semantics(
      button: true,
      label: l10n.musicStatsEntrySemantics(
          l10n.musicStatsTitle, l10n.musicStatsEntrySub),
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => setState(() => _smart = 'stats'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MusicSunny.orange
                      .withValues(alpha: _isDark ? 0.20 : 0.10),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: MusicSunny.orange.withValues(alpha: 0.30)),
            ),
            child: Row(
              children: [
                Icon(Icons.bar_chart_rounded,
                    color: MusicSunny.orange, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.musicStatsTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(
                        summary.totalPlays > 0
                            ? '${l10n.musicStatsPlayCount(summary.totalPlays)} • ${formatListenedDuration(l10n, summary.totalListenedSeconds)}'
                            : l10n.musicStatsEntrySub,
                        style: TextStyle(
                            fontSize: 12, color: MusicSunny.muted(context)),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStats(double bottomPad) {
    ListeningStatRow rowOf(ThalabAudioTrack t) => ListeningStatRow(
          track: t,
          title: c.titleOf(t),
          plays: c.playCounts[t.id] ?? 0,
          listenedSeconds: c.listenedSecondsOf(t),
          lastPlayedMs: c.lastPlayedMsOf(t),
        );
    return ListeningStatsView(
      summary: c.listeningSummary,
      libraryCount: c.tracks.length,
      mostPlayed: c.topTracks.take(10).map(rowOf).toList(),
      recent: c.recentTracks.take(10).map(rowOf).toList(),
      bottomPadding: bottomPad,
      onPlayRow: (rows, index) =>
          c.playList(rows.map((r) => r.track).toList(), index),
      onClear: c.clearListeningStats,
    );
  }

  /// مدخل «محطة مكتبتي» من تبويب القوائم بجانب إحصاء الاستماع:
  /// طابور مولّد بقواعد معلنة من نفس بيانات الإحصاء والمفضلة.
  Widget _buildRadioEntry() {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.musicRadioTitle} — ${l10n.musicRadioEntrySub}',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => setState(() => _smart = 'radio'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MusicSunny.sageDeep
                      .withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: MusicSunny.sageDeep.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.radio_rounded,
                    color: MusicSunny.readable(context, MusicSunny.sageDeep),
                    size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.musicRadioTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(l10n.musicRadioEntrySub,
                          style: TextStyle(
                              fontSize: 12, color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRadio(double bottomPad) {
    return LibraryRadioView(
      tracks: c.tracks,
      favorites: c.favorites,
      playCounts: c.playCounts,
      stats: c.listeningStats,
      recentIds: c.recentIds,
      stations: c.radioStations,
      titleOf: c.titleOf,
      query: _query,
      bottomPadding: bottomPad,
      // الترتيب المعروض هو ترتيب التشغيل نفسه (خلط المحطة حدث
      // عند التوليد)، فلا يعيد المشغّل خلطه من وراء المستخدم.
      onPlay: (queue, index) => c.playList(queue, index, exactOrder: true),
      onToggleFavorite: (id) => c.toggleFavorite(id),
      onSaveStation: c.saveRadioStation,
      onDeleteStation: c.deleteRadioStation,
    );
  }

  /// مدخل «رفّ الصوتيات الطويلة» من تبويب القوائم بجانب محطة
  /// مكتبتي: دروس وكتب صوتية تُستكمل، لا قوائم أغانٍ قصيرة.
  Widget _buildShelfEntry() {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.musicShelfTitle} — ${l10n.musicShelfEntrySub}',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => setState(() => _smart = 'shelf'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MusicSunny.ember
                      .withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: MusicSunny.ember.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.headphones_rounded,
                    color: MusicSunny.readable(context, MusicSunny.ember),
                    size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.musicShelfTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(l10n.musicShelfEntrySub,
                          style: TextStyle(
                              fontSize: 12, color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// مدخل «صانع النغمات» (Mu3) من تبويب القوائم بجانب الرفّ:
  /// قصّ مقطع وتعيينه نغمة رنين/منبّه/إشعار.
  Widget _buildRingtoneEntry() {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.ringtoneTitle} — ${l10n.ringtoneEntrySub}',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
                builder: (_) => const RingtoneMakerScreen()),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MusicSunny.goldDeep
                      .withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: MusicSunny.goldDeep.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.ring_volume_rounded,
                    color: MusicSunny.readable(context, MusicSunny.goldDeep),
                    size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.ringtoneTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(l10n.ringtoneEntrySub,
                          style: TextStyle(
                              fontSize: 12, color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// مدخل ركن موسيقى (Mu1/Mu5) من تبويب القوائم بجانب صانع
  /// النغمات: بطاقة محتوى معتمة، هدف لمس كامل، تسمية قارئ شاشة.
  Widget _buildCornerEntry({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: '$title — $subtitle',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: ThalabTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(icon,
                    color: MusicSunny.readable(context, color), size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: ThalabType.captionLg,
                              color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPracticeEntry() {
    final l10n = AppLocalizations.of(context);
    return _buildCornerEntry(
      icon: Icons.repeat_rounded,
      title: l10n.practiceTitle,
      subtitle: l10n.practiceEntrySub,
      color: MusicSunny.sageDeep,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PracticeStudioScreen()),
      ),
    );
  }

  Widget _buildTranscriptEntry() {
    final l10n = AppLocalizations.of(context);
    return _buildCornerEntry(
      icon: Icons.subtitles_rounded,
      title: l10n.transcriptTitle,
      subtitle: l10n.transcriptEntrySub,
      color: MusicSunny.goldDeep,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TranscriptDeskScreen()),
      ),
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
      playingKey:
          playing == null ? null : c.longShelfItemForTrack(playing)?.key,
      onPlayItem: c.playLongShelfItem,
      onAddTrack: c.addToLongShelf,
      onRemoveItem: c.removeFromLongShelf,
      onSetSpeed: c.setLongShelfSpeed,
      onBookmarkHere: c.addLongShelfBookmarkHere,
      onDeleteBookmark: c.deleteLongShelfBookmark,
    );
  }

  // ------------------------------------------------------------------
  // المشغّل المصغّر
  // ------------------------------------------------------------------
  Widget _buildMiniPlayer() {
    final t = c.current;
    if (t == null) return const SizedBox.shrink();
    final bottom = Navigator.canPop(context) ? 12.0 : 92.0;
    return GestureDetector(
      onTap: () => showFullPlayer(context),
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -200) showFullPlayer(context);
      },
      // زجاج الطبقة الوظيفية فقط: المشغّل المصغّر تحكّم عائم،
      // صبغة داكنة كثيفة بنص فاتح، والتباين العالي يجعله معتمًا.
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, bottom),
        child: ThalabGlassBar(
          dark: true,
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: c.playing,
                    builder: (context, p, _) => FoxMascot(
                        size: 40,
                        mood: p ? FoxMood.happy : FoxMood.listening,
                        showBadge: false),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.titleOf(t),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: MusicSunny.ivory,
                                fontWeight: FontWeight.w800,
                                fontSize: 13)),
                        ValueListenableBuilder<Duration>(
                          valueListenable: c.position,
                          builder: (context, pos, _) =>
                              ValueListenableBuilder<Duration>(
                            valueListenable: c.duration,
                            builder: (context, dur, _) => Text(
                              '\u200E${fmtDurationShort(pos)} / ${fmtDurationShort(dur)}',
                              style: const TextStyle(
                                  color: MusicSunny.ivory,
                                  fontSize: ThalabType.captionLg),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.musicPreviousTrack,
                    constraints: const BoxConstraints(
                        minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
                    icon: const Icon(Icons.skip_previous_rounded,
                        color: MusicSunny.ivory, size: 24),
                    onPressed: c.previous,
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: c.playing,
                    builder: (context, p, _) => IconButton(
                      tooltip: l10n.musicPlayPauseTooltip,
                      constraints: const BoxConstraints(
                          minWidth: ThalabTouch.min,
                          minHeight: ThalabTouch.min),
                      icon: Icon(
                          p ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: MusicSunny.ivory,
                          size: 30),
                      onPressed: c.togglePlay,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.musicNextTrack,
                    constraints: const BoxConstraints(
                        minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
                    icon: const Icon(Icons.skip_next_rounded,
                        color: MusicSunny.ivory, size: 24),
                    onPressed: () => c.next(),
                  ),
                  IconButton(
                    constraints: const BoxConstraints(
                        minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
                    tooltip: l10n.musicClosePlayer,
                    icon: const Icon(Icons.close_rounded,
                        color: MusicSunny.ivory, size: 22),
                    onPressed: c.stopAndClear,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: ValueListenableBuilder<Duration>(
                    valueListenable: c.position,
                    builder: (context, pos, _) =>
                        ValueListenableBuilder<Duration>(
                      valueListenable: c.duration,
                      builder: (context, dur, _) => LinearProgressIndicator(
                        value: dur.inMilliseconds == 0
                            ? 0.0
                            : (pos.inMilliseconds / dur.inMilliseconds)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                        minHeight: 3,
                        backgroundColor: MusicSunny.ivory.withValues(alpha: 0.18),
                        valueColor: AlwaysStoppedAnimation<Color>(
                            MusicSunny.orange),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// عناصر مساعدة
// =====================================================================
