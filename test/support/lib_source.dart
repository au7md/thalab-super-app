import 'dart:io';

/// يقرأ ملف Dart مع أجزائه (`part '...';`) كوحدة واحدة.
///
/// الشاشات الكبيرة اتفكّكت لمكتبة واحدة موزّعة على أجزاء؛ أي اختبار
/// بيفحص مصدرها لازم يقرأ الأجزاء كلها وإلا هيشوف نص ناقص. ولو الملف
/// نفسه جزء (`part of`) بيقرأ المكتبة الأم كلها.
String libSource(String path) {
  final dir = path.substring(0, path.lastIndexOf('/') + 1);
  var root = path;
  var src = File(path).readAsStringSync();
  final own = RegExp(r"^part of '([^']+)';", multiLine: true).firstMatch(src);
  if (own != null) {
    root = dir + own.group(1)!;
    src = File(root).readAsStringSync();
  }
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
