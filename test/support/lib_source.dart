import 'dart:io';

/// يقرأ ملف Dart مع أجزائه (`part '...';`) كوحدة واحدة.
///
/// الشاشات الكبيرة اتفكّكت لمكتبة واحدة موزّعة على أجزاء؛ أي اختبار
/// بيفحص مصدرها لازم يقرأ الأجزاء كلها وإلا هيشوف نص ناقص.
String libSource(String path) {
  final src = File(path).readAsStringSync();
  final dir = path.substring(0, path.lastIndexOf('/') + 1);
  final parts = RegExp(r"part '([^']+)';")
      .allMatches(src)
      .map((m) => m.group(1)!)
      .toList();
  if (parts.isEmpty) return src;
  return [
    src,
    ...parts.map((p) => File(dir + p).readAsStringSync()),
  ].join('\n');
}
