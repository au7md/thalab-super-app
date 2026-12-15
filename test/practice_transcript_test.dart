// Mu1 استوديو التدريب + Mu5 مكتب التفريغ اليدوي + مرحلة 4 دفعة 3
// (واجهات الموسيقى/المسجل على أساسيات التصميم).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/design/thalab_design.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/tool_organization.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/features/music/practice_transcript.dart';
import 'package:thalab_app/features/music/practice_transcript_screens.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

ThalabAudioTrack _track({
  String title = 'درس تجريبي',
  int duration = 600,
  String path = '/storage/emulated/0/Music/lesson.mp3',
}) =>
    ThalabAudioTrack(
      id: '42',
      title: title,
      subtitle: 'مجلد',
      folder: 'Music',
      path: path,
      durationSeconds: duration,
      dateAdded: 0,
      sourceType: 'device',
    );

void main() {
  group('Mu1 مقاطع التدريب', () {
    test('بناء صالح بمفتاح اسم/مدة بلا مسار وبلا معرّف جهاز', () {
      final seg = buildPracticeSegment(
        track: _track(),
        displayTitle: 'درس تجريبي',
        name: 'المقطع الصعب',
        startSeconds: 30,
        endSeconds: 75,
        speed: 0.75,
        bpm: 80,
        nowMs: 123,
      )!;
      expect(seg.lengthSeconds, 45);
      expect(seg.trackKey, practiceTrackKeyOf('درس تجريبي', 600));
      final encoded = encodePracticeSegments([seg]);
      expect(encoded, isNot(contains('/storage')));
      expect(encoded, isNot(contains('"42"')));
      expect(decodePracticeSegments(encoded).single.name, 'المقطع الصعب');
    });

    test('نطاقات غير صالحة تُرفض ولا تُحفظ', () {
      for (final (a, b) in [(75, 30), (30, 30), (-1, 30), (30, 601)]) {
        expect(
          buildPracticeSegment(
            track: _track(),
            displayTitle: 'درس',
            name: 'x',
            startSeconds: a,
            endSeconds: b,
          ),
          isNull,
          reason: '$a-$b',
        );
      }
      expect(
        buildPracticeSegment(
          track: _track(),
          displayTitle: 'درس',
          name: '  ',
          startSeconds: 0,
          endSeconds: 10,
        ),
        isNull,
      );
    });

    test('حلقة A–B ترجع عند B لا قبله', () {
      final seg = buildPracticeSegment(
        track: _track(),
        displayTitle: 'درس',
        name: 'x',
        startSeconds: 30,
        endSeconds: 75,
      )!;
      expect(seg.shouldLoopBack(74), isFalse);
      expect(seg.shouldLoopBack(75), isTrue);
      expect(seg.shouldLoopBack(90), isTrue);
    });

    test('فكّ متسامح وسقف واستبدال بالمعرّف', () {
      expect(decodePracticeSegments('not json'), isEmpty);
      expect(decodePracticeSegments('{"a":1}'), isEmpty);
      expect(
        decodePracticeSegments('[{"n":"","k":"x","a":0,"b":5},42]'),
        isEmpty,
      );
      var list = <PracticeSegment>[];
      for (var i = 0; i < practiceSegmentsCap + 5; i++) {
        list = upsertPracticeSegment(
          list,
          buildPracticeSegment(
            track: _track(),
            displayTitle: 'درس',
            name: 'مقطع $i',
            startSeconds: 0,
            endSeconds: 10,
            nowMs: i,
          )!,
        );
      }
      expect(list.length, practiceSegmentsCap);
      expect(list.first.name, 'مقطع ${practiceSegmentsCap + 4}');
    });

    test('حلّ المقطع على مكتبة الجهاز بالاسم/المدة فقط', () {
      final seg = buildPracticeSegment(
        track: _track(),
        displayTitle: 'درس تجريبي',
        name: 'x',
        startSeconds: 0,
        endSeconds: 10,
      )!;
      final otherDevice = _track(path: '/other/device/lesson.mp3');
      expect(
        resolvePracticeTrack(seg, [otherDevice], (t) => t.title)?.path,
        '/other/device/lesson.mp3',
      );
      expect(resolvePracticeTrack(seg, const [], (t) => t.title), isNull);
    });

    test('المترونوم: مدى وفترة ونبضة مبرزة', () {
      expect(clampBpm(10), metronomeMinBpm);
      expect(clampBpm(999), metronomeMaxBpm);
      expect(metronomeIntervalMs(60), 1000);
      expect(metronomeIntervalMs(120), 500);
      expect(metronomeIsAccent(0), isTrue);
      expect(metronomeIsAccent(1), isFalse);
      expect(metronomeIsAccent(4), isTrue);
    });
  });

  group('Mu5 التفريغ اليدوي', () {
    TranscriptDoc doc() => const TranscriptDoc(
          trackKey: 'درس|600',
          trackTitle: 'درس',
          durationSeconds: 600,
        )
            .withLine(const TranscriptLine(startSeconds: 65, text: 'سطر ثانٍ'))
            .withLine(const TranscriptLine(startSeconds: 5, text: 'سطر أول'))
            .withLine(
                const TranscriptLine(startSeconds: 3725, text: 'خارج المدة'));

    test('أسطر مرتبة، نفس الثانية تستبدل، وخارج المدة يُرفض', () {
      final d = doc().withLine(
          const TranscriptLine(startSeconds: 5, text: 'سطر أول مصحح'));
      expect(d.lines.map((l) => l.startSeconds), [5, 65]);
      expect(d.lines.first.text, 'سطر أول مصحح');
      expect(d.lineIndexAt(4), -1);
      expect(d.lineIndexAt(5), 0);
      expect(d.lineIndexAt(100), 1);
    });

    test('تصدير SRT قياسي بنهايات صادقة', () {
      final srt = transcriptToSrt(doc());
      expect(srt, contains('1\n00:00:05,000 --> 00:01:05,000\nسطر أول'));
      // آخر سطر: +3 ثوانٍ.
      expect(srt, contains('2\n00:01:05,000 --> 00:01:08,000\nسطر ثانٍ'));
      expect(srtTimestamp(3725), '01:02:05,000');
    });

    test('تصدير نص بأختام، وحذف سطر، وفكّ متسامح', () {
      expect(transcriptToPlainText(doc()), '[00:05] سطر أول\n[01:05] سطر ثانٍ');
      final d = doc().withoutLine(5);
      expect(d.lines.single.startSeconds, 65);
      expect(decodeTranscripts('junk'), isEmpty);
      final round = decodeTranscripts(encodeTranscripts([doc()]));
      expect(round.single.lines.length, 2);
      // وثيقة فارغة لا تُحفظ.
      expect(
        encodeTranscripts(const [
          TranscriptDoc(trackKey: 'x|1', trackTitle: 'x', durationSeconds: 1),
        ]),
        '[]',
      );
    });

    test('بطاقات مراجعة: دمج بلا تكرار وبطاقات قائمة محفوظة', () {
      final existing = jsonEncode([
        {'front': 'سؤال قديم', 'back': 'جواب', 'known': true},
      ]);
      final merged = mergeTranscriptFlashcards(
        existing,
        doc(),
        frontOf: (l) => 'درس عند ${l.startSeconds}',
      );
      expect(merged.added, 2);
      final cards = jsonDecode(merged.encoded) as List;
      expect(cards.length, 3);
      expect(cards.first['known'], isTrue);
      final again = mergeTranscriptFlashcards(
        merged.encoded,
        doc(),
        frontOf: (l) => 'درس عند ${l.startSeconds}',
      );
      expect(again.added, 0);
      // بطاقات مشوّهة لا تُمسح صامتًا.
      final broken =
          mergeTranscriptFlashcards('not json', doc(), frontOf: (l) => 'x');
      expect(broken.added, 0);
      expect(broken.encoded, 'not json');
    });
  });

  test('قرار النسخة: التعريفات والنصوص تدخل، الصوت والمسارات لا', () async {
    expect(isBackupSecretKey(practiceSegmentsPrefsKey), isFalse);
    expect(isBackupSecretKey(transcriptsPrefsKey), isFalse);
    final seg = buildPracticeSegment(
      track: _track(),
      displayTitle: 'درس تجريبي',
      name: 'صعب',
      startSeconds: 0,
      endSeconds: 10,
    )!;
    SharedPreferences.setMockInitialValues(<String, Object>{
      practiceSegmentsPrefsKey: encodePracticeSegments([seg]),
      transcriptsPrefsKey: encodeTranscripts([
        const TranscriptDoc(
          trackKey: 'درس|600',
          trackTitle: 'درس',
          durationSeconds: 600,
          lines: [TranscriptLine(startSeconds: 5, text: 'نص المستخدم')],
        ),
      ]),
    });
    final prefs = await SharedPreferences.getInstance();
    final snap = backupSnapshotPrefs(prefs);
    expect(snap[practiceSegmentsPrefsKey], isA<String>());
    expect(snap[transcriptsPrefsKey], isA<String>());
    expect(snap.toString(), isNot(contains('/storage')));
  });

  test('السجل: الركنان يصلان للبحث والمفضلة بالعربية والإنجليزية', () {
    final practice = MoreRegistry.byId('practice_studio');
    final transcript = MoreRegistry.byId('transcript_desk');
    expect(practice, isNotNull);
    expect(transcript, isNotNull);
    expect(practice!.matches('مترونوم'), isTrue);
    expect(practice.matches('metronome'), isTrue);
    expect(practice.matches('استوديو التدريب'), isTrue);
    expect(transcript!.matches('تفريغ'), isTrue);
    expect(transcript.matches('srt'), isTrue);
    expect(transcript.matches('transcript'), isTrue);
    // المفضلة/الأخيرة تعمل بالمعرّف نفسه كسائر أركان السجل.
    expect(
      ToolOrganization.isFavorite(const ['practice_studio'], 'practice_studio'),
      isTrue,
    );
    expect(
      ToolOrganization.normalizeRecents(
          const ['transcript_desk', 'practice_studio']),
      ['transcript_desk', 'practice_studio'],
    );
  });

  test('زجاج عائم: صبغة كثيفة والتباين العالي معتم كامل', () {
    expect(ThalabGlassBar.glassAlpha(false), ThalabGlass.tintAlphaLight);
    expect(ThalabGlassBar.glassAlpha(true), ThalabGlass.tintAlphaDark);
    expect(ThalabGlassBar.glassAlpha(false, highContrast: true), 1.0);
    expect(ThalabGlassBar.glassAlpha(true, highContrast: true), 1.0);
    expect(ThalabTouch.min, 48);
  });

  testWidgets('شاشة التدريب: عربي داكن وإنجليزي فاتح بحالات صريحة',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Future<void> pump(Locale locale, ThemeData theme) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          locale: locale,
          supportedLocales: LocaleController.supported,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const PracticeStudioScreen(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      // رسالة خطوط النظام العابرة تُفرَّغ قبل نهاية الاختبار.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump();
    }

    await pump(const Locale('ar'), ThalabTheme.darkTheme);
    expect(find.text('استوديو التدريب'), findsWidgets);
    expect(find.textContaining('المترونوم نبضة مولّدة'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pump(const Locale('en'), ThalabTheme.lightTheme);
    expect(find.text('Practice Studio'), findsWidgets);
    expect(find.textContaining('no automatic'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('مكتب التفريغ يعلن أنه يدوي بلا تفريغ تلقائي', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThalabTheme.lightTheme,
        locale: const Locale('ar'),
        supportedLocales: LocaleController.supported,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const TranscriptDeskScreen(),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    expect(find.text('مكتب التفريغ اليدوي'), findsWidgets);
    expect(find.textContaining('لا تفريغ تلقائي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
