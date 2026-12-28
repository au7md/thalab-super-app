import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// R-07: سباقات بدء ووقفة آيات التلاوات بلا فحص جيل كافٍ.
/// `_start` كان يفحص الجيل مرة واحدة بعد تحميل المصدر كله،
/// و`_startAyah` بلا جيل أصلًا: بدء أقدم بطيء يستطيع بعد بدء
/// أحدث أن يكتب `_playlistVerses` ويعيّن مصدر المشغّل ويقفز
/// ويشغّل فوق الأحدث. ووقفة ما بين الآيات كانت تنتظر ثم تبدأ
/// الآية التالية بلا فحص، فإيقاف صريح أو بدء آخر أثناء الوقفة
/// يُخطف. العقد: فحص جيل بعد كل انتظار في مسار البدء، وفحص
/// بعد الوقفة، وإبطال البدء المعلّق عند إيقاف صريح.
void main() {
  final src = File('lib/features/rafiq/recitations_controller.dart')
      .readAsStringSync();

  String segment(String from, String to) {
    final start = src.indexOf(from);
    if (start < 0) throw StateError('غير موجود: $from');
    final end = src.indexOf(to, start);
    if (end <= start) throw StateError('غير موجود بعد $from: $to');
    return src.substring(start, end);
  }

  int genChecks(String s) => 'gen != _gen'.allMatches(s).length;

  final start = segment('Future<void> _start(', 'Future<void> _startAyah(');
  final startAyah = segment(
    'Future<void> _startAyah(',
    'Future<void> togglePlay()',
  );
  final completed = segment(
    'Future<void> _onCompleted()',
    'void _saveResumeThrottled()',
  );
  final toggle = segment('Future<void> togglePlay()', 'Future<void> seekBy(');
  final playItem = segment(
    'Future<void> playItem(',
    'void _syncVerseFromPosition(',
  );

  test('البدء يفحص الجيل بعد كل انتظار لا مرة واحدة في الآخر', () {
    // بعد إيقاف الموسيقى، وبعد بدء الآيات، وبعد جلب ملف السورة
    // وفحص تنزيله وتعيين مصدره والقفز، وبعد السرعة وقبل التشغيل
    // الفعلي وبعده قبل حفظ الاستكمال.
    expect(
      genChecks(start),
      greaterThanOrEqualTo(7),
      reason: 'فحص وحيد بعد تحميل المصدر يترك البدء الأقدم يكتب فوق الأحدث',
    );
    final musicPause = start.indexOf('MusicController.instance.pause()');
    final firstCheck = start.indexOf('gen != _gen');
    expect(firstCheck, greaterThan(musicPause));
    expect(
      firstCheck,
      lessThan(start.indexOf('_startAyah(item')),
      reason: 'بدء أقدم لا يبدأ تحميل آياته بعد أن حلّ محله أحدث',
    );
    final setSpeed = start.indexOf('player.setSpeed');
    final play = start.indexOf('player.play()');
    expect(
      start.indexOf('gen != _gen', setSpeed),
      inInclusiveRange(setSpeed, play),
      reason: 'إلغاء أثناء ضبط السرعة لا يشغّل المصدر بعده',
    );
  });

  test('بدء الآيات يحمل الجيل ويفحصه في الحلقة وقبل تعيين المصدر', () {
    expect(
      src,
      contains('Future<void> _startAyah(RecitationItem item, int gen)'),
      reason: 'بلا جيل لا يستطيع بدء الآيات معرفة أنه صار قديمًا',
    );
    expect(
      genChecks(startAyah),
      greaterThanOrEqualTo(3),
      reason: 'فحص بعد انتظارات الملف وفي حلقة القائمة المتتابعة وقبل تعيينها',
    );
    final loop = startAyah.indexOf('for (final (surah, verse) in verses)');
    final setSource = startAyah.indexOf('player.setAudioSource');
    expect(
      startAyah.indexOf('gen != _gen', loop),
      inInclusiveRange(loop, setSource),
      reason: 'حلقة بطيئة قديمة لا تعيّن قائمتها فوق بدء أحدث',
    );
    expect(
      startAyah.lastIndexOf('gen != _gen'),
      lessThan(setSource),
      reason: 'آخر فحص قبل تعيين مصدر القائمة لا بعده فقط',
    );
  });

  test('وقفة ما بين الآيات تفحص الجيل بعد الانتظار قبل بدء التالية', () {
    final delay = completed.indexOf('Future<void>.delayed');
    expect(delay, greaterThan(0));
    final afterDelay = completed.substring(delay);
    final check = afterDelay.indexOf('gen != _gen');
    final nextStart = afterDelay.indexOf('_start(nextItem');
    expect(check, greaterThan(0), reason: 'الوقفة بلا فحص تخطف إيقافًا صريحًا');
    expect(check, lessThan(nextStart));
    expect(
      completed,
      contains('final gen = _gen;'),
      reason: 'الجيل يُلتقط عند اكتمال الآية قبل الوقفة',
    );
  });

  test('إيقاف صريح ومؤقّت نوم وموسيقى تبطل بدءًا أو وقفة معلّقة', () {
    final stop = segment(
      'Future<void> stopMediaSession()',
      'void _syncAdhanWatch()',
    );
    expect(stop, contains('_gen++;'));
    final sleep = segment('void setSleepTimer(', 'Future<void> playItem(');
    expect(sleep, contains('_gen++;'));
    final owner = segment('mediaOwnerChanges.listen', '_durationSub');
    expect(owner, contains('_pauseForCoordinator()'));
    // AUD-07: منطق الإزاحة استُخرج لموقف المنسق الواحد،
    // ومستمع مالك الجلسة يناديه نفسه.
    final pauser = segment(
      'Future<void> _pauseForCoordinator()',
      'Future<void> _load()',
    );
    expect(pauser, contains('_gen++;'));
  });

  test('ضغطة أثناء التحميل تلغي نية التشغيل ولا تشغّل مصدرًا قديمًا', () {
    expect(toggle, contains('if (loadingSource)'));
    final cancel = toggle.substring(toggle.indexOf('if (loadingSource)'));
    expect(cancel, contains('_gen++;'));
    expect(
      toggle,
      contains('_currentSourceReady'),
      reason: 'تشغيل بعد إلغاء قبل تعيين المصدر يعيد البدء لا مصدرًا سابقًا',
    );
    expect(start, contains('_currentSourceReady = false;'));
    expect(start, contains('_currentSourceReady = true;'));
  });

  test('ضغطتا تشغيل متتابعتان: الأخيرة تفوز لا الأبطأ حفظًا', () {
    expect(playItem, contains('final intent = ++_playIntent;'));
    expect(
      'intent != _playIntent'.allMatches(playItem).length,
      greaterThanOrEqualTo(2),
      reason: 'فحص بعد تحميل الإعدادات وبعد حفظ اختيار السورة/الآية',
    );
  });
}
