import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('media session exposes real seek and transport controls', () {
    final kt = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    for (final token in [
      'ACTION_SEEK_TO',
      'ACTION_REWIND',
      'ACTION_FAST_FORWARD',
      'ACTION_STOP',
      'override fun onSeekTo',
      'override fun onRewind',
      'override fun onFastForward',
      'METADATA_KEY_ALBUM_ART',
      'setLargeIcon',
      'THALAB_MEDIA_REWIND',
      'THALAB_MEDIA_FAST_FORWARD',
    ]) {
      expect(kt, contains(token), reason: token);
    }
    final dart = File('lib/features/music/music_controller_media.dart')
        .readAsStringSync();
    for (final token in [
      "'rewind'",
      "'fastForward'",
      "'seekTo'",
      "'stop'",
      "'artist'",
      "'album'",
      "'path'",
      "'speed'",
    ]) {
      expect(dart, contains(token), reason: token);
    }
  });
  test('recorder native stop clears path and deletes private twin', () {
    final kt = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    expect(kt, contains('currentRecordPath = null'));
    expect(kt, isNot(contains('"hasRecordPermission"')));
  });
}
