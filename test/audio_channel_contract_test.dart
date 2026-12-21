import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

/// عقد قناة audio_studio: كل طريقة يناديها Dart لازم يكون لها معالج
/// في Kotlin، وإلا الميزة بتفشل بصمت (ده اللي حصل مع deleteAudios
/// وgetWaveform: حذف التسجيلات مستحيل والموجة عشوائية مزيفة).
void main() {
  test('كل نداءات Dart على قناة الصوت لها معالج Kotlin', () {
    final dartSources = [
      // المتحكم اتقسّم على ملفات part — نقرأهم كلهم عشان التغطية تفضل كاملة.
      ...Directory('lib/features/music')
          .listSync()
          .whereType<File>()
          .where((f) => f.uri.pathSegments.last.startsWith('music_controller'))
          .map((f) => f.path),
      'lib/features/music/voice_recorder_screen.dart',
      'lib/features/music/audio_trimmer_screen.dart',
    ].map((p) => libSource(p)).join('\n');
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();

    final called = RegExp(r"invokeMethod<[^>]*>\(\s*'([A-Za-z]+)'")
        .allMatches(dartSources)
        .map((m) => m.group(1)!)
        .toSet();
    expect(called, isNotEmpty);
    for (final method in called) {
      expect(
        kotlin,
        contains('"$method" ->'),
        reason: 'الطريقة $method تُنادى من Dart بلا معالج في Kotlin',
      );
    }
  });
}
