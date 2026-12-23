part of 'music_controller.dart';

/// إشعارات الوسائط وأفعالها — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerMedia on MusicController {
  void _pushNotification() {
    final t = current;
    if (t == null) return;
    // جلسة وسائط واحدة: تشغيل الصوتيات يملكها (فتوقف التلاوة
    // نفسها)، وإيقافها المؤقت لا يخطف إشعار تلاوة جارية.
    if (player.playing) {
      _hub.claimMedia('music');
    } else if (_hub.mediaOwner == 'recitations') {
      return;
    }
    _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
      'title': titleOf(t),
      'subtitle': t.subtitle.trim().isEmpty ? _l10n.appTitle : t.subtitle,
      'artist': t.artist.trim().isEmpty
          ? (t.subtitle.trim().isEmpty ? _l10n.appTitle : t.subtitle)
          : t.artist,
      'album': t.album,
      'path': t.path,
      'uri': t.uri,
      'isPlaying': player.playing,
      'durationMs': duration.value.inMilliseconds,
      'positionMs': position.value.inMilliseconds,
      'speed': speed,
    });
    // ويدجت الصوتيات تتبع المقطع والتشغيل لحظيًا.
    WidgetSnapshotService.pushMusicState();
  }

  void _onMediaAction(Map<String, dynamic> m) {
    // أفعال السماعة/القفل لمالك الجلسة وحده؛ تلاوة جارية تعني
    // أن الأفعال لها لا للصوتيات.
    if (_hub.mediaOwner == 'recitations') return;
    final action = m['action']?.toString() ?? '';
    switch (action) {
      case 'play_pause':
        togglePlay();
        break;
      case 'play':
        if (!player.playing) togglePlay();
        break;
      case 'pause':
        pause();
        break;
      case 'stop':
        stopAndClear();
        break;
      case 'rewind':
        seekRelative(-10);
        break;
      case 'fastForward':
        seekRelative(10);
        break;
      case 'next':
        next();
        break;
      case 'prev':
        // SKIP_TO_PREVIOUS من الويدجت/الجلسة: مقطع سابق فعلي
        // حتى منتصف المقطع، لا إعادة من أوله.
        previous(forceTrack: true);
        break;
      case 'seekTo':
        seek(Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0));
        break;
    }
  }
}
