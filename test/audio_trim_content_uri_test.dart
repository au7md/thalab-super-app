import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// AUD-18 (P2 من التدقيق الليلي): قاص الصوت كان يتجاهل content URI في
// التحويل/التصدير. Dart يرسل srcUri أصلًا، وحارس processAudioEdit يقبل
// مصدرًا برابط محتوى وحده، ومسار AAC المضغوط يحترمه — لكن تحويل Media3
// (غير AAC، وبديل فشل نسخ AAC) كان يبني Uri.fromFile من المسار وحده،
// فيفشل أي ملف لا يُقرأ بمساره (تخزين مقيّد) رغم أن رابطه صالح.
void main() {
  final tools = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AudioStudioTools.kt',
  ).readAsStringSync();
  final main = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  group('AUD-18 تحويل القاص يحترم content URI', () {
    test('transcodeToM4a يستقبل رابط المحتوى بجانب المسار', () {
      expect(tools, contains('inputUri: String'));
    });

    test('اختيار المصدر: ملف مقروء أولًا وإلا رابط المحتوى نفسه', () {
      // نفس قاعدة setExtractorSource/durationMs: المسار إن كان مقروءًا،
      // وإلا Uri.parse لرابط المحتوى — لا Uri.fromFile لمسار فارغ/محجوب.
      expect(
        tools,
        contains('fun mediaItemUri(inputPath: String, inputUri: String): Uri?'),
      );
      expect(tools, contains('Uri.parse(inputUri)'));
      expect(tools, isNot(contains('setUri(Uri.fromFile(File(input)))')));
    });

    test('بلا مسار مقروء وبلا رابط: فشل صريح لا تحويل أعمى', () {
      expect(tools, contains('mediaItemUri(inputPath, inputUri)'));
      expect(tools, contains('"الملف غير موجود"'));
    });

    test('المستدعيان في MainActivity يمرران srcUri للتحويل', () {
      final calls = 'AudioStudioTools.transcodeToM4a('.allMatches(main).length;
      expect(calls, 2);
      expect(
        'this, srcPath, srcUri, dstPath, startMs, endMs'
            .allMatches(main)
            .length,
        2,
      );
    });
  });
}
