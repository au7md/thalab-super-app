import 'dart:io';

/// يقرأ ملف Dart مع أجزائه (`part '...';`) كوحدة واحدة.
///
/// الشاشات الكبيرة اتفكّكت لمكتبة واحدة موزّعة على أجزاء؛ أي اختبار
/// بيفحص مصدرها لازم يقرأ الأجزاء كلها وإلا هيشوف نص ناقص.
///
/// الملف اللي هو نفسه `part of` بيتقرأ لوحده — الاختبارات اللي بتقصد
/// جزءًا بعينه ما تتأثرش بباقي المكتبة.
String libSource(String path) {
  final src = File(path).readAsStringSync();
  if (RegExp(r"^part of '", multiLine: true).hasMatch(src)) return src;
  final dir = path.substring(0, path.lastIndexOf('/') + 1);
  final parts = RegExp(
    r"^part '([^']+)';",
    multiLine: true,
  ).allMatches(src).map((m) => m.group(1)!).toList();
  if (parts.isEmpty) return src;
  return [
    src,
    ...parts.map((p) => File(dir + p).readAsStringSync()),
  ].join('\n');
}
