// حارس سياسة الأخطاء: ممنوع ابتلاع صامت جديد من غير قرار، في
// Dart وKotlin معًا.
//
// الصور المحروسة:
// 1. `catch (_)` في Dart.
// 2. `catchError` بمعامل مهمل `(_) / (Object _)` في Dart — كان
//    خارج السياسة فابتلع فشل قنوات ومزامنات بلا أي أثر.
// 3. `catch (_: …)` في Kotlin — كان خارج السياسة بالكامل.
//
// كل موضع متبقٍ قرار موثّق: تنظيف/تحرير مورد قد يكون محرَّرًا
// أصلًا (release/stop/unregister/delete مؤقت)، حالة متوقعة
// (قناة أصلية غائبة، اهتزاز غير متاح، بدء خدمة ممنوع من الخلفية)،
// أو فشل التسجيل نفسه. المواضع ذات الجسم الحقيقي (قيمة افتراضية،
// رد للمستخدم، تخطي عمل) تُسجَّل: ErrorLog.recordSwallowed في
// Dart وLog.w في Kotlin، ولا تدخل خط الأساس.
//
// أي موضع صامت جديد بيكسر العدّ ويفشل الاختبار، فالقرار لازم
// يكون واعيًا. لما تحوّل موضعًا للتسجيل: قلّل الرقم هنا في نفس
// الكوميت. لما تضيف صامتًا جديدًا بقصد: زوّد الرقم واكتب السبب
// في وصف الـPR.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عدد `catch (_)` المتوقع لكل ملف Dart — خط الأساس الموثّق.
const Map<String, int> _silentCatches = <String, int>{
  // فشل التسجيل نفسه + سجل تالف يُحجر قبل الكتابة فوقه.
  'lib/core/error_log.dart': 2,
  'lib/features/media/gallery_screen_load.dart': 1,
  'lib/features/media/media_viewer_actions.dart': 1,
  'lib/features/more/vault2/vault2_actions_part.dart': 1,
  'lib/features/onboarding/onboarding_flow.dart': 1,
  // مسح صورة ويدجت محذوفة؛ يُعاد عند الدفع التالي.
  'lib/home_widgets/widget_snapshot_service.dart': 1,
};

/// عدد `catchError` الصامت المتوقع لكل ملف Dart.
const Map<String, int> _silentCatchErrors = <String, int>{
  // طابور التسجيل: فشل التسجيل لا يُسجَّل (حلقة لا نهائية).
  'lib/core/error_log.dart': 1,
};

/// عدد `catch (_: …)` المتوقع لكل ملف Kotlin: أجسام فارغة أو
/// تعليق فقط (تنظيف/تحرير/حالة متوقعة موثّقة عند كل موضع).
const Map<String, int> _silentKotlinCatches = <String, int>{
  'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt': 9,
  'android/app/src/main/kotlin/com/au7md/thalab_app/AudioForegroundService.kt':
      5,
  'android/app/src/main/kotlin/com/au7md/thalab_app/AudioStudioTools.kt':
      7, // +تحرير retriever عند فحص مدة
  'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt':
      21, // +تنظيف ملفات/تحرير مسجل
  // حذف ملف كاميرا مؤقت + تحرير المعرّف الصوتي + رد نتيجة
  // قد يكون رُدّ أصلًا عند الإلغاء/التدمير.
  'android/app/src/main/kotlin/com/au7md/thalab_app/NotesMediaChannel.kt': 11,
  'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgetUpdater.kt': 1,
  'android/app/src/main/kotlin/com/au7md/thalab_app/Vault2Picker.kt': 3,
};

Map<String, int> _countIn(String root, String extension, RegExp pattern) {
  final actual = <String, int>{};
  for (final entity in Directory(root).listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(extension)) continue;
    final n = pattern.allMatches(entity.readAsStringSync()).length;
    if (n > 0) actual[entity.path] = n;
  }
  return actual;
}

void _expectBaseline(
  Map<String, int> actual,
  Map<String, int> baseline,
  String label,
) {
  final added = <String>[];
  final removed = <String>[];
  for (final entry in actual.entries) {
    final expected = baseline[entry.key] ?? 0;
    if (entry.value > expected) {
      added.add('${entry.key}: ${entry.value} بدل $expected');
    } else if (entry.value < expected) {
      removed.add('${entry.key}: ${entry.value} بدل $expected');
    }
  }
  for (final key in baseline.keys) {
    if (!actual.containsKey(key)) removed.add('$key: اختفى');
  }
  expect(
    added,
    isEmpty,
    reason: '$label جديد من غير قرار:\n${added.join('\n')}',
  );
  expect(
    removed,
    isEmpty,
    reason:
        'عدد $label قل — قلّل الرقم هنا في نفس الكوميت:\n'
        '${removed.join('\n')}',
  );
}

void main() {
  test('مفيش catch (_) جديد برة خط الأساس', () {
    _expectBaseline(
      _countIn('lib', '.dart', RegExp(r'catch\s*\(\s*_\s*\)')),
      _silentCatches,
      'catch (_)',
    );
  });

  test('مفيش catchError صامت جديد برة خط الأساس', () {
    _expectBaseline(
      _countIn(
        'lib',
        '.dart',
        RegExp(r'catchError\s*\(\s*\(\s*(Object\s+)?_\s*\)'),
      ),
      _silentCatchErrors,
      'catchError صامت',
    );
  });

  test('مفيش catch (_:) صامت جديد في Kotlin برة خط الأساس', () {
    _expectBaseline(
      _countIn(
        'android/app/src/main/kotlin',
        '.kt',
        RegExp(r'catch\s*\(\s*_\s*:'),
      ),
      _silentKotlinCatches,
      'catch (_:) في Kotlin',
    );
  });
}
