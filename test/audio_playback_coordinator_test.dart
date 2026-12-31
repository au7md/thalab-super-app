import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/audio_playback_coordinator.dart';

/// AUD-07: مشغلات just_audio بلا تنسيق شامل. الجرد الحي عند
/// ca38d2d خمسة مشغلات: الموسيقى (MusicController)، التلاوات
/// (RecitationsController)، الآية الفورية في المصحف
/// (quran_reader — مسار R-06 المتوازي، لا يُمس هنا)، قاصّ
/// الصوت، ومعاينة المسجل. التنسيق القائم جزئي: التلاوة توقف
/// الموسيقى صراحة، والموسيقى تخطف جلسة الوسائط فتوقف التلاوة
/// نفسها؛ لكن القاصّ والمعاينة يبدآن فوق التلاوة، وبدء
/// الموسيقى/التلاوة لا يوقف القاصّ/المعاينة، وإيقاف الموسيقى
/// أثناء تحميلها لا يلغي نية تشغيلها المعلّقة فترجع فوق
/// التلاوة. العقد: منسق واحد، آخر بادئ يفوز، والباقون إيقاف
/// مؤقت بلا استئناف تلقائي وإلغاء أي استئناف/نية معلّقة.
void main() {
  group('سلوك المنسق', () {
    test('المطالبة توقف الباقين لا نفسها وتعلن المالك', () async {
      final c = AudioPlaybackCoordinator();
      final paused = <AudioPlaybackOwner>[];
      for (final owner in AudioPlaybackOwner.values) {
        c.register(owner, () async => paused.add(owner));
      }
      final stillActive = await c.claim(AudioPlaybackOwner.trimmer);
      expect(stillActive, isTrue);
      expect(c.activeOwner, AudioPlaybackOwner.trimmer);
      expect(paused, contains(AudioPlaybackOwner.music));
      expect(paused, contains(AudioPlaybackOwner.recitations));
      expect(paused, contains(AudioPlaybackOwner.recorderPreview));
      expect(paused, isNot(contains(AudioPlaybackOwner.trimmer)));
    });

    test('آخر بادئ يفوز: مطالبة أحدث توقف السابق', () async {
      final c = AudioPlaybackCoordinator();
      var musicPauses = 0;
      var trimmerPauses = 0;
      c.register(AudioPlaybackOwner.music, () async => musicPauses++);
      c.register(AudioPlaybackOwner.trimmer, () async => trimmerPauses++);
      await c.claim(AudioPlaybackOwner.music);
      expect(musicPauses, 0);
      expect(trimmerPauses, 1);
      await c.claim(AudioPlaybackOwner.trimmer);
      expect(musicPauses, 1);
      expect(c.activeOwner, AudioPlaybackOwner.trimmer);
    });

    test('فشل إيقاف مالك لا يكسر المطالبة ولا يمنع إيقاف الباقين', () async {
      final c = AudioPlaybackCoordinator();
      var previewPaused = false;
      c.register(AudioPlaybackOwner.music, () async {
        throw StateError('pause failed');
      });
      c.register(
        AudioPlaybackOwner.recorderPreview,
        () async => previewPaused = true,
      );
      final stillActive = await c.claim(AudioPlaybackOwner.recitations);
      expect(stillActive, isTrue);
      expect(previewPaused, isTrue);
    });

    test('مطالبة أحدث أثناء الإيقاف تُبطل الأقدم ولا تُوقف هي', () async {
      final c = AudioPlaybackCoordinator();
      var trimmerPauses = 0;
      var reentered = false;
      c.register(AudioPlaybackOwner.recitations, () async {
        if (reentered) return;
        reentered = true;
        // المستخدم بدأ القاصّ أثناء مطالبة الموسيقى.
        await c.claim(AudioPlaybackOwner.trimmer);
      });
      c.register(AudioPlaybackOwner.trimmer, () async => trimmerPauses++);
      c.register(AudioPlaybackOwner.music, () async {});
      final stillActive = await c.claim(AudioPlaybackOwner.music);
      expect(stillActive, isFalse);
      expect(c.activeOwner, AudioPlaybackOwner.trimmer);
      expect(trimmerPauses, 0);
    });

    test('إلغاء التسجيل بمرجع مختلف لا يزيل، وبنفس المرجع يزيل', () async {
      final c = AudioPlaybackCoordinator();
      var pauses = 0;
      Future<void> pauser() async => pauses++;
      c.register(AudioPlaybackOwner.trimmer, pauser);
      c.unregister(AudioPlaybackOwner.trimmer, () async {});
      await c.claim(AudioPlaybackOwner.music);
      expect(pauses, 1);
      c.unregister(AudioPlaybackOwner.trimmer, pauser);
      await c.claim(AudioPlaybackOwner.recitations);
      expect(pauses, 1);
    });
  });

  group('عقد التوصيل', () {
    String read(String path) =>
        File(path)
            .readAsStringSync()
            .replaceAll(RegExp(r'\s+'), ' ')
            .replaceAll('( ', '(')
            .replaceAll(' )', ')');

    String segment(String src, String from, String to) {
      final start = src.indexOf(from);
      if (start < 0) throw StateError('غير موجود: $from');
      final end = src.indexOf(to, start);
      if (end <= start) throw StateError('غير موجود بعد $from: $to');
      return src.substring(start, end);
    }

    test('الموسيقى تطالب قبل التحميل وإيقافها يلغي نية معلّقة', () {
      final playback = read(
        'lib/features/music/music_controller_playback.dart',
      );
      final playOrder = segment(
        playback,
        'Future<void> _playOrderPos(',
        'Future<void> togglePlay()',
      );
      expect(
        playOrder.indexOf('claim(AudioPlaybackOwner.music'),
        lessThan(playOrder.indexOf('_loadTrackSource(')),
        reason: 'المطالبة قبل أول صوت لا بعده',
      );
      final toggle = segment(
        playback,
        'Future<void> togglePlay()',
        'Future<void> next(',
      );
      expect(toggle, contains('claim(AudioPlaybackOwner.music'));
      final pause = segment(
        playback,
        'Future<void> pause() async {',
        'Future<void> stopAndClear()',
      );
      expect(
        pause,
        contains('_pendingAutoplayGen = 0'),
        reason: 'إيقاف أثناء التحميل كان يرجع بالتشغيل فوق التلاوة',
      );
      final completed = segment(
        playback,
        'void _onCompleted() {',
        'Future<void> toggleShuffle()',
      );
      expect(
        completed,
        contains('activeOwner'),
        reason: 'تكرار/التالي لا يتجاوز مالكًا أحدث أزاح الموسيقى',
      );
      final controller = read('lib/features/music/music_controller.dart');
      expect(controller, contains('register(AudioPlaybackOwner.music'));
    });

    test('التلاوة تطالب بالمنسق لا بإيقاف الموسيقى وحده', () {
      final src = read('lib/features/rafiq/recitations_controller.dart');
      expect(
        src,
        isNot(contains('MusicController.instance.pause()')),
        reason: 'كل بدء/استئناف يمر بالمنسق فيوقف القاصّ والمعاينة أيضًا',
      );
      expect(src, contains('register(AudioPlaybackOwner.recitations'));
      expect(
        'claim(AudioPlaybackOwner.recitations'.allMatches(src).length,
        greaterThanOrEqualTo(4),
        reason: 'بدء واستئناف يدوي وانقطاع وأذان',
      );
      final pauser = segment(
        src,
        'Future<void> _pauseForCoordinator()',
        'Future<void> _persist()',
      );
      expect(pauser, contains('_cancelPendingResume()'));
      expect(pauser, contains('_gen++'));
    });

    test('الإذاعة تلغي التشغيل بعد فقدان الملكية أثناء تحميل المصدر', () {
      final src = read('lib/features/rafiq/religious_radio_player.dart');
      final play = segment(
        src,
        'static Future<void> _play(',
        'static Future<void> _setSource(',
      );
      final setSource = segment(
        src,
        'static Future<void> _setSource(',
        'static Future<void> _pause()',
      );
      expect(play, contains('await _setSource(station, intent)'));
      expect(play, contains('activeOwner'));
      expect(play, contains('intent != _playIntent'));
      expect(setSource, contains('await _player.setUrl(station.streamUrl)'));
      expect(setSource, contains('activeOwner'));
    });

    test('تذكير الإذاعة لا يحفظ فشل جدولة الإشعار', () {
      final schedule = read('lib/core/rafiq_notifications_schedule.dart');
      final library = read('lib/features/rafiq/religious_radio_library.dart');
      expect(
        schedule,
        contains('Future<bool> scheduleRadioProgramReminder('),
      );
      expect(library, contains('if (!scheduled)'));
      expect(library, contains('savedProgramReminders.remove(key)'));
    });

    test('القاصّ يسجل ويطالب قبل التشغيل وحلقته لا تتجاوز أحدث', () {
      final src = read('lib/features/music/audio_trimmer_screen.dart');
      expect(src, contains('register(AudioPlaybackOwner.trimmer'));
      expect(src, contains('unregister(AudioPlaybackOwner.trimmer'));
      final toggle = segment(src, 'void _togglePlay()', 'void _seekTo(');
      expect(
        toggle.indexOf('claim(AudioPlaybackOwner.trimmer'),
        lessThan(toggle.indexOf('_player.play()')),
      );
      expect(src, contains('activeOwner'));
    });

    test('معاينة المسجل تسجل وتطالب قبل التشغيل والفصل', () {
      final screen = read('lib/features/music/voice_recorder_screen.dart');
      expect(screen, contains('register(AudioPlaybackOwner.recorderPreview'));
      expect(screen, contains('unregister(AudioPlaybackOwner.recorderPreview'));
      final flow = read('lib/features/music/voice_recorder_flow_part.dart');
      final toggle = segment(
        flow,
        'Future<void> _togglePreview(',
        'Future<void> _openTrimmer(',
      );
      expect(
        toggle.indexOf('claim(AudioPlaybackOwner.recorderPreview'),
        lessThan(toggle.lastIndexOf('_preview.play()')),
      );
      final chapter = segment(
        flow,
        'Future<void> _seekToChapter(',
        'Future<void> _addChapterHere(',
      );
      expect(
        chapter.indexOf('claim(AudioPlaybackOwner.recorderPreview'),
        lessThan(chapter.indexOf('_preview.play()')),
      );
    });

    test('المنسق يوثق القاعدة ويترك مقعد الآية لمسار R-06', () {
      final src = read('lib/core/audio_playback_coordinator.dart');
      expect(src, contains('verse'));
      expect(src, contains('AUD-07'));
    });
  });
}
