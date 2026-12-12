import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد قناة audio_studio: كل طريقة يناديها Dart لازم يكون لها معالج
/// في Kotlin، وإلا الميزة بتفشل بصمت (ده اللي حصل مع deleteAudios
/// وgetWaveform: حذف التسجيلات مستحيل والموجة عشوائية مزيفة).
void main() {
  test('كل نداءات Dart على قناة الصوت لها معالج Kotlin', () {
    final dartSources = [
      'lib/features/music/music_controller.dart',
      'lib/features/music/voice_recorder_screen.dart',
      'lib/features/music/audio_trimmer_screen.dart',
    ].map((p) => File(p).readAsStringSync()).join('\n');
    final kotlin = File(
            'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt')
        .readAsStringSync();

    final called = RegExp(r"invokeMethod<[^>]*>\(\s*'([A-Za-z]+)'")
        .allMatches(dartSources)
        .map((m) => m.group(1)!)
        .toSet();
    expect(called, isNotEmpty);
    for (final method in called) {
      expect(kotlin, contains('"$method" ->'),
          reason: 'الطريقة $method تُنادى من Dart بلا معالج في Kotlin');
    }
  });
}
