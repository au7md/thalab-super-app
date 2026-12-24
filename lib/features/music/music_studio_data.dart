part of 'music_studio_screen.dart';

/// البيانات المحسوبة والاختيار — اتقصّت من music_studio_screen.dart زي ما هي.
extension _MusicStudioData on _MusicStudioScreenState {
  List<String> _tabLabels(AppLocalizations l) => <String>[
    l.musicTabAll,
    l.musicTabFolders,
    l.musicTabFavorites,
    l.musicTabPlaylists,
    l.musicTabRecordings,
  ];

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
            (t) => t.sourceType == 'recording' || t.sourceType == 'extracted',
          )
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
          base = sortTracksByNormalizedMeta(
            base,
            byAlbum: false,
            byName: true,
            titleOf: c.titleOf,
          );
          break;
        case 'duration':
          base.sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
          break;
        case 'shortest':
          base.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
          break;
        case 'artist':
          base = sortTracksByNormalizedMeta(
            base,
            byAlbum: false,
            titleOf: c.titleOf,
          );
          break;
        case 'album':
          base = sortTracksByNormalizedMeta(
            base,
            byAlbum: true,
            titleOf: c.titleOf,
          );
          break;
        case 'plays':
          base.sort(
            (a, b) =>
                (c.playCounts[b.id] ?? 0).compareTo(c.playCounts[a.id] ?? 0),
          );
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

  void _backOut() {
    _refresh(() {
      _folder = null;
      _playlist = null;
      _smart = null;
    });
  }

  void _toggleSelect(String id) {
    Haptics.mediumImpact();
    _refresh(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  // الإجراءات على كل المحدد من المكتبة، لا الظاهر بعد البحث
  // فقط: العدّاد والفعل يتكلمان عن الشيء نفسه.
  List<ThalabAudioTrack> _selectedTracks() =>
      c.tracks.where((t) => _selected.contains(t.id)).toList();

  Future<void> _openRecorder() async {
    await c.pause();
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      ThalabPageRoute<void>(builder: (_) => const VoiceRecorderScreen()),
    );
    if (mounted) await c.loadLibrary(silent: true);
  }

  Future<void> _setSort(String s) async {
    _refresh(() => _sort = s);
    final p = await SharedPreferences.getInstance();
    await p.setString('audio_sort', s);
  }
}
