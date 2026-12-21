part of 'music_controller.dart';

/// قوائم التشغيل والمفضلة والراديو — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerPlaylists on MusicController {
  Future<void> toggleFavorite(String id) async {
    if (!favorites.remove(id)) favorites.add(id);
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('audio_favorite_ids', favorites.toList());
  }

  Future<void> setFavorites(Iterable<String> ids, bool value) async {
    if (value) {
      favorites.addAll(ids);
    } else {
      favorites.removeAll(ids);
    }
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('audio_favorite_ids', favorites.toList());
  }

  Future<bool> createPlaylist(String name) async {
    if (!playlistCreate(playlists, name)) return false;
    _notify();
    await _saveJson('audio_custom_playlists', playlists);
    return true;
  }

  Future<bool> renamePlaylist(String oldName, String newName) async {
    if (!playlistRename(playlists, oldName, newName)) return false;
    _notify();
    await _saveJson('audio_custom_playlists', playlists);
    return true;
  }

  Future<void> deletePlaylist(String name) async {
    playlists.remove(name);
    _notify();
    await _saveJson('audio_custom_playlists', playlists);
  }

  Future<void> addToPlaylist(String name, Iterable<String> ids) async {
    playlistAdd(playlists, name, ids);
    _notify();
    await _saveJson('audio_custom_playlists', playlists);
  }

  Future<void> removeFromPlaylist(String name, String id) async {
    playlists[name]?.remove(id);
    _notify();
    await _saveJson('audio_custom_playlists', playlists);
  }

  Future<bool> moveInPlaylist(String name, String id, int delta) async {
    if (!playlistMove(playlists, name, id, delta)) return false;
    _notify();
    await _saveJson('audio_custom_playlists', playlists);
    return true;
  }

  int playlistUnavailable(String name) => playlistUnavailableCount(
    playlists[name] ?? const <String>[],
    tracks.map((t) => t.id).toSet(),
  );

  Future<int> prunePlaylist(String name) async {
    final removed = playlistPrune(
      playlists,
      name,
      tracks.map((t) => t.id).toSet(),
    );
    if (removed > 0) {
      _notify();
      await _saveJson('audio_custom_playlists', playlists);
    }
    return removed;
  }

  List<ThalabAudioTrack> playlistTracks(String name) {
    final byId = <String, ThalabAudioTrack>{for (final t in tracks) t.id: t};
    return (playlists[name] ?? <String>[])
        .map((id) => byId[id])
        .whereType<ThalabAudioTrack>()
        .toList();
  }

  M3uExportResult exportPlaylistM3u(String name) => buildM3uExport(
    playlistName: name,
    ids: playlists[name] ?? const <String>[],
    library: _m3uLibrary,
  );

  Future<bool> saveRadioStation(LibraryRadioStation station) async {
    final name = station.name.trim();
    if (name.isEmpty ||
        (station.mode == LibraryRadioMode.artist &&
            station.param.trim().isEmpty) ||
        radioStations.length >= libraryRadioStationsCap ||
        radioStations.any((s) => s.name == name)) {
      return false;
    }
    radioStations = <LibraryRadioStation>[
      ...radioStations,
      LibraryRadioStation(
        name: name,
        mode: station.mode,
        shuffle: station.shuffle,
        param: station.mode == LibraryRadioMode.artist
            ? station.param.trim()
            : '',
      ),
    ];
    _notify();
    await _saveRadioStations();
    return true;
  }

  Future<void> deleteRadioStation(String name) async {
    radioStations = radioStations.where((s) => s.name != name).toList();
    _notify();
    await _saveRadioStations();
  }

  Future<void> _saveRadioStations() async {
    final prefs = await SharedPreferences.getInstance();
    if (radioStations.isEmpty) {
      await prefs.remove(libraryRadioStationsPrefsKey);
    } else {
      await prefs.setString(
        libraryRadioStationsPrefsKey,
        encodeLibraryRadioStations(radioStations),
      );
    }
  }
}
