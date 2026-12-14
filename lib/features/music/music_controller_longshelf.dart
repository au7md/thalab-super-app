part of 'music_controller.dart';

/// الرف الطويل والعلامات — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerLongShelf on MusicController {
  LongShelfItem? longShelfItemForTrack(ThalabAudioTrack track) {
    final key = longShelfKeyOf(titleOf(track), track.durationSeconds);
    for (final item in longShelf) {
      if (item.key == key) return item;
    }
    return null;
  }

  bool isOnLongShelf(ThalabAudioTrack track) =>
      longShelfItemForTrack(track) != null;

  Future<bool> addToLongShelf(ThalabAudioTrack track) async {
    if (isOnLongShelf(track) || longShelf.length >= longShelfCap) {
      return false;
    }
    longShelf = <LongShelfItem>[
      ...longShelf,
      LongShelfItem.fromTrack(
        track,
        displayTitle: titleOf(track),
        nowMs: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
    _notify();
    await _saveLongShelf();
    return true;
  }

  Future<void> removeFromLongShelf(String key) async {
    longShelf = longShelf.where((item) => item.key != key).toList();
    _notify();
    await _saveLongShelf();
  }

  void _updateLongShelfItem(LongShelfItem updated) {
    longShelf = <LongShelfItem>[
      for (final item in longShelf) item.key == updated.key ? updated : item,
    ];
    _notify();
    _saveLongShelf();
  }

  Future<void> _saveLongShelf() async {
    final prefs = await SharedPreferences.getInstance();
    if (longShelf.isEmpty) {
      await prefs.remove(longShelfPrefsKey);
    } else {
      await prefs.setString(longShelfPrefsKey, encodeLongShelf(longShelf));
    }
  }

  Future<bool> playLongShelfItem(
    LongShelfItem item, {
    int? fromSeconds,
  }) async {
    final track = resolveLongShelfTrack(item, tracks, titleOf: titleOf);
    if (track == null) return false;
    await setSpeed(item.speed);
    final start = fromSeconds ?? item.positionSeconds;
    await playList(
      <ThalabAudioTrack>[track],
      0,
      exactOrder: true,
      startAt: start > 0 ? Duration(seconds: start) : Duration.zero,
    );
    return true;
  }

  Future<void> setLongShelfSpeed(LongShelfItem item, double speed) async {
    _updateLongShelfItem(item.copyWith(speed: speed));
    // العنصر الجاري تشغيله تتغير سرعته فورًا لا عند التشغيل القادم.
    final playing = current;
    if (playing != null && longShelfItemForTrack(playing)?.key == item.key) {
      await setSpeed(speed);
    }
  }

  Future<LongShelfBookmark?> addLongShelfBookmarkHere(
    LongShelfItem item,
    String note,
  ) async {
    final playing = current;
    if (playing == null || longShelfItemForTrack(playing)?.key != item.key) {
      return null;
    }
    final seconds = position.value.inSeconds;
    final updated = item.withBookmark(seconds, note);
    _updateLongShelfItem(updated);
    for (final bookmark in updated.bookmarks) {
      if (bookmark.positionSeconds == seconds) return bookmark;
    }
    return null;
  }

  Future<void> deleteLongShelfBookmark(
    LongShelfItem item,
    int positionSeconds,
  ) async {
    _updateLongShelfItem(item.withoutBookmark(positionSeconds));
  }
}
