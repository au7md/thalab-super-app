import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/recording_logic.dart';

import 'support/lib_source.dart';

void main() {
  group('موجة حية من سعة حقيقية', () {
    test('الصمت عند الأرضية والكلام العادي ظاهر لا نقطة', () {
      expect(amplitudeToWaveLevel(0), waveFloorLevel);
      expect(amplitudeToWaveLevel(-10), waveFloorLevel);
      // سعة كلام عادية كانت بالمقياس الخطي 0.015-0.09 (نقاط جامدة).
      expect(amplitudeToWaveLevel(500), greaterThan(0.25));
      expect(amplitudeToWaveLevel(3000), greaterThan(0.55));
      expect(amplitudeToWaveLevel(10000), greaterThan(0.75));
      expect(amplitudeToWaveLevel(32767), 1.0);
      expect(amplitudeToWaveLevel(999999), 1.0);
    });

    test('المستوى متزايد مع السعة دائمًا', () {
      var prev = 0.0;
      for (final raw in [10, 50, 100, 300, 1000, 3000, 9000, 20000, 32767]) {
        final level = amplitudeToWaveLevel(raw);
        expect(level, greaterThanOrEqualTo(prev), reason: 'raw=$raw');
        prev = level;
      }
    });

    test('تنعيم: هجوم سريع وتحرير أبطأ بلا ارتعاش', () {
      final attack = smoothWaveLevel(0.1, 0.9);
      final release = smoothWaveLevel(0.9, 0.1);
      expect(attack, greaterThan(0.65));
      expect(release, greaterThan(0.55));
      expect(release, lessThan(0.9));
      expect(smoothWaveLevel(double.nan, double.nan), waveFloorLevel);
    });

    test('إزاحة الموجة في قائمة ثابتة الطول بلا رمي', () {
      final bars = List<double>.filled(4, waveFloorLevel);
      pushWaveLevel(bars, 0.5);
      pushWaveLevel(bars, 0.9);
      expect(bars.length, 4);
      expect(bars, [waveFloorLevel, waveFloorLevel, 0.5, 0.9]);
      pushWaveLevel(<double>[], 1);
    });
  });

  group('عدّاد التسجيل', () {
    test('أعشار حقيقية وساعات عند الحاجة', () {
      expect(formatRecordingElapsed(Duration.zero), '00:00.0');
      expect(
        formatRecordingElapsed(const Duration(milliseconds: 13810)),
        '00:13.8',
      );
      expect(
        formatRecordingElapsed(const Duration(milliseconds: 59999)),
        '00:59.9',
      );
      expect(
        formatRecordingElapsed(
          const Duration(seconds: 3661, milliseconds: 250),
        ),
        '1:01:01.2',
      );
      expect(
        formatRecordingElapsed(const Duration(milliseconds: -5)),
        '00:00.0',
      );
    });
  });

  group('اسم التسجيل الجديد', () {
    test('ينظّف الرموز والامتداد المكرر ولا يخترع اسمًا', () {
      expect(cleanRecordingName('  محاضرة / اليوم  '), 'محاضرة اليوم');
      expect(cleanRecordingName('تسجيلي.m4a'), 'تسجيلي');
      expect(cleanRecordingName('تسجيلي.MP3'), 'تسجيلي');
      expect(cleanRecordingName('اسم...'), 'اسم');
      expect(cleanRecordingName('   '), '');
      expect(cleanRecordingName('///'), '');
      expect(cleanRecordingName('a' * 100).length, 80);
    });
  });

  group('ناتج التحرير لا يُحفظ تالفًا', () {
    test('المدة المتوقعة لقص الأطراف وحذف المحدد', () {
      expect(
        expectedEditedDurationSec(mode: 'keep', total: 60, start: 10, end: 25),
        15,
      );
      expect(
        expectedEditedDurationSec(mode: 'cut', total: 60, start: 10, end: 25),
        45,
      );
    });

    test('مدة مجهولة أو بعيدة مرفوضة، وهامش إطارات مقبول', () {
      expect(
        editedDurationPlausible(expectedSec: 15, actualSec: null),
        isFalse,
      );
      expect(editedDurationPlausible(expectedSec: 15, actualSec: 0), isFalse);
      expect(editedDurationPlausible(expectedSec: 15, actualSec: 60), isFalse);
      expect(editedDurationPlausible(expectedSec: 15, actualSec: 14.6), isTrue);
      expect(
        editedDurationPlausible(expectedSec: 0.4, actualSec: 0.45),
        isTrue,
      );
    });

    test('AUD-20: سماح 10% له سقف فلا يمر ناتج طويل مقتطع', () {
      // تحت السقف تبقى النسبة كما هي: 40 ثانية سماحها 4.
      expect(editedDurationPlausible(expectedSec: 40, actualSec: 36.5), isTrue);
      expect(
        editedDurationPlausible(expectedSec: 40, actualSec: 35.5),
        isFalse,
      );
      // عند 50 ثانية يبلغ السماح سقفه 5 ثوانٍ ويقف عنده.
      expect(editedDurationPlausible(expectedSec: 50, actualSec: 45), isTrue);
      expect(
        editedDurationPlausible(expectedSec: 50, actualSec: 44.9),
        isFalse,
      );
      // ناتج ساعة ناقص 6 ثوانٍ كان يمر بسماح 360 ثانية؛ الآن مرفوض،
      // ونقص داخل السقف (4.5) ما زال مقبولًا لهامش الإطارات والتقريب.
      expect(
        editedDurationPlausible(expectedSec: 3600, actualSec: 3594),
        isFalse,
      );
      expect(
        editedDurationPlausible(expectedSec: 3600, actualSec: 3595.5),
        isTrue,
      );
      expect(
        editedDurationPlausible(expectedSec: 3600, actualSec: 3606),
        isFalse,
      );
    });

    test('العلامات تُعاد موضعتها بعد التحرير', () {
      expect(
        remapBookmarksAfterEdit(
          bookmarks: [2, 12, 24, 40],
          mode: 'keep',
          start: 10,
          end: 25,
        ),
        [2, 14],
      );
      expect(
        remapBookmarksAfterEdit(
          bookmarks: [2, 12, 24, 40],
          mode: 'cut',
          start: 10,
          end: 25,
        ),
        [2, 25],
      );
    });
  });

  group('عقود قسم التسجيل في المصدر', () {
    final recorder = libSource('lib/features/music/voice_recorder_screen.dart');
    final trimmer = libSource('lib/features/music/audio_trimmer_screen.dart');
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();

    test('العدّاد لا ينتظر قناة النظام والموجة بسعة خام', () {
      expect(recorder, contains("invokeMethod<int>('getAmplitude')"));
      expect(recorder, contains('amplitudeToWaveLevel(raw ?? 0)'));
      // AUD-06: العدّاد وساعة الإيقاف في RecorderController،
      // والشاشة تنبضه محليًا بلا انتظار رد القناة.
      expect(recorder, contains('_rec.refreshElapsed()'));
      final controller = File('lib/features/music/recorder_controller.dart')
          .readAsStringSync();
      expect(controller, contains('elapsed.value = elapsedNow'));
      expect(controller, contains('_elapsedBase + _stopwatch.elapsed'));
      // النبضة القديمة الجامعة خلف await لا تعود.
      expect(recorder, isNot(contains('invokeMethod<double>')));
      expect(kotlin, contains('result.success(amp.coerceIn(0, 32767))'));
    });

    test('الاسم يُطلب قبل أي كتابة ملف في الحفظ', () {
      final save = trimmer.substring(trimmer.indexOf('Future<void> _save()'));
      expect(
        save.indexOf('_askRecordingName(suggested)'),
        lessThan(save.indexOf("'exportToMusicFolder'")),
      );
      expect(
        save.indexOf('_askRecordingName(suggested)'),
        lessThan(save.indexOf("_runEdit(_working, 'keep'")),
      );
      expect(trimmer, contains('barrierDismissible: false'));
    });

    test('فشل ناتج التحرير لا يهدم جلسة المحرر', () {
      expect(trimmer, contains('final hadSession = _ready;'));
      expect(trimmer, contains('expectedDurationSec: expected'));
      expect(trimmer, contains('_editedOutputValid(out, _end - _start)'));
    });

    test('النظام يتحقق من التسجيل والناتج وعدّاد الإشعار حي', () {
      expect(kotlin, contains('"getAudioDurationMs" ->'));
      expect(kotlin, contains('.setUsesChronometer(!paused)'));
      expect(kotlin, contains('AudioStudioTools.durationMs(this, src, "")'));
      expect(kotlin, contains('ناتج التحرير غير صالح'));
      // صيغة المازج النظيفة لا صيغة المستخرج كما هي.
      expect(kotlin, contains('MediaFormat.createAudioFormat('));
      expect(kotlin, isNot(contains('muxer.addTrack(format)')));
    });
  });
}
