import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/music/music_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('music diag', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => '/tmp/thalab_docs',
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    print('DOCS exists: ${Directory('/tmp/thalab_docs/voice_recordings').existsSync()}');
    print('files: ${Directory('/tmp/thalab_docs/voice_recordings').listSync().length}');
    await t.runAsync(() async {
      final c = MusicController.instance;
      try {
        await c.loadLibrary();
      } catch (e) {
        print('loadLibrary threw: $e');
      }
      print('tracks: ${c.tracks.length}');
    });
  });
}
