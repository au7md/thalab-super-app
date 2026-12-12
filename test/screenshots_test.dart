// لقطات حقيقية من شجرة الويدجتس (مش موك أب).
// ignore_for_file: deprecated_member_use
// التشغيل: flutter test test/screenshots_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:thalab_app/core/design/tokens.dart';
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
import 'package:thalab_app/features/rafiq/ramadan_mode_screen.dart';
import 'package:thalab_app/features/rafiq/notifications_hub_screen.dart';
import 'package:thalab_app/features/rafiq/mushaf_offline_screen.dart';
import 'package:thalab_app/features/rafiq/hisn_screen.dart';
import 'package:thalab_app/features/rafiq/prayer_log_screen.dart';
import 'package:quran/quran.dart' as quran;
import 'package:thalab_app/features/rafiq/verse_card.dart';
import 'package:thalab_app/features/rafiq/duas_screen.dart';
import 'package:thalab_app/features/rafiq/event_prep_screen.dart';
import 'package:thalab_app/features/rafiq/learn_screen.dart';
import 'package:thalab_app/features/rafiq/wird_log_screen.dart';
import 'package:thalab_app/features/rafiq/wird_plan_screen.dart';

import 'support/screen_harness.dart'
    show seedPreferences, renderScreen, unmountScreen;
import 'support/screenshot_harness.dart';

Widget shell(Widget child) => Material(
      type: MaterialType.transparency,
      child: child,
    );

/// إطار شيت مودال حقيقي: خلفية الصفحة + السكافي + الشيت في الآخر.
/// من غيره اللقطة بتطلع من غير تعتيم فالشيت بيقرأ كبانل ملزوق.
Widget sheetFrame(Widget sheet) => Builder(
      builder: (context) => Stack(
        children: [
          Positioned.fill(
              child: ColoredBox(color: ThalabPalette.bgTop(context))),
          Positioned.fill(
              child: ColoredBox(color: ThalabPalette.scrim(context))),
          Align(alignment: Alignment.bottomCenter, child: sheet),
        ],
      ),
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

  /// كل شاشة بتتولّد نهار وليل، لأن قرارات التباين بتظهر في الوضع الليلي.
  void shots(String id, Widget Function() build) {
    testWidgets(
        skip: !runGoldens,
        '$id light',
        (t) => capture(t, build(), '$id-light'));
    testWidgets(
        skip: !runGoldens,
        '$id dark',
        (t) => capture(t, build(), '$id-dark', dark: true));
  }

  shots('01-home', homeShell);
  // لقطة طويلة للرئيسية كلها من غير قص.
  testWidgets(
      skip: !runGoldens,
      '01-home-full light',
      (t) => capture(t, homeShell(), '01-home-full-light', height: 3000));
  testWidgets(
      skip: !runGoldens,
      '01-home-full dark',
      (t) => capture(t, homeShell(), '01-home-full-dark',
          height: 3000, dark: true));
  shots('02-prayer', () => shell(const PrayerTimesScreen()));
  shots('03-adhkar-hub', () => shell(const AdhkarHubScreen()));
  shots('04-adhkar-reader', () {
    final c = adhkarCategories().first;
    return shell(AdhkarReaderScreen(
        title: c.title, categoryKey: c.key, items: c.items, accent: c.color));
  });
  shots('05-quran', () => shell(const QuranScreen()));
  shots('06-tasbih', () => shell(const TasbihScreen()));
  shots('07-qibla', () => shell(const QiblaScreen()));
  shots('08-calendar', () => shell(const HijriEventsScreen(initialTab: 0)));
  shots('09-notifications', () => shell(const NotificationsHubScreen()));
  shots('12-prayer-log',
      () => shell(PrayerLogScreen(debugToday: DateTime(2026, 12, 12))));
  // شيت اختيار مدينة القبلة (بيتولّد كـwidget مباشرة، نفس اللي بيتعرض للمستخدم).
  shots(
      '21-qibla-cities',
      () => shell(sheetFrame(
            QiblaCitySheet(
              cities: const [
                (name: 'القاهرة، مصر', lat: 30.0444, lng: 31.2357),
                (name: 'الإسكندرية، مصر', lat: 31.2001, lng: 29.9187),
                (name: 'الجيزة، مصر', lat: 30.0131, lng: 31.2089),
                (name: 'المنصورة، مصر', lat: 31.0409, lng: 31.3785),
                (name: 'مكة المكرمة، السعودية', lat: 21.4225, lng: 39.8262),
              ],
              selectedName: 'القاهرة، مصر',
              onPick: (_) {},
            ),
          )));

  // شيت إضافة ذكر مخصص: بيتفتح بضغطة على الزرار زي المستخدم بالظبط،
  // فاللقطة بتشمل السكافي والحركة الحقيقية.
  for (final dark in [false, true]) {
    testWidgets(skip: !runGoldens, '22-tasbih-add ${dark ? "dark" : "light"}',
        (t) async {
      await renderScreen(t, shell(const TasbihScreen()), dark: dark);
      await t.pump(const Duration(seconds: 5));
      await t.tap(find.byTooltip('إضافة ذكر مخصص'));
      // الشاشة فيها نبضة مستمرة، فبنمشي وقت ثابت بدل pumpAndSettle.
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
              'screens/22-tasbih-add-${dark ? "dark" : "light"}.png'));
      await unmountScreen(t);
    });
  }

  // شيتات القرآن: بتتفتح من الاختصارات زي المستخدم.
  for (final spec in [
    ('23-quran-jump', 'انتقال'),
    ('24-quran-bookmarks', 'العلامات')
  ]) {
    for (final dark in [false, true]) {
      testWidgets(skip: !runGoldens, '${spec.$1} ${dark ? "dark" : "light"}',
          (t) async {
        await renderScreen(t, shell(const QuranScreen()), dark: dark);
        await t.pump(const Duration(seconds: 5));
        await t.tap(find.text(spec.$2).first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
                'screens/${spec.$1}-${dark ? "dark" : "light"}.png'));
        await unmountScreen(t);
      });
    }
  }

  // كارت الآية: بيتولّد كـwidget مباشرة (مش bottom sheet) عشان اللقطة تشتغل
  // من غير modal، ولإن ده نفس اللي بيتعرض للمستخدم في شيت المشاركة.
  shots(
      '13-verse-sheet',
      () => shell(VerseShareSheet(
            surahNum: 36,
            surahName: 'يس',
            verseNum: 28,
            verseText: quran.getVerse(36, 28, verseEndSymbol: false),
          )));
  // المرحلة التانية من كارت الآية: محرّر الكارت (بيتفتح بالضغط على تحرير).
  for (final dark in [false, true]) {
    testWidgets(
        skip: !runGoldens,
        '13b-verse-editor ${dark ? "dark" : "light"}', (t) async {
      await renderScreen(
          t,
          shell(VerseShareSheet(
            surahNum: 36,
            surahName: 'يس',
            verseNum: 28,
            verseText: quran.getVerse(36, 28, verseEndSymbol: false),
          )),
          dark: dark);
      await t.pump(const Duration(seconds: 5));
      await t.tap(find.text('تحرير'));
      await t.pump(const Duration(milliseconds: 500));
      await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
              'screens/13b-verse-editor-${dark ? "dark" : "light"}.png'));
      await unmountScreen(t);
    });
  }
  shots('14-wird-log', () => shell(const WirdLogScreen()));
  shots('15-wird-plan', () => shell(const WirdPlanScreen()));
  shots('16-learn', () => shell(const LearnScreen()));
  shots('17-duas', () => shell(const DuasScreen()));
  shots('18-event-prep', () => shell(const EventPrepScreen()));
  shots('19-ramadan', () => shell(const RamadanModeScreen()));
  // قارئ المصحف: صفحة أولى، عشان الكروم يبان ويبقى ليه خط أساس.
  shots(
      '20-reader',
      () => shell(QuranPageReaderScreen(
            initialPage: 1,
            onDownloadAllRequested: () {},
          )));
  // المركز طويل: لقطة كاملة عشان بلاطات التذكير تبان كلها.
  testWidgets(
      skip: !runGoldens,
      '09b-notifications-full light',
      (t) => capture(t, shell(const NotificationsHubScreen()),
          '09b-notifications-full-light',
          height: 4200));
  shots('11-hisn', () => shell(const HisnScreen()));
  shots('10-mushaf-offline',
      () => shell(const MushafOfflineScreen(debugPages: <int>{})));
}
