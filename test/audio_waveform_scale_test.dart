import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/audio_trim_logic.dart';

/// AUD-27: موجة القاص كانت مطبَّعة لذروة الملف نفسه، فملف خافت
/// ذروته ‎-40dBFS‎ يظهر بكامل الارتفاع كملف صاخب ويختفي خفوته.
/// المقياس ثابت بالديسيبل: ‎0dBFS‎ أعلى البطاقة و‎-60dBFS‎ قاعها،
/// مهما كانت ذروة الملف.
void main() {
  group('مقياس ديسيبل ثابت لارتفاع عمود الموجة', () {
    test('السعة الكاملة أعلى البطاقة والصمت قاعها', () {
      expect(trimWaveHeight(1), 1);
      expect(trimWaveHeight(0), 0);
    });

    test('كل ‎20dB‎ خفوتًا تنقص ثلث الارتفاع أينما وقعت', () {
      // ‎0.1‎ = ‎-20dBFS‎، و‎0.01‎ = ‎-40dBFS‎، و‎0.001‎ = ‎-60dBFS‎.
      expect(trimWaveHeight(0.1), closeTo(2 / 3, 1e-9));
      expect(trimWaveHeight(0.01), closeTo(1 / 3, 1e-9));
      expect(trimWaveHeight(0.001), closeTo(0, 1e-9));
      expect(
        trimWaveHeight(1) - trimWaveHeight(0.1),
        closeTo(trimWaveHeight(0.1) - trimWaveHeight(0.01), 1e-9),
      );
    });

    test('ملف خافت لا يبلغ ارتفاع ملف صاخب بنفس الشكل', () {
      // ذروة ‎-40dBFS‎ تبقى ثلث البطاقة، لا تُرفع لكاملها بالتطبيع.
      expect(trimWaveHeight(0.01), lessThan(0.5));
    });

    test('ما تحت القاع أو فوق السقف أو فاسد يُقيَّد بلا اختراع', () {
      expect(trimWaveHeight(0.0001), 0);
      expect(trimWaveHeight(2), 1);
      expect(trimWaveHeight(-0.5), 0);
      expect(trimWaveHeight(double.nan), 0);
    });
  });

  group('عقد القناة: سعة خام وفشل صريح', () {
    final tools = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/AudioStudioTools.kt',
    ).readAsStringSync();
    final main = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    final screen = File('lib/features/music/audio_trimmer_screen.dart')
        .readAsStringSync();

    test('Kotlin لا يطبّع لذروة الملف ولا يرفع الصمت لأرضية وهمية', () {
      expect(tools, isNot(contains('/ maxV')));
      expect(tools, isNot(contains('pow(0.75)')));
      expect(tools, isNot(contains('coerceIn(0.04')));
    });

    test('فشل حساب الموجة null صريح لا أصفار تلتبس بالصمت', () {
      expect(tools, contains('fun computeWaveform'));
      expect(tools, contains('): DoubleArray?'));
      expect(main, isNot(contains('List(bars) { 0.0 }')));
    });

    test('Dart لا يرفض موجة خافتة بعتبة ارتفاع ولا يبدّلها بمستوٍ', () {
      expect(screen, isNot(contains('v > 0.05')));
      expect(screen, isNot(contains('v > 0.13')));
      expect(screen, contains('trimWaveHeight'));
    });
  });
}
