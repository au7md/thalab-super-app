import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/audio_channel_hub.dart';

/// AUD-03: إخفاء إشعار الوسائط بلا فحص مالك كان يقتل إشعار الطرف
/// الآخر (موسيقى توقف فتخفي إشعار تلاوة جارية، والعكس)، وملكية
/// الموسيقى لا تُحرَّر أبدًا عند الانتهاء.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final hub = AudioChannelHub.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var hideCalls = 0;

  setUp(() {
    hideCalls = 0;
    hub.mediaOwner = null;
    messenger.setMockMethodCallHandler(AudioChannelHub.channel, (call) async {
      if (call.method == 'hideMediaNotification') hideCalls++;
      return true;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(AudioChannelHub.channel, null);
    hub.mediaOwner = null;
  });

  test('موسيقى تنتهي وتلاوة تملك الجلسة: لا إخفاء ولا مساس بالمالك', () async {
    hub.claimMedia('recitations');
    await hub.hideMediaNotification('music');
    expect(hideCalls, 0, reason: 'إخفاء غير المالك قتل إشعار التلاوة');
    expect(hub.mediaOwner, 'recitations');
  });

  test('تلاوة تنتهي وموسيقى تملك الجلسة: لا إخفاء ولا مساس بالمالك', () async {
    hub.claimMedia('music');
    await hub.hideMediaNotification('recitations');
    expect(hideCalls, 0, reason: 'إخفاء غير المالك قتل إشعار الموسيقى');
    expect(hub.mediaOwner, 'music');
  });

  test('المالك نفسه يخفي ويحرر ملكيته عند الانتهاء', () async {
    hub.claimMedia('music');
    await hub.hideMediaNotification('music');
    expect(hideCalls, 1);
    expect(hub.mediaOwner, isNull, reason: 'ملكية الموسيقى لم تُحرَّر');
  });

  test('بلا مالك يخفي الإشعار الموقوف الباقي', () async {
    await hub.hideMediaNotification('music');
    expect(hideCalls, 1);
    expect(hub.mediaOwner, isNull);
  });

  test('ادعاء مالك جديد أثناء الإخفاء لا يحرره إخفاء السابق', () async {
    hub.claimMedia('music');
    messenger.setMockMethodCallHandler(AudioChannelHub.channel, (call) async {
      if (call.method == 'hideMediaNotification') {
        hideCalls++;
        hub.claimMedia('recitations');
      }
      return true;
    });
    await hub.hideMediaNotification('music');
    expect(hideCalls, 1);
    expect(hub.mediaOwner, 'recitations');
  });

  test('لا إخفاء مباشر للإشعار خارج بوابة المالك في hub', () {
    for (final path in [
      'lib/features/music/music_controller_playback.dart',
      'lib/features/music/music_controller_tracks.dart',
      'lib/features/rafiq/recitations_controller.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(
        src,
        isNot(contains("invoke<bool>('hideMediaNotification')")),
        reason: '$path يخفي الإشعار بلا فحص مالك',
      );
    }
  });
}
