import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-05: المسجل كان بلا مستمع خطأ/معلومات وبلا فحص مساحة وبلا
/// رد على مكالمة تكتم الميكروفون، وأي فشل إيقاف كان يحذف التسجيل
/// كله. العقد: مستمعون يحفظون الجزئي، سقف حجم من المساحة المتاحة
/// قبل امتلاء القرص، إيقاف مؤقت عند كتم الميكروفون، وإنقاذ ملف
/// صالح المدة رغم فشل stop بدل حذفه.
void main() {
  final kotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  test('مستمعا خطأ ومعلومات وسقف حجم من المساحة المتاحة', () {
    expect(kotlin, contains('setOnErrorListener'));
    expect(kotlin, contains('setOnInfoListener'));
    expect(kotlin, contains('MEDIA_RECORDER_INFO_MAX_FILESIZE_REACHED'));
    expect(kotlin, contains('setMaxFileSize'));
    expect(kotlin, contains('StatFs'));
    expect(kotlin, contains('REC_NO_SPACE'));
  });

  test('مكالمة تكتم الميكروفون توقف التسجيل مؤقتًا وتُعلم Dart', () {
    expect(kotlin, contains('AudioRecordingCallback'));
    expect(kotlin, contains('registerAudioRecordingCallback'));
    expect(kotlin, contains('unregisterAudioRecordingCallback'));
    expect(kotlin, contains('isClientSilenced'));
    expect(kotlin, contains('MODE_IN_CALL'));
  });

  test('فشل الإيقاف ينقذ الجزئي ولا يحذف ملفًا فيه محتوى', () {
    // ملف بمدة معروفة يُنقذ حتى لو رمى stop.
    expect(kotlin, contains('salvaged'));
    // الحذف عند الفشل مقصور على ملف تافه الحجم لا محتوى فيه.
    expect(
      kotlin,
      isNot(
        contains(
          'if (!stopped.valid) {\n            try { File(stopped.path).delete()',
        ),
      ),
    );
  });

  test('حدثا الخطأ وامتلاء المساحة يصلان Dart كحفظ منتهٍ', () {
    expect(kotlin, contains('finalizeRecordingAfterFailure'));
    expect(kotlin, contains('"stopped:\$saved"'));
  });
}
