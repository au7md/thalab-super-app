import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/recitations_controller.dart';

/// AUD-12: إلغاء استئناف الأذان لا يلغي استئناف just_audio.
/// المشغّل كان بالافتراضي `handleInterruptions: true`: الأذان
/// يطلب تركيزًا عابرًا فيوقف just_audio التلاوة داخليًا ويعلّم
/// `_playInterrupted` ليستأنف وحده عند عودة التركيز، بينما
/// المتحكم يملك استئنافًا ثانيًا (`_pausedForAdhan`) بمسح
/// دوري. أيّهما سبق حسم، وضغطة إلغاء الاستئناف أثناء الأذان
/// تمسح علم المتحكم وحده فلا تمنع استئناف just_audio، وإن
/// سبق الانقطاعُ المسحَ لم يُعلَّم `_pausedForAdhan` أصلًا
/// فضغطة المستخدم تشغّل فوق الأذان. العقد: مالك واحد —
/// المتحكم يتولى الانقطاع يدويًا (`handleInterruptions:
/// false` + audio_session)، وإلغاء الاستئناف يمسح العلمين.
void main() {
  final src = File('lib/features/rafiq/recitations_controller.dart')
      .readAsStringSync();
  final pubspec = File('pubspec.yaml').readAsStringSync();

  String segment(String from, String to) {
    final start = src.indexOf(from);
    if (start < 0) throw StateError('غير موجود: $from');
    final end = src.indexOf(to, start);
    if (end <= start) throw StateError('غير موجود بعد $from: $to');
    return src.substring(start, end);
  }

  RecitationInterruptionDecision decide({
    required bool begin,
    required RecitationInterruptionKind kind,
    bool playing = false,
    bool pausedForAdhan = false,
    bool resumePending = false,
  }) => recitationInterruptionDecision(
    begin: begin,
    kind: kind,
    playing: playing,
    pausedForAdhan: pausedForAdhan,
    resumePending: resumePending,
  );

  test('انقطاع عابر أثناء التشغيل يوقف ويستأنف لاحقًا بيد المتحكم', () {
    expect(
      decide(
        begin: true,
        kind: RecitationInterruptionKind.pause,
        playing: true,
      ),
      RecitationInterruptionDecision.pauseAndResumeLater,
    );
    expect(
      decide(
        begin: false,
        kind: RecitationInterruptionKind.pause,
        resumePending: true,
      ),
      RecitationInterruptionDecision.resume,
    );
  });

  test('انقطاع فوق إيقاف أذان معلّق يحجز الاستئناف حتى ينتهي الاثنان', () {
    // مكالمة أثناء انتظار انتهاء الأذان: لا يستأنف مسح الأذان
    // فوق المكالمة، وانتهاء المكالمة قبل الأذان يسلّم للمسح.
    expect(
      decide(
        begin: true,
        kind: RecitationInterruptionKind.pause,
        pausedForAdhan: true,
      ),
      RecitationInterruptionDecision.pauseAndResumeLater,
    );
    expect(
      decide(
        begin: false,
        kind: RecitationInterruptionKind.pause,
        pausedForAdhan: true,
        resumePending: true,
      ),
      RecitationInterruptionDecision.handToAdhanPoll,
    );
  });

  test('إيقاف يدوي سابق لا يخلق استئنافًا، وفقدان دائم لا يستأنف', () {
    expect(
      decide(begin: true, kind: RecitationInterruptionKind.pause),
      RecitationInterruptionDecision.none,
      reason: 'المستخدم أوقف بنفسه قبل الانقطاع فلا استئناف وحده',
    );
    expect(
      decide(
        begin: true,
        kind: RecitationInterruptionKind.unknown,
        playing: true,
      ),
      RecitationInterruptionDecision.pauseNoResume,
    );
    expect(
      decide(
        begin: false,
        kind: RecitationInterruptionKind.unknown,
        resumePending: true,
      ),
      RecitationInterruptionDecision.cancelPending,
    );
    expect(
      decide(begin: true, kind: RecitationInterruptionKind.duck, playing: true),
      RecitationInterruptionDecision.none,
      reason: 'الخفض وحده لا يوقف التلاوة كما كان افتراضيًا',
    );
    expect(
      decide(
        begin: false,
        kind: RecitationInterruptionKind.pause,
        playing: true,
        resumePending: true,
      ),
      RecitationInterruptionDecision.none,
      reason: 'المستخدم شغّل بنفسه فلا استئناف مكرر',
    );
  });

  test('المشغّل لا يعالج الانقطاع وحده والمتحكم يستمع بنفسه', () {
    expect(
      src,
      contains('AudioPlayer(handleInterruptions: false)'),
      reason: 'بلا هذا يبقى استئناف just_audio خفيًا لا يلغيه المستخدم',
    );
    expect(src, contains("import 'package:audio_session/audio_session.dart';"));
    expect(
      pubspec,
      contains('audio_session:'),
      reason: 'حزمة موجودة أصلًا في القفل عبر just_audio تُعلن مباشرة',
    );
    final hook = segment(
      'Future<void> _hookAudioSession()',
      'void _cancelPendingResume()',
    );
    expect(hook, contains('interruptionEventStream.listen'));
    expect(hook, contains('becomingNoisyEventStream.listen'));
    expect(
      src,
      contains('_hookAudioSession()'),
      reason: 'الاستماع يُربط عند تحميل المتحكم لا يبقى تعريفًا ميتًا',
    );
  });

  test('إلغاء الاستئناف بضغطة يمسح علمي الأذان والانقطاع معًا', () {
    final toggle = segment('Future<void> togglePlay()', 'Future<void> seekBy(');
    final cancelAt = toggle.indexOf('_resumeAfterInterruption');
    expect(
      cancelAt,
      greaterThan(0),
      reason: 'ضغطة أثناء انتظار الأذان يجب أن ترى استئناف الانقطاع أيضًا',
    );
    expect(
      cancelAt,
      lessThan(toggle.indexOf('if (loadingSource)')),
      reason: 'الإلغاء يسبق أي تشغيل فلا تخرج التلاوة فوق الأذان',
    );
    expect(toggle, contains('_cancelPendingResume();'));
    final helper = segment(
      'void _cancelPendingResume()',
      'Future<void> _onInterruption(',
    );
    expect(helper, contains('_pausedForAdhan = false;'));
    expect(helper, contains('_resumeAfterInterruption = false;'));
  });

  test('إيقاف صريح من القفل ومؤقّت نوم وموسيقى يلغي الاستئناف المعلّق', () {
    final media = segment(
      'void _onMediaAction(',
      'Future<void> stopMediaSession()',
    );
    expect(
      media,
      contains('_cancelPendingResume();'),
      reason: 'إيقاف القفل أثناء الانتظار لا يترك استئنافًا وحده',
    );
    final stop = segment(
      'Future<void> stopMediaSession()',
      'void _syncAdhanWatch()',
    );
    expect(stop, contains('_cancelPendingResume();'));
    final sleep = segment('void setSleepTimer(', 'Future<void> playItem(');
    expect(sleep, contains('_cancelPendingResume();'));
    final owner = segment('mediaOwnerChanges.listen', '_durationSub');
    expect(owner, contains('_pauseForCoordinator()'));
    // AUD-07: منطق الإزاحة استُخرج لموقف المنسق الواحد،
    // ومستمع مالك الجلسة يناديه نفسه.
    final pauser = segment(
      'Future<void> _pauseForCoordinator()',
      'Future<void> _load()',
    );
    expect(
      pauser,
      contains('_cancelPendingResume();'),
      reason: 'بدء الموسيقى أثناء انتظار استئناف يلغيه فلا صوتان معًا',
    );
  });

  test('مسح الأذان لا يستأنف فوق انقطاع جارٍ وانتهاء الانقطاع يفحص الأذان', () {
    final check = segment(
      'Future<void> _checkAdhan()',
      'Future<void> _saveResumeNow()',
    );
    expect(
      check,
      contains('_resumeAfterInterruption'),
      reason: 'انتهاء الأذان أثناء مكالمة لا يستأنف فوقها',
    );
    final handler = segment(
      'Future<void> _onInterruption(',
      'void _syncAdhanWatch()',
    );
    expect(
      handler,
      contains('_adhanActive()'),
      reason: 'عودة التركيز والأذان ما زال نشطًا تسلّم الاستئناف للمسح',
    );
    expect(handler, contains('_pausedForAdhan = true;'));
  });
}
