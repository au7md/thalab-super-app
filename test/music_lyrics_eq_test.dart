// material_ui migration is blocked: see the note in lib/main.dart
// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/music/eq_logic.dart';
import 'package:thalab_app/features/music/lyrics_logic.dart';
import 'package:thalab_app/features/music/music_controller.dart';
import 'package:thalab_app/features/music/music_lyrics_eq_sheet.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);
  group('محلّل LRC', () {
    test('توقيتات بصيغ مختلفة: أعشار ومئات وألف ودقائق فوق ٥٩ وساعات', () {
      final p = parseLyrics(
        '[00:05.5]أ\n[00:10.25]ب\n[01:02.125]ج\n[75:00]د\n[1:02:03.5]هـ',
      );
      expect(p.synced, isTrue);
      expect(p.lines.map((l) => l.time), <Duration>[
        const Duration(milliseconds: 5500),
        const Duration(milliseconds: 10250),
        const Duration(milliseconds: 62125),
        const Duration(minutes: 75),
        const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 500),
      ]);
      expect(p.lines.map((l) => l.text), <String>['أ', 'ب', 'ج', 'د', 'هـ']);
    });

    test('ترويسة وصفية تُقرأ ولا تظهر سطرًا، و[Chorus] يبقى نصًا', () {
      final p = parseLyrics(
        '[ti:عنوان الملف]\n[ar:المؤدي]\n[al:ألبوم]\n[by:كاتب]\n'
        '[00:01]سطر\n[Chorus]\n[00:05]سطر آخر',
      );
      expect(p.title, 'عنوان الملف');
      expect(p.artist, 'المؤدي');
      expect(p.lines.map((l) => l.text), <String>[
        'سطر',
        '[Chorus]',
        'سطر آخر',
      ]);
    });

    test('offset موجب يقدّم الظهور وسالب يؤخّره، بلا نزول تحت الصفر', () {
      final early = parseLyrics('[offset:+500]\n[00:10]أ\n[00:20]ب');
      expect(early.lines.first.time, const Duration(milliseconds: 9500));
      final late = parseLyrics('[offset:-250]\n[00:10]أ\n[00:20]ب');
      expect(late.lines.first.time, const Duration(milliseconds: 10250));
      final floor = parseLyrics('[offset:+99999]\n[00:10]أ\n[00:20]ب');
      expect(floor.lines.first.time, Duration.zero);
    });

    test('توقيتات متعددة تتوسع، ووسوم كلمات محسّنة تُزال، وفاصل فارغ يبقى', () {
      final p = parseLyrics(
        '[00:10][01:20]<00:10.00>مكرر <00:11.00>هنا\n[00:30]\n[00:40]بعد الفاصل',
      );
      expect(p.lines.length, 4);
      expect(p.lines[0].text, 'مكرر هنا');
      expect(p.lines[1].time, const Duration(seconds: 80));
      expect(p.lines[1].text, 'مكرر هنا');
      expect(p.lines[2].text, isEmpty);
      expect(p.lines[2].time, const Duration(seconds: 30));
    });

    test('نص عادي: فواصل المقاطع تبقى والفراغات تُطوى، وغير متزامن', () {
      final p = parseLyrics('\n\nسطر أول\nسطر ثانٍ\n\n\n\nمقطع جديد\n\n');
      expect(p.synced, isFalse);
      expect(p.lines.map((l) => l.text), <String>[
        'سطر أول',
        'سطر ثانٍ',
        '',
        'مقطع جديد',
      ]);
      expect(p.lines.every((l) => l.time == null), isTrue);
    });

    test('توقيت عارض وحيد وسط نص لا يجعله متزامنًا، ووحيد وحده متزامن', () {
      final mixed = parseLyrics('مقدمة\n[00:30]يبدأ هنا\nبقية النص');
      expect(mixed.synced, isFalse);
      final single = parseLyrics('[00:30]سطر وحيد');
      expect(single.synced, isTrue);
    });

    test('BOM وCRLF لا يفسدان أول سطر', () {
      final p = parseLyrics('\uFEFF[00:01]أ\r\n[00:02]ب\r\n');
      expect(p.synced, isTrue);
      expect(p.lines.map((l) => l.text), <String>['أ', 'ب']);
    });

    test(
      'السطر النشط: قبل الأول -1، وعند التساوي الأخير، وبلا افتراض ترتيب',
      () {
        final lines = parseLyrics('[00:20]ب\n[00:10]أ\n[00:20]ب٢').lines;
        expect(activeLyricIndex(lines, const Duration(seconds: 5)), -1);
        expect(activeLyricIndex(lines, const Duration(seconds: 10)), 1);
        expect(activeLyricIndex(lines, const Duration(seconds: 25)), 2);
        expect(activeLyricIndex(const <LyricLine>[], Duration.zero), -1);
      },
    );
  });

  group('تخزين الكلمات وقرار النسخة الاحتياطية', () {
    test('ترميز/فكّ أمين، وفكّ متسامح مع التالف والنص الخام', () {
      final store = <String, TrackLyrics>{
        '42': const TrackLyrics(
          text: '[00:01]أ',
          sourceName: 'a.lrc',
          updatedMs: 7,
        ),
      };
      final back = decodeLyricsStore(encodeLyricsStore(store));
      expect(back['42']!.text, '[00:01]أ');
      expect(back['42']!.sourceName, 'a.lrc');
      expect(decodeLyricsStore('{مش json'), isEmpty);
      expect(decodeLyricsStore('[1]'), isEmpty);
      expect(decodeLyricsStore(null), isEmpty);
      final tolerant = decodeLyricsStore(
        '{"1":"نص خام","2":{"text":"  "},"3":5,"4":{"text":"صالح"}}',
      );
      expect(tolerant.keys, containsAll(<String>['1', '4']));
      expect(tolerant.length, 2);
    });

    test('الكلمات تدخل نسخة المستخدم لكن معرّفات المسارات تُجرَّد', () {
      // قرار موثّق في lyrics_logic/backup_prefs: كلمات مكتبة الجهاز
      // (معرّف رقمي) تُسترجع، وكلمات تسجيل داخلي (معرّفه مسار) لا تغادر.
      final value = encodeLyricsStore(<String, TrackLyrics>{
        '42': const TrackLyrics(text: 'كلمات مكتبة'),
        '/data/app/voice_recordings/rec.m4a': const TrackLyrics(
          text: 'كلمات تسجيل داخلي',
        ),
      });
      final sanitized = sanitizeAudioBackupValue(lyricsPrefsKey, value);
      final decoded = decodeLyricsStore(sanitized as String);
      expect(decoded.keys, <String>['42']);
      expect(isBackupSecretKey(lyricsPrefsKey), isFalse);
      expect(isBackupSecretKey(eqPrefsKey), isFalse);
    });

    test('تحقق النص واسم الملف ومرشّحا الجوار', () {
      expect(validateLyricsText('  \n '), 'empty');
      expect(validateLyricsText('x' * (maxLyricsChars + 1)), 'tooLarge');
      expect(validateLyricsText('[ti:فقط ترويسة]'), 'empty');
      expect(validateLyricsText('نص'), isNull);
      expect(isLyricsFileName('Song.LRC'), isTrue);
      expect(isLyricsFileName('notes.txt'), isTrue);
      expect(isLyricsFileName('song.mp3'), isFalse);
      expect(siblingLyricsPaths('/Music/a.b/song.name.mp3'), <String>[
        '/Music/a.b/song.name.lrc',
        '/Music/a.b/song.name.txt',
      ]);
      expect(siblingLyricsPaths('song'), <String>['song.lrc', 'song.txt']);
    });
  });

  group('المعادل: إعدادات وضبطات على نطاقات الجهاز', () {
    test('فكّ إعدادات متسامح ويقصّ الكسب لسقف الأمان', () {
      expect(decodeEqSettings(null).enabled, isFalse);
      expect(decodeEqSettings('{تالف').gainsDb, isEmpty);
      final s = decodeEqSettings('{"enabled":true,"gainsDb":[3,-99,"x",null]}');
      expect(s.enabled, isTrue);
      expect(s.gainsDb, <double>[3, -eqGainSanityDb, 0, 0]);
      final round = decodeEqSettings(
        const EqSettings(enabled: true, gainsDb: <double>[1.5, -2]).encode(),
      );
      expect(round.gainsDb, <double>[1.5, -2]);
    });

    test('ضبطة الجهير ترفع المنخفض لا العالي، ومقصوصة لمدى الجهاز', () {
      // نطاقات نموذجية لجهاز بخمسة نطاقات — الحساب من التردد الفعلي.
      final freqs = <double>[60, 230, 910, 3600, 14000];
      final bass = eqPresetGains(EqPreset.bass, freqs, minDb: -15, maxDb: 15);
      expect(bass.first, greaterThan(3));
      expect(bass.last, 0);
      expect(
        bass,
        orderedEquals(<double>[...bass]..sort((a, b) => b.compareTo(a))),
      );
      final clipped = eqPresetGains(EqPreset.bass, freqs, minDb: -2, maxDb: 2);
      expect(clipped.every((g) => g >= -2 && g <= 2), isTrue);
      final flat = eqPresetGains(EqPreset.flat, freqs, minDb: -15, maxDb: 15);
      expect(flat, everyElement(0.0));
      final treble = eqPresetGains(
        EqPreset.treble,
        freqs,
        minDb: -15,
        maxDb: 15,
      );
      expect(treble.first, 0);
      expect(treble.last, greaterThan(3));
    });

    test('مطابقة الضبطة بهامش، وتعديل يدوي يكسرها', () {
      final freqs = <double>[60, 230, 910, 3600, 14000];
      final bass = eqPresetGains(EqPreset.bass, freqs, minDb: -15, maxDb: 15);
      expect(
        eqMatchesPreset(EqPreset.bass, bass, freqs, minDb: -15, maxDb: 15),
        isTrue,
      );
      final tweaked = <double>[...bass];
      tweaked[2] += 2;
      expect(
        eqMatchesPreset(EqPreset.bass, tweaked, freqs, minDb: -15, maxDb: 15),
        isFalse,
      );
      expect(
        eqMatchesPreset(
          EqPreset.bass,
          const <double>[0],
          freqs,
          minDb: -15,
          maxDb: 15,
        ),
        isFalse,
      );
    });

    test('تنسيق التردد والكسب', () {
      expect(formatEqFrequency(60), '60 Hz');
      expect(formatEqFrequency(1000), '1 kHz');
      expect(formatEqFrequency(2500), '2.5 kHz');
      expect(formatEqFrequency(14000), '14 kHz');
      expect(formatEqFrequency(0), '—');
      expect(formatEqGain(3), '+3.0 dB');
      expect(formatEqGain(-1.5), '-1.5 dB');
      expect(formatEqGain(0), '0.0 dB');
    });
  });

  group('واجهة الكلمات والمعادل', () {
    const track = ThalabAudioTrack(
      id: '42',
      title: 'مقطع اختبار',
      subtitle: 'مجلد',
      folder: 'مجلد',
      path: '/nonexistent/track.mp3',
      durationSeconds: 120,
      dateAdded: 0,
      sourceType: 'device',
    );

    Widget app(Widget home, Locale locale) => MaterialApp(
      theme: ThalabTheme.lightTheme,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: home),
    );

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      MusicController.instance.lyrics = <String, TrackLyrics>{};
    });
    tearDown(() {
      MusicController.instance.lyrics = <String, TrackLyrics>{};
    });

    testWidgets('كلمات متزامنة تظهر مع شارة التزامن ومصدر الملف (عربي)', (
      t,
    ) async {
      MusicController.instance.lyrics = <String, TrackLyrics>{
        '42': const TrackLyrics(
          text: '[ti:عنوان]\n[00:05]السطر الأول\n[00:10]السطر الثاني',
          sourceName: 'song.lrc',
        ),
      };
      await t.pumpWidget(
        app(
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showLyricsSheet(ctx, track),
              child: const Text('افتح'),
            ),
          ),
          const Locale('ar'),
        ),
      );
      await t.tap(find.text('افتح'));
      await t.pumpAndSettle();
      expect(find.text('الكلمات'), findsOneWidget);
      expect(find.text('متزامنة مع التشغيل'), findsOneWidget);
      expect(find.text('السطر الأول'), findsOneWidget);
      expect(find.text('السطر الثاني'), findsOneWidget);
      expect(find.textContaining('song.lrc'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('بلا كلمات: حالة فارغة صادقة وخيارا إرفاق (إنجليزي)', (
      t,
    ) async {
      await t.pumpWidget(
        app(
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showLyricsSheet(ctx, track),
              child: const Text('open'),
            ),
          ),
          const Locale('en'),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('No lyrics attached yet'), findsOneWidget);
      expect(
        find.textContaining('never fetches lyrics online'),
        findsOneWidget,
      );
      expect(find.text('From a .lrc or .txt file'), findsOneWidget);
      expect(find.text('Paste or write text'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('المعادل خارج أندرويد يقول غير متاح بلا منزلقات وهمية', (
      t,
    ) async {
      // بيئة الاختبار ليست أندرويد: لا نطاقات مخترعة أبدًا.
      expect(MusicController.instance.eqSupported, isFalse);
      await t.pumpWidget(
        app(
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showEqualizerSheet(ctx),
              child: const Text('eq'),
            ),
          ),
          const Locale('en'),
        ),
      );
      await t.tap(find.text('eq'));
      await t.pumpAndSettle();
      expect(find.text('Equalizer'), findsOneWidget);
      expect(
        find.text('The equalizer is not available on this device or system.'),
        findsOneWidget,
      );
      expect(find.byType(Slider), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    test('حفظ كلمات المتحكم يتحقق ويرفض الفارغ', () async {
      final c = MusicController.instance;
      expect(await c.setLyrics(track, '   '), 'empty');
      expect(c.hasLyrics('42'), isFalse);
      expect(await c.setLyrics(track, '[00:01]أ\n[00:02]ب'), isNull);
      expect(c.hasLyrics('42'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(lyricsPrefsKey);
      expect(jsonDecode(raw!), isA<Map<dynamic, dynamic>>());
      await c.removeLyrics(track);
      expect(c.hasLyrics('42'), isFalse);
      expect(prefs.getString(lyricsPrefsKey), isNull);
    });
  });
}
