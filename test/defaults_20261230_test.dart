import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('افتراضيات أحمد 2026-12-30 بلا ميكروفون في البداية', () {
    final onboarding = File(
      'lib/features/onboarding/onboarding_permissions.dart',
    ).readAsStringSync();
    expect(onboarding, isNot(contains('Icons.mic_rounded')));
    expect(onboarding, isNot(contains('onboardingTourMic')));

    for (final path in [
      'lib/core/rafiq_notifications_sync.dart',
      'lib/features/rafiq/notifications_hub_load.dart',
      'lib/features/rafiq/prayer_times_location.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, contains("? 15 : 0"), reason: path);
      expect(source, isNot(contains('? 20 : 15')), reason: path);
    }

    final sync = File('lib/core/rafiq_notifications_sync.dart')
        .readAsStringSync();
    final load = File('lib/features/rafiq/notifications_hub_load.dart')
        .readAsStringSync();
    for (final source in [sync, load]) {
      expect(source, contains("getBool('notif_daily_dhikr') ?? false"));
      expect(source, contains("getBool('notif_rafiqi_daily') ?? false"));
    }
  });
}
