import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// نتيجة حفظ ملف PDF على الجهاز.
class SavedPdf {
  const SavedPdf(this.file, {required this.inDownloads});

  final File file;

  /// true لو الملف اتكتب في مجلد Download العام (متاح للمستخدم مباشرة).
  final bool inDownloads;
}

/// يحفظ ملف PDF في مجلد Download، ولو الوصول ممنوع (سكوبيد ستوريدج على
/// أندرويد 11+) يحفظه في مجلد التطبيق بدل ما العملية تفشل كلها.
Future<SavedPdf> savePdfToDevice(String fileName, Uint8List bytes) async {
  if (Platform.isAndroid) {
    try {
      final dl = Directory('/storage/emulated/0/Download');
      if (await dl.exists()) {
        final f = File('${dl.path}/$fileName');
        await f.writeAsBytes(bytes, flush: true);
        if (await f.length() == bytes.length) {
          return SavedPdf(f, inDownloads: true);
        }
      }
    } catch (_) {
      // ممنوع الكتابة في Download: نكمل بمجلد التطبيق.
    }
  }

  Directory base;
  try {
    base = await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
  } catch (_) {
    base = await getApplicationDocumentsDirectory();
  }
  final dir = Directory('${base.path}/Thalab');
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  final f = File('${dir.path}/$fileName');
  await f.writeAsBytes(bytes, flush: true);
  return SavedPdf(f, inDownloads: false);
}
