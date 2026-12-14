part of 'music_controller.dart';

/// إشعارات الوسائط وأفعالها — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerMedia on MusicController {
  void _pushNotification() {
    final t = current;
    if (t == null) return;
    _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
      'title': titleOf(t),
      'subtitle': t.subtitle.trim().isEmpty ? _l10n.appTitle : t.subtitle,
      'isPlaying': player.playing,
      'durationMs': duration.value.inMilliseconds,
      'positionMs': position.value.inMilliseconds,
    });
  }

  void _onMediaAction(Map<String, dynamic> m) {
    final action = m['action']?.toString() ?? '';
    switch (action) {
      case 'play_pause':
        togglePlay();
        break;
      case 'next':
        next();
        break;
      case 'prev':
        previous();
        break;
      case 'seekTo':
        seek(Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0));
        break;
    }
  }
}
