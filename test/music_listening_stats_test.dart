// إحصاء الاستماع: عدّ صادق بعتبة استماع فعلي، فكّ متسامح للبيانات
// المشوّهة، قرار نسخة احتياطية يجرّد المسارات، وعرض موطّن.
// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/music/listening_stats.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/features/music/music_stats_view.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

/// تغذية المتتبّع بنبضات موضع كل نصف ثانية كما يفعل المشغّل.
bool _listen(
  PlaySessionTracker t,
  double from,
  double seconds, {
  bool playing = true,
}) {
  var counted = false;
  var pos = from;
  t.onPosition(Duration(milliseconds: (pos * 1000).round()), playing: playing);
  final steps = (seconds * 2).round();
  for (var i = 0; i < steps; i++) {
    pos += 0.5;
    if (t.onPosition(
      Duration(milliseconds: (pos * 1000).round()),
      playing: playing,
    )) {
      counted = true;
    }
  }
  return counted;
}

void main() {
  group('عتبة احتساب الاستماعة', () {
    test('٣٠ ثانية للمقاطع الطويلة وغير المعروفة المدة', () {
      expect(playCountThresholdSeconds(600), 30);
      expect(playCountThresholdSeconds(60), 30);
      expect(playCountThresholdSeconds(0), 30);
    });
    test('نصف المدة للمقاطع الأقصر من دقيقة', () {
      expect(playCountThresholdSeconds(20), 10);
      expect(playCountThresholdSeconds(40), 20);
    });
  });

  group('متتبّع الجلسة', () {
    test('التخطي السريع لا يُحسب ولو بدأ المقطع', () {
      final t = PlaySessionTracker()..begin('1', 300);
      expect(_listen(t, 0, 5), isFalse);
      expect(t.counted, isFalse);
      // لكن الوقت المسموع فعلًا يبقى قابلًا للتفريغ للإجمالي.
      expect(t.end()!.seconds, closeTo(5, 0.01));
    });

    test('يُحسب مرة واحدة عند بلوغ ٣٠ ثانية فعلية', () {
      final t = PlaySessionTracker()..begin('1', 300);
      expect(_listen(t, 0, 29), isFalse);
      expect(_listen(t, 29, 2), isTrue);
      expect(_listen(t, 31, 60), isFalse); // لا عدّ مكرر في الجلسة
      expect(t.accumulatedSeconds, closeTo(91, 0.01));
    });

    test('مقطع قصير يُحسب عند نصف مدته', () {
      final t = PlaySessionTracker()..begin('1', 20);
      expect(_listen(t, 0, 9), isFalse);
      expect(_listen(t, 9, 2), isTrue);
    });

    test('البحث (seek) لا يضيف استماعًا ولا يبلغ العتبة', () {
      final t = PlaySessionTracker()..begin('1', 300);
      _listen(t, 0, 5);
      // قفزة لآخر المقطع ثم سماع ٥ ثوانٍ والاكتمال: ليست استماعة.
      t.onPosition(const Duration(seconds: 290), playing: true);
      expect(_listen(t, 290, 5), isFalse);
      expect(t.onCompleted(), isFalse);
      expect(t.accumulatedSeconds, closeTo(10, 0.01));
    });

    test('الإيقاف المؤقت يجمّد التراكم والاستكمال يكمله', () {
      final t = PlaySessionTracker()..begin('1', 300);
      _listen(t, 0, 20);
      final drained = t.drain();
      expect(drained!.seconds, closeTo(20, 0.01));
      // نبضات أثناء الإيقاف لا تتراكم.
      _listen(t, 20, 10, playing: false);
      expect(t.accumulatedSeconds, closeTo(20, 0.01));
      // ١٠ ثوانٍ أخرى بعد الاستكمال تبلغ العتبة (لا تبدأ من الصفر).
      expect(_listen(t, 20, 11), isTrue);
      expect(t.drain()!.seconds, closeTo(11, 0.01));
      expect(t.end(), isNull); // فُرّغ كله، لا ازدواج
    });

    test('إعادة المقطع جلسة جديدة تُحسب من جديد', () {
      final t = PlaySessionTracker()..begin('1', 20);
      expect(_listen(t, 0, 15), isTrue);
      final leftover = t.begin('1', 20); // تكرار واحد
      expect(leftover!.seconds, closeTo(15, 0.01));
      expect(t.counted, isFalse);
      expect(_listen(t, 0, 15), isTrue);
    });

    test('بدء مقطع آخر يفرّغ تراكم السابق حتى لا يضيع', () {
      final t = PlaySessionTracker()..begin('1', 300);
      _listen(t, 0, 12);
      final leftover = t.begin('2', 300);
      expect(leftover!.id, '1');
      expect(leftover.seconds, closeTo(12, 0.01));
    });

    test('الاستكمال من منتصف مقطع طويل يُحسب باستماعه الفعلي', () {
      final t = PlaySessionTracker()..begin('1', 3600);
      expect(_listen(t, 1800, 31), isTrue);
    });
  });

  group('فكّ البيانات المشوّهة لا يُسقط القسم', () {
    test('إحصاءات: أنواع خاطئة وسالبة تُتخطّى والصحيح يبقى', () {
      final stats = decodeListeningStats(
        jsonEncode(<String, dynamic>{
          '1': {'s': 120.5, 'last': 1700000000000},
          '2': {'s': 'كثير', 'last': null},
          '3': {'s': -50, 'last': -1},
          '4': 'ليست خريطة',
          '5': {'s': 30},
        }),
      );
      expect(stats.keys, containsAll(<String>['1', '5']));
      expect(stats['1']!.listenedSeconds, 120.5);
      expect(stats['5']!.lastPlayedMs, 0);
      expect(stats.containsKey('3'), isFalse);
    });

    test('إحصاءات: نص ليس JSON أو ليس خريطة يرجع فارغًا', () {
      expect(decodeListeningStats('{{{'), isEmpty);
      expect(decodeListeningStats('[1,2]'), isEmpty);
      expect(decodeListeningStats('42'), isEmpty);
      expect(decodeListeningStats(null), isEmpty);
      expect(decodeListeningStats(''), isEmpty);
    });

    test('عدّادات قديمة: مدخل مشوّه لا يمسح الباقي', () {
      final counts = decodePlayCounts('{"1": 7, "2": "x", "3": -2, "4": 2.9}');
      expect(counts, <String, int>{'1': 7, '4': 2});
      expect(decodePlayCounts('not json'), isEmpty);
      expect(decodePlayCounts(null), isEmpty);
    });

    test('دورة ترميز/فكّ تحفظ القيم', () {
      final encoded = encodeListeningStats(<String, TrackListeningStat>{
        '9': const TrackListeningStat(
          listenedSeconds: 61.26,
          lastPlayedMs: 123,
        ),
      });
      final back = decodeListeningStats(encoded);
      expect(back['9']!.listenedSeconds, closeTo(61.3, 0.001));
      expect(back['9']!.lastPlayedMs, 123);
    });
  });

  group('تجميع وترتيب', () {
    final stats = <String, TrackListeningStat>{
      '1': const TrackListeningStat(listenedSeconds: 600, lastPlayedMs: 2000),
      '2': const TrackListeningStat(listenedSeconds: 60, lastPlayedMs: 3000),
      'gone': const TrackListeningStat(
        listenedSeconds: 9999,
        lastPlayedMs: 9999,
      ),
    };
    final counts = <String, int>{'1': 5, '2': 5, '3': 1, 'gone': 99};

    test('الملخّص فوق مكتبة اليوم فقط، لا مقاطع محذوفة', () {
      final s = summarizeListening(
        libraryIds: ['1', '2', '3'],
        playCounts: counts,
        stats: stats,
      );
      expect(s.totalPlays, 11);
      expect(s.totalListenedSeconds, 660);
      expect(s.listenedTrackCount, 3);
      expect(s.lastPlayedMs, 3000);
    });

    test('الأكثر استماعًا: عدّ ثم وقت ثم اسم، بترتيب ثابت', () {
      final ids = mostPlayedIds(
        libraryIds: ['2', '1', '3'],
        playCounts: counts,
        stats: stats,
        titleOf: (id) => 'مقطع $id',
      );
      expect(ids, ['1', '2', '3']); // تعادل ٥=٥ حسمه وقت الاستماع
    });
  });

  group('قرار النسخة الاحتياطية', () {
    const pathId = '/data/user/0/com.au7md.thalab_app/files/rec.m4a';

    test('التصدير يجرّد المسارات ويبقي المعرّفات الرقمية والإحصاء', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'audio_play_counts': jsonEncode({'42': 3, pathId: 9}),
        listeningStatsPrefsKey: jsonEncode({
          '42': {'s': 90, 'last': 1000},
          pathId: {'s': 500, 'last': 2000},
        }),
        'audio_recent_ids': <String>['42', pathId],
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(jsonDecode(snap['audio_play_counts'] as String), {'42': 3});
      final exportedStats =
          jsonDecode(snap[listeningStatsPrefsKey] as String) as Map;
      expect(exportedStats.keys, ['42']);
      expect(snap['audio_recent_ids'], ['42']);
    });

    test('الاستيراد يجرّد مسارات نسخة قديمة قبل زرعها', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs(<String, dynamic>{
          listeningStatsPrefsKey: jsonEncode({
            '42': {'s': 90, 'last': 1000},
            '/foreign/device/rec.m4a': {'s': 1, 'last': 1},
          }),
          'audio_recent_ids': ['42', '/foreign/device/rec.m4a'],
        }),
      );
      final restored =
          jsonDecode(prefs.getString(listeningStatsPrefsKey)!) as Map;
      expect(restored.keys, ['42']);
      expect(prefs.getStringList('audio_recent_ids'), ['42']);
    });

    test('قيمة لا تُفكّ تمر كما هي ولا تكسر النسخة', () {
      expect(sanitizeAudioBackupValue(listeningStatsPrefsKey, '{{{'), '{{{');
      expect(sanitizeAudioBackupValue('other_key', pathId), pathId);
    });
  });

  group('عرض الإحصاءات', () {
    setUpAll(loadFonts);

    ThalabAudioTrack track(String id, String title) => ThalabAudioTrack(
      id: id,
      title: title,
      subtitle: 'مجلد',
      folder: 'مجلد',
      path: '/music/$id.mp3',
      durationSeconds: 180,
      dateAdded: 0,
      sourceType: 'device',
    );

    ListeningStatRow row(String id, String title, int plays, double secs) =>
        ListeningStatRow(
          track: track(id, title),
          title: title,
          plays: plays,
          listenedSeconds: secs,
          lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
        );

    void tallView(WidgetTester t) {
      t.view.physicalSize = const Size(1080, 2600);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
    }

    Widget app(Locale locale, {bool reducedMotion = false}) {
      final rows = [
        row('1', 'تلاوة الصباح', 12, 3600),
        row('2', 'نشيد', 3, 240),
      ];
      return MaterialApp(
        theme: ThalabTheme.lightTheme,
        locale: locale,
        supportedLocales: LocaleController.supported,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reducedMotion),
              child: ListeningStatsView(
                summary: ListeningSummary(
                  totalPlays: 15,
                  totalListenedSeconds: 3840,
                  listenedTrackCount: 2,
                  lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
                ),
                libraryCount: 40,
                mostPlayed: rows,
                recent: rows.reversed.toList(),
                onPlayRow: (_, __) {},
                onClear: () async {},
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('بالعربية: ملخّص وأقسام وشرح العدّ ومسح', (t) async {
      tallView(t);
      await t.pumpWidget(app(LocaleController.arabic));
      await t.pump(const Duration(milliseconds: 1600));
      expect(find.text('مرات الاستماع'), findsWidgets);
      expect(find.text('الأكثر استماعًا'), findsOneWidget);
      expect(find.text('آخر ما استمعت إليه'), findsOneWidget);
      expect(find.text('تلاوة الصباح'), findsWidgets);
      expect(
        find.textContaining('تُحسب الاستماعة بعد ٣٠ ثانية'),
        findsOneWidget,
      );
      expect(find.text('مسح الإحصاءات'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('بالإنجليزية وتقليل الحركة: يظهر فورًا بلا استثناء', (t) async {
      tallView(t);
      await t.pumpWidget(app(LocaleController.english, reducedMotion: true));
      await t.pump();
      expect(find.text('Most played'), findsOneWidget);
      expect(find.text('Recently played'), findsOneWidget);
      expect(find.text('Clear stats'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('فارغ: حالة فارغة صادقة بلا أرقام صفرية مضللة', (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: LocaleController.arabic,
          supportedLocales: LocaleController.supported,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: ListeningStatsView(
              summary: const ListeningSummary(
                totalPlays: 0,
                totalListenedSeconds: 0,
                listenedTrackCount: 0,
                lastPlayedMs: null,
              ),
              libraryCount: 40,
              mostPlayed: const [],
              recent: const [],
              onPlayRow: (_, __) {},
              onClear: () async {},
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('لا إحصاءات بعد'), findsOneWidget);
      expect(find.text('مسح الإحصاءات'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
