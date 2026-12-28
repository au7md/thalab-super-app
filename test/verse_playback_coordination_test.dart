import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/audio_channel_hub.dart';

/// R-06: استماع الآية داخل المصحف كان مشغّلًا رابعًا خارج أي
/// تنسيق: يخرج فوق الصوتيات والتلاوات، وتبدأ هي فوقه، والأذان
/// يوقفه باستئناف just_audio الخفي (`handleInterruptions`
/// الافتراضي) فيرجع وحده بعد الأذان. قرار أحمد: الأذان يوقف
/// سماع الآية نهائيًا، وباقي الصوتيات والتلاوات توقفه مؤقتًا
/// بلا استئناف تلقائي. العقد: مالك تشغيل واحد في
/// AudioChannelHub ('music'/'recitations'/'verse') + إعلان نية
/// بدء قبل أول صوت، وانقطاع يدوي بلا استئناف خفي في الآية
/// والصوتيات كما التلاوات (AUD-12).
void main() {
  final hub = AudioChannelHub.instance;
  final hubSrc = File('lib/features/music/audio_channel_hub.dart')
      .readAsStringSync();
  final readerSrc = File('lib/features/rafiq/quran_reader.dart')
      .readAsStringSync();
  final quranScreenSrc = File('lib/features/rafiq/quran_screen.dart')
      .readAsStringSync();
  final recitationsSrc = File('lib/features/rafiq/recitations_controller.dart')
      .readAsStringSync();
  final musicSrc = File('lib/features/music/music_controller.dart')
      .readAsStringSync();
  final musicPlaybackSrc = File(
    'lib/features/music/music_controller_playback.dart',
  ).readAsStringSync();
  final musicMediaSrc = File('lib/features/music/music_controller_media.dart')
      .readAsStringSync();
  final musicLibrarySrc = File(
    'lib/features/music/music_controller_library.dart',
  ).readAsStringSync();
  final musicSleepSrc = File('lib/features/music/music_controller_sleep.dart')
      .readAsStringSync();

  String segment(String src, String from, String to) {
    final start = src.indexOf(from);
    if (start < 0) throw StateError('غير موجود: $from');
    final end = src.indexOf(to, start);
    if (end <= start) throw StateError('غير موجود بعد $from: $to');
    return src.substring(start, end);
  }

  setUp(() => hub.mediaOwner = null);
  tearDown(() => hub.mediaOwner = null);

  test('الأذان يوقف سماع الآية نهائيًا لا مؤقتًا', () {
    expect(
      verseInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.pause,
        adhanActive: true,
        versePresent: true,
      ),
      VersePlaybackAction.stopFinal,
    );
    // حتى لو الآية موقوفة مؤقتًا وكارتها حاضر: الأذان ينهيها.
    expect(
      verseInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.unknown,
        adhanActive: true,
        versePresent: true,
      ),
      VersePlaybackAction.stopFinal,
    );
  });

  test('انقطاع غير الأذان يوقف الآية مؤقتًا بلا استئناف تلقائي', () {
    expect(
      verseInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.pause,
        adhanActive: false,
        versePresent: true,
      ),
      VersePlaybackAction.pauseNoResume,
    );
    // عودة التركيز لا تستأنف شيئًا أبدًا: الاستئناف بضغطة فقط.
    expect(
      verseInterruptionAction(
        begin: false,
        kind: PlaybackInterruptionKind.pause,
        adhanActive: false,
        versePresent: true,
      ),
      VersePlaybackAction.none,
    );
    expect(
      verseInterruptionAction(
        begin: false,
        kind: PlaybackInterruptionKind.pause,
        adhanActive: true,
        versePresent: true,
      ),
      VersePlaybackAction.none,
    );
    // خفض وحده لا يوقف (وسائط لا لعبة)، وبلا آية حاضرة لا فعل.
    expect(
      verseInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.duck,
        adhanActive: false,
        versePresent: true,
      ),
      VersePlaybackAction.none,
    );
    expect(
      verseInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.pause,
        adhanActive: true,
        versePresent: false,
      ),
      VersePlaybackAction.none,
    );
  });

  test('بدء صوتيات أو تلاوات يوقف الآية مؤقتًا، وبدؤها هي لا يوقفها', () {
    expect(
      verseOtherPlaybackAction('music'),
      VersePlaybackAction.pauseNoResume,
    );
    expect(
      verseOtherPlaybackAction('recitations'),
      VersePlaybackAction.pauseNoResume,
    );
    expect(verseOtherPlaybackAction('verse'), VersePlaybackAction.none);
    expect(verseOtherPlaybackAction(null), VersePlaybackAction.none);
  });

  test('انقطاع الصوتيات: عابر يستأنف وحده ما لم يملك غيرها التشغيل', () {
    expect(
      musicInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.pause,
        playingOrPending: true,
        resumePending: false,
        otherOwnsPlayback: false,
      ),
      MusicInterruptionAction.pauseResumeLater,
    );
    expect(
      musicInterruptionAction(
        begin: false,
        kind: PlaybackInterruptionKind.pause,
        playingOrPending: false,
        resumePending: true,
        otherOwnsPlayback: false,
      ),
      MusicInterruptionAction.resume,
    );
    // آية أو تلاوة بدأت أثناء المكالمة/الأذان: لا استئناف فوقها.
    expect(
      musicInterruptionAction(
        begin: false,
        kind: PlaybackInterruptionKind.pause,
        playingOrPending: false,
        resumePending: true,
        otherOwnsPlayback: true,
      ),
      MusicInterruptionAction.cancelPending,
    );
    // فقدان دائم بلا استئناف، وخفض لا يوقف، وإيقاف يدوي سابق
    // لا يخلق استئنافًا من العدم.
    expect(
      musicInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.unknown,
        playingOrPending: true,
        resumePending: false,
        otherOwnsPlayback: false,
      ),
      MusicInterruptionAction.pauseNoResume,
    );
    expect(
      musicInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.duck,
        playingOrPending: true,
        resumePending: false,
        otherOwnsPlayback: false,
      ),
      MusicInterruptionAction.none,
    );
    expect(
      musicInterruptionAction(
        begin: true,
        kind: PlaybackInterruptionKind.pause,
        playingOrPending: false,
        resumePending: false,
        otherOwnsPlayback: false,
      ),
      MusicInterruptionAction.none,
    );
  });

  test(
    'إعلان نية البدء يصل المستمعين وملكية الآية تُحرَّر بيدها فقط',
    () async {
      final intents = <String>[];
      final sub = hub.playbackIntents.listen(intents.add);
      hub.announcePlayback('music');
      hub.announcePlayback('recitations');
      await Future<void>.delayed(Duration.zero);
      expect(intents, ['music', 'recitations']);
      await sub.cancel();

      hub.claimMedia('verse');
      expect(hub.mediaOwner, 'verse');
      hub.releaseMedia('music');
      expect(hub.mediaOwner, 'verse', reason: 'غير المالك لا يحرر ملكية الآية');
      hub.releaseMedia('verse');
      expect(hub.mediaOwner, isNull);
    },
  );

  test('أفعال السماعة والقفل لا تبدأ صوتيات ولا تلاوات فوق الآية', () {
    expect(playbackMediaActionAllowed('verse', 'music'), isFalse);
    expect(playbackMediaActionAllowed('verse', 'recitations'), isFalse);
    expect(playbackMediaActionAllowed('music', 'music'), isTrue);
    expect(playbackMediaActionAllowed('recitations', 'music'), isFalse);
    expect(playbackMediaActionAllowed(null, 'music'), isTrue);
    expect(
      musicMediaSrc,
      contains('playbackMediaActionAllowed'),
      reason: 'فحص المالك وحده كان يمرر أفعال الصوتيات أثناء الآية',
    );
  });

  test('مشغّل الآية بلا استئناف خفي والقارئ يستمع للتنسيق المركزي', () {
    expect(
      readerSrc,
      contains('AudioPlayer(handleInterruptions: false)'),
      reason: 'الافتراضي يستأنف وحده بعد الأذان خلاف قرار أحمد',
    );
    expect(
      quranScreenSrc,
      contains("import 'package:audio_session/audio_session.dart';"),
    );
    expect(
      quranScreenSrc,
      contains("import '../music/audio_channel_hub.dart';"),
    );
    expect(readerSrc, contains('mediaOwnerChanges.listen'));
    expect(readerSrc, contains('playbackIntents.listen'));
    expect(readerSrc, contains('interruptionEventStream.listen'));
    expect(readerSrc, contains('becomingNoisyEventStream.listen'));
    expect(
      readerSrc,
      contains("claimMedia('verse')"),
      reason: 'بدء الآية يملك التشغيل فيوقف الصوتيات والتلاوات',
    );
    expect(readerSrc, contains("releaseMedia('verse')"));
  });

  test('بدء الآية يفحص الأذان قبل التحميل وقبل التشغيل وبجيل محروس', () {
    final play = segment(
      readerSrc,
      'Future<void> _playVerseInstant(',
      'Future<void> _onInstantCompleted()',
    );
    final adhanChecks = '_instantAdhanActive()'.allMatches(play).length;
    expect(
      adhanChecks,
      greaterThanOrEqualTo(2),
      reason: 'أذان يبدأ أثناء تحميل الآية يجب أن يمنع خروجها فوقه',
    );
    expect(play, contains('generation != _instantGeneration'));
    expect(
      play.indexOf("claimMedia('verse')"),
      lessThan(play.indexOf('_instantPlayer.play()')),
      reason: 'الملكية قبل أول صوت فلا تداخل ولو لحظيًا',
    );
    expect(
      play,
      contains('_stopInstantListen(clear: true)'),
      reason: 'الأذان النشط عند البدء يوقف الآية نهائيًا',
    );
  });

  test('العودة من شاشة التلاوات لا تستأنف الآية إن بدأت تلاوة أو صوت آخر', () {
    final settings = segment(
      readerSrc,
      'Future<void> _openInstantRecitationSettings()',
      'Widget _buildInstantPlayerCard()',
    );
    expect(
      settings,
      contains('_instantAutoResumeBlocked'),
      reason: 'كان يرجع فيشغّل الآية فوق تلاوة بدأها المستخدم هناك',
    );
  });

  test('التلاوات تقف ويلغى استئنافها عند ملكية الآية كما الصوتيات', () {
    final owner = segment(
      recitationsSrc,
      'mediaOwnerChanges.listen',
      '_durationSub',
    );
    expect(owner, contains("owner == 'verse'"));
    // إزاحة المنسق الواحدة (AUD-07) تلغي الاستئناف المعلّق.
    expect(owner, contains('_pauseForCoordinator()'));
    final pauser = segment(
      recitationsSrc,
      'Future<void> _pauseForCoordinator()',
      'Future<void> _persist()',
    );
    expect(pauser, contains('_cancelPendingResume();'));
    final playItem = segment(
      recitationsSrc,
      'Future<void> playItem(',
      'void _syncVerseFromPosition(',
    );
    expect(
      playItem,
      contains("announcePlayback('recitations')"),
      reason: 'نية البدء قبل أول صوت توقف الآية بلا تداخل لحظي',
    );
    final toggle = segment(
      recitationsSrc,
      'Future<void> togglePlay()',
      'Future<void> seekBy(',
    );
    expect(toggle, contains("announcePlayback('recitations')"));
  });

  test('الصوتيات بلا استئناف خفي وإيقافها يلغي الاستئناف والنية المعلقة', () {
    expect(musicSrc, contains('handleInterruptions: false'));
    expect(
      musicSrc,
      contains("import 'package:audio_session/audio_session.dart';"),
    );
    expect(musicMediaSrc, contains('interruptionEventStream.listen'));
    expect(musicMediaSrc, contains('becomingNoisyEventStream.listen'));
    expect(musicLibrarySrc, contains('mediaOwnerChanges.listen'));
    final pause = segment(
      musicPlaybackSrc,
      'Future<void> pause() async {',
      'Future<void> stopAndClear()',
    );
    expect(
      pause,
      contains('_cancelPendingResume()'),
      reason: 'إيقاف الصوتيات لبدء آية/تلاوة يجب أن يلغي استئنافها وحده',
    );
    expect(
      pause,
      contains('_pendingAutoplayGen = 0'),
      reason: 'تحميل معلّق بنية تشغيل لا يخرج فوق الآية بعد اكتماله',
    );
    expect(musicPlaybackSrc, contains("announcePlayback('music')"));
    expect(
      musicSleepSrc,
      contains('_cancelPendingResume()'),
      reason: 'مؤقّت النوم أثناء انتظار استئناف لا يترك صوتًا يرجع بعده',
    );
    expect(hubSrc, contains('playbackIntents'));
  });

  test('الآية تسجل مقعدها في منسق AUD-07 وتطالب عند البدء', () {
    expect(
      quranScreenSrc,
      contains("import '../../core/audio_playback_coordinator.dart';"),
    );
    expect(readerSrc, contains('register('));
    expect(readerSrc, contains('AudioPlaybackOwner.verse'));
    expect(readerSrc, contains('unregister('));
    // بدء واستئناف صريح يطالبان قبل أول صوت، فيقف القاصّ
    // والمعاينة أيضًا لا الصوتيات والتلاوات وحدهما.
    expect(
      'claim(\n          AudioPlaybackOwner.verse'
              .allMatches(readerSrc)
              .length +
          'claim(\n      AudioPlaybackOwner.verse'.allMatches(readerSrc).length,
      greaterThanOrEqualTo(2),
    );
    final completed = segment(
      readerSrc,
      'Future<void> _onInstantCompleted()',
      'Future<void> _advanceInstantTo(',
    );
    expect(
      completed,
      contains('activeOwner'),
      reason: 'تكرار/انتقال الآية لا يتجاوز مشغّلًا أحدث أزاحها',
    );
    expect(
      recitationsSrc,
      isNot(contains('MusicController.instance.pause()')),
      reason: 'بدء التلاوة يمر بالمنسق فيوقف الآية والقاصّ والمعاينة',
    );
  });
}
