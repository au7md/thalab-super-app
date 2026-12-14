import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/document_scanner.dart';
import '../vault2/vault2_picker.dart';

/// ملفات «ماسح المستندات» على الجهاز: PDF ومصغّرة أول صفحة في
/// مستندات التطبيق. البيانات الوصفية وحدها تسافر في النسخة
/// الاحتياطية (قرار في document_scanner.dart)؛ هنا المسارات
/// تُبنى من الاسم الأساسي المحفوظ فقط.
class ScannerFiles {
  ScannerFiles._();

  static const MethodChannel _captureChannel =
      MethodChannel('com.au7md.thalab_app/scanner_capture');

  static Future<Directory> _scansDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/Thalab/scans');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<File?> pdfFileFor(ScanDocument doc) async {
    try {
      final dir = await _scansDir();
      final file = File('${dir.path}/${doc.pdfFileName}');
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  static Future<File?> thumbFileFor(ScanDocument doc) async {
    try {
      final dir = await _scansDir();
      final file = File('${dir.path}/thumbs/${doc.id}.jpg');
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  /// كتابة PDF ومصغّرته؛ يُرجع اسم الملف الأساسي المحفوظ.
  static Future<String> writeDocument({
    required String id,
    required String title,
    required Uint8List pdfBytes,
    required Uint8List? firstPageJpeg,
    required int createdAtMs,
  }) async {
    final dir = await _scansDir();
    final base = scanFileBaseName(title, fallbackMs: createdAtMs);
    var fileName = '$base.pdf';
    var file = File('${dir.path}/$fileName');
    if (await file.exists()) {
      fileName = '${base}_$createdAtMs.pdf';
      file = File('${dir.path}/$fileName');
    }
    await file.writeAsBytes(pdfBytes, flush: true);
    if (firstPageJpeg != null && firstPageJpeg.isNotEmpty) {
      final thumbs = Directory('${dir.path}/thumbs');
      if (!await thumbs.exists()) await thumbs.create(recursive: true);
      await File('${thumbs.path}/$id.jpg')
          .writeAsBytes(firstPageJpeg, flush: true);
    }
    return fileName;
  }

  static Future<void> deleteDocumentFiles(ScanDocument doc) async {
    try {
      final pdf = await pdfFileFor(doc);
      if (pdf != null) await pdf.delete();
    } catch (_) {}
    try {
      final thumb = await thumbFileFor(doc);
      if (thumb != null) await thumb.delete();
    } catch (_) {}
  }

  /// تصوير صفحة بكاميرا النظام. null = ألغى المستخدم.
  /// PlatformException بكود no_camera إن غاب تطبيق كاميرا.
  static Future<Uint8List?> capturePage() async {
    final path = await _captureChannel.invokeMethod<String>('capture');
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    try {
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } finally {
      try {
        await file.delete();
      } catch (_) {}
    }
  }

  /// اختيار صور صفحات من نافذة النظام القائمة (SAF).
  static Future<List<Uint8List>> pickPages() async {
    final picked = await Vault2Picker.pick(imagesOnly: true);
    final out = <Uint8List>[];
    try {
      for (final f in picked) {
        try {
          final bytes = await File(f.path).readAsBytes();
          if (bytes.isNotEmpty) out.add(bytes);
        } catch (_) {
          // صورة تعذّرت قراءتها تُتخطى؛ الشاشة تعلن إن نقص العدد.
        }
      }
    } finally {
      await Vault2Picker.cleanup(picked);
    }
    return out;
  }
}
