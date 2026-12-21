import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'error_log.dart';

/// نتيجة حفظ ملف PDF على الجهاز.
class SavedPdf {
  const SavedPdf(this.file, {required this.inDownloads});

  final File file;

  /// true لو الملف اتكتب في مجلد Download العام (متاح للمستخدم مباشرة).
  final bool inDownloads;
}

/// اسم آمن داخل مجلد الحفظ: أي مكوّن مسار أو «..» يُسقط، فلا يكتب
/// الاسم خارج المجلد المقصود مهما جاء من المستدعي.
String safePdfFileName(String fileName) {
  final base = fileName.split(RegExp(r'[/\\]')).last.trim();
  final cleaned = base.replaceAll(RegExp(r'[:*?"<>|]'), '_');
  if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
    return 'Thalab.pdf';
  }
  final withExt = cleaned.toLowerCase().endsWith('.pdf')
      ? cleaned
      : '$cleaned.pdf';
  // حد اسم الملف الشائع 255 بايت؛ الاسم العربي أطول بايتات من حروفه.
  if (withExt.length <= 100) return withExt;
  return '${withExt.substring(0, 96)}.pdf';
}

/// لا كتابة فوق ملف قائم: عند التصادم يُضاف _2، _3...
Future<File> _uniqueFile(Directory dir, String name) async {
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  var candidate = File('${dir.path}/$name');
  var n = 2;
  while (await candidate.exists()) {
    candidate = File('${dir.path}/${stem}_$n$ext');
    n++;
  }
  return candidate;
}

/// يحفظ ملف PDF في مجلد Download، ولو الوصول ممنوع (سكوبيد ستوريدج على
/// أندرويد 11+) يحفظه في مجلد التطبيق بدل ما العملية تفشل كلها.
Future<SavedPdf> savePdfToDevice(String fileName, Uint8List bytes) async {
  if (bytes.isEmpty) {
    throw ArgumentError.value(bytes.length, 'bytes', 'empty pdf');
  }
  final name = safePdfFileName(fileName);
  if (Platform.isAndroid) {
    try {
      final dl = Directory('/storage/emulated/0/Download');
      if (await dl.exists()) {
        final f = await _uniqueFile(dl, name);
        await f.writeAsBytes(bytes, flush: true);
        if (await f.length() == bytes.length) {
          return SavedPdf(f, inDownloads: true);
        }
      }
    } catch (e) {
      ErrorLog.instance.record(
        'pdf: save to Downloads failed',
        StackTrace.current,
        kind: 'media',
        where: 'pdf:save-downloads',
        errorType: '${e.runtimeType}',
      );
      // ممنوع الكتابة في Download: نكمل بمجلد التطبيق.
    }
  }

  Directory base;
  try {
    base =
        await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
  } catch (e) {
    ErrorLog.instance.record(
      'pdf: external dirs unavailable',
      StackTrace.current,
      kind: 'media',
      where: 'pdf:external-dir',
      errorType: '${e.runtimeType}',
    );
    base = await getApplicationDocumentsDirectory();
  }
  final dir = Directory('${base.path}/Thalab');
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  final f = await _uniqueFile(dir, name);
  await f.writeAsBytes(bytes, flush: true);
  return SavedPdf(f, inDownloads: false);
}
