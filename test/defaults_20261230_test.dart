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
  appearanceAndAlarmContracts();
}

void appearanceAndAlarmContracts() {
  test('حجم الخط يلغى للافتراضي والمظهر بلون الثيم ونقط المنبه للفارغ', () {
    final appearance = File(
      'lib/features/more/system/app_settings_appearance_part.dart',
    ).readAsStringSync();
    final screen = File('lib/features/more/system/app_settings_screen.dart')
        .readAsStringSync();
    final alarm = File('lib/features/more/alarm/alarm_design.dart')
        .readAsStringSync();
    expect(appearance, contains('currentScale == smaller ? 1.0 : smaller'));
    expect(appearance, contains('currentScale == larger ? 1.0 : larger'));
    expect(screen, contains('ThemeController.instance.accent.value.primary'));
    expect(alarm, contains('value == null || value!.trim().isEmpty'));
    final profile = File('lib/features/more/system/profile_and_settings.dart')
        .readAsStringSync();
    expect(profile, contains('initialDate: _birthdate ?? now'));
    expect(profile, isNot(contains('now.year - 20')));
  });
}
