// عقود إصلاحات: أول ضغطة تشغيل، مقابض محرر التسجيل، وسرعة المعالجة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/audio_trim_logic.dart';

import 'support/lib_source.dart';

String _read(String path) => libSource(path);

void main() {
  group('أول ضغطة تشغيل', () {
    final playback = _read('lib/features/music/music_controller_playback.dart');
    final library = _read('lib/features/music/music_controller_library.dart');

    test('ضغطة أثناء التحميل تقلب النية ولا تعيد التحميل من الصفر', () {
      expect(playback, contains('_pendingAutoplayGen'));
      expect(playback, contains('_loadingGen == _playGen'));
      expect(playback, contains('loadingSource.value = true'));
      // موضع الاستئناف مع التحميل نفسه، بلا seek متسلسل قبل الصوت.
      expect(playback, contains('initialPosition: resumeAt'));
      expect(playback, isNot(contains('player.seek(resumeAt)')));
    });

    test('استعادة آخر جلسة لا تدهس تشغيل المستخدم', () {
      expect(library, contains('genAtStart'));
      expect(library, contains('current != null'));
      expect(library, contains('gen != _playGen'));
    });

    test('تحميل متجاوَز لا يجرّب رابطًا بديلًا فيجهض الأحدث', () {
      // أول ضغطة أثناء استعادة الجلسة كانت تتبادل الإجهاض معها
      // بتحميلات زائدة قبل أول صوت (حكم التجريبي 61).
      expect(playback, contains('PlayerInterruptedException'));
      expect(playback, contains('gen != _playGen) rethrow'));
      expect(playback, contains('gen: gen'));
      expect(library, contains('gen: gen'));
    });

    test('نية التشغيل تُرسل مع التحميل لا بعده', () {
      final early = playback.indexOf('unawaited(player.play()');
      final awaited = playback.indexOf('await loadFuture');
      expect(early, greaterThan(-1));
      expect(early, lessThan(awaited));
      // بشرط مطابقة السرعة/الحجم حتى لا يُسمَع بسرعة غير مطلوبة.
      expect(playback, contains('canEarlyPlay'));
    });
  });

  group('محرر التسجيل', () {
    final trimmer = _read('lib/features/music/audio_trimmer_screen.dart');

    test('التحديد الابتدائي الملف كله: مقبض عند كل طرف', () {
      // تمرير 0..1 ثانية افتراضيًا كان يلصق المقبضين معًا.
      expect(trimmer, contains('_loadWorking(_working);'));
      final w = 360.0;
      final sx = trimWaveX(0, total: 120, width: w);
      final ex = trimWaveX(120, total: 120, width: w);
      expect(sx, trimWaveInset);
      expect(ex, w - trimWaveInset);
      expect(ex - sx, greaterThan(w / 2));
    });

    test('الموجة في الخلفية ومخزنة، والجاهزية لا تنتظرها', () {
      expect(trimmer, contains('_waveCache'));
      expect(trimmer, matches(RegExp(r'unawaited\(\s*_fetchWave\(path\)')));
      expect(trimmer, isNot(contains('final wave = await _fetchWave(path);')));
    });

    test('لا seek لكل بكسل أثناء سحب المقابض أو المنزلقات', () {
      expect(trimmer, contains('_setStart(t, seek: false)'));
      expect(trimmer, contains('_setEnd(t, seek: false)'));
      expect(trimmer, contains('onChangeEnd'));
    });

    test('كارتا قص الأطراف وحذف المحدد فوق ضبط دقيق وأصغر', () {
      expect(
        trimmer.indexOf('l10n.trimmerKeep,'),
        lessThan(trimmer.indexOf('_buildFineTune(l10n)')),
      );
      expect(trimmer, contains('vertical: 10, horizontal: 10'));
      expect(trimmer, contains('size: 22'));
    });
  });

  test('زرا تشغيل وعشوائي مرفوعان: فراغ علوي أصغر', () {
    final build = _read('lib/features/music/music_studio_build.dart');
    final screen = _read('lib/features/music/music_studio_screen.dart');
    expect(build, contains('EdgeInsets.fromLTRB(16, 0, 16, 6)'));
    expect(screen, contains('SizedBox(height: 2)'));
  });
}
