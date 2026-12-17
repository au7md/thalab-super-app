import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/music_models.dart';

ThalabAudioTrack _track({String path = '', String uri = ''}) {
  return ThalabAudioTrack(
    id: '42',
    title: 'تلاوة',
    subtitle: '',
    folder: 'Quran',
    path: path,
    uri: uri,
    durationSeconds: 311,
    dateAdded: 0,
    sourceType: 'device',
  );
}

void main() {
  group('trackLoadUris', () {
    test('content uri first, raw path as fallback', () {
      final uris = trackLoadUris(
        _track(
          path: '/storage/emulated/0/Download/تلاوة.mp3',
          uri: 'content://media/external/audio/media/42',
        ),
      );
      expect(uris.length, 2);
      expect(uris.first.scheme, 'content');
      expect(uris.last.scheme, 'file');
    });

    test('uri-only track still playable without raw path', () {
      final uris = trackLoadUris(
        _track(uri: 'content://media/external/audio/media/42'),
      );
      expect(uris.length, 1);
      expect(uris.single.scheme, 'content');
    });

    test('file-only track uses its path', () {
      final uris = trackLoadUris(
        _track(path: '/data/user/0/app/voice_recordings/a.m4a'),
      );
      expect(uris.length, 1);
      expect(uris.single.scheme, 'file');
    });

    test('malformed or non-content uri is ignored, not attempted', () {
      final uris = trackLoadUris(
        _track(
          path: '/storage/emulated/0/Music/a.mp3',
          uri: 'https://example.com/a.mp3',
        ),
      );
      expect(uris.length, 1);
      expect(uris.single.scheme, 'file');
    });

    test('no source at all yields no attempts', () {
      expect(trackLoadUris(_track()), isEmpty);
    });
  });

  group('classifyTrackLoadFailure', () {
    test('unseen path is missing/unavailable', () {
      expect(
        classifyTrackLoadFailure(
          _track(path: '/gone/a.mp3'),
          pathExists: false,
        ),
        TrackLoadFailureKind.missing,
      );
    });

    test('existing path rejected by player is unsupported/damaged', () {
      expect(
        classifyTrackLoadFailure(_track(path: '/here/a.mp3'), pathExists: true),
        TrackLoadFailureKind.unsupported,
      );
    });
  });

  test('native scan returns content uri and does not filter by raw path', () {
    final kt = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    expect(kt, contains('item["uri"]'));
    expect(kt, contains('MediaStore.Audio.Media.EXTERNAL_CONTENT_URI'));
    expect(kt, isNot(contains('if (!fileObj.exists()) continue')));
    // الغلاف المضمّن يُقرأ برابط المحتوى أولًا كالتشغيل.
    expect(kt, contains('retriever.setDataSource(this, Uri.parse(uri))'));
  });

  test('playback loads via ordered sources and skips bounded failures', () {
    final dart = File('lib/features/music/music_controller_playback.dart')
        .readAsStringSync();
    expect(dart, contains('trackLoadUris(t)'));
    expect(dart, contains('AudioSource.uri(uri)'));
    expect(dart, isNot(contains('player.setFilePath(t.path)')));
    expect(dart, contains('skipBudget'));
    expect(dart, contains('musicPlaySkippedToNext'));
    expect(dart, contains('_sourceLoaded = false'));
  });
}
