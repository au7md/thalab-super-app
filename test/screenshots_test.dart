// لقطات حقيقية من شجرة الويدجتس (مش موك أب).
// ignore_for_file: deprecated_member_use
// التشغيل: flutter test test/screenshots_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/main.dart' show RafiqTab;
import 'package:thalab_app/widgets/floating_nav_bar.dart';
import 'package:thalab_app/features/rafiq/prayer_times_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/tasbih_screen.dart';
import 'package:thalab_app/features/rafiq/qibla_screen.dart';
import 'package:thalab_app/features/rafiq/hijri_events_screen.dart';
import 'package:thalab_app/features/rafiq/notifications_hub_screen.dart';

import 'support/screen_harness.dart' show seedPreferences;
import 'support/screenshot_harness.dart';

Widget shell(Widget child) => Material(
      type: MaterialType.transparency,
      child: child,
    );

Widget homeShell() => Scaffold(
      backgroundColor: Colors.transparent,
      body: const RafiqTab(),
      bottomNavigationBar: ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {}),
    );

/// اللقطات بتتولّد محليًا بس (GOLDENS=1)، عشان CI مايقارنش صور على رندر مختلف.
final bool runGoldens = Platform.environment['GOLDENS'] == '1';

void main() {
  setUpAll(prepareScreenshots);
  setUp(seedPreferences);

  testWidgets(skip: !runGoldens, '01 home', (t) => capture(t, homeShell(), '01-home'));
  testWidgets(skip: !runGoldens, '02 prayer', (t) => capture(t, shell(const PrayerTimesScreen()), '02-prayer'));
  testWidgets(skip: !runGoldens, '03 adhkar hub', (t) => capture(t, shell(const AdhkarHubScreen()), '03-adhkar-hub'));
  testWidgets(skip: !runGoldens, '04 adhkar reader', (t) {
    final c = adhkarCategories().first;
    return capture(
      t,
      shell(AdhkarReaderScreen(title: c.title, categoryKey: c.key, items: c.items, accent: c.color)),
      '04-adhkar-reader',
    );
  });
  testWidgets(skip: !runGoldens, '05 quran', (t) => capture(t, shell(const QuranScreen()), '05-quran'));
  testWidgets(skip: !runGoldens, '06 tasbih', (t) => capture(t, shell(const TasbihScreen()), '06-tasbih'));
  testWidgets(skip: !runGoldens, '07 qibla', (t) => capture(t, shell(const QiblaScreen()), '07-qibla'));
  testWidgets(skip: !runGoldens, '08 calendar', (t) => capture(t, shell(const HijriEventsScreen(initialTab: 0)), '08-calendar'));
  testWidgets(skip: !runGoldens, '09 notifications', (t) => capture(t, shell(const NotificationsHubScreen()), '09-notifications'));
}
