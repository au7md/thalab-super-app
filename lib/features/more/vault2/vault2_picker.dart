import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/vault2_models.dart';
import '../../../core/error_log.dart';

/// ملف اختاره المستخدم من نافذة النظام (نسخة مؤقتة داخل كاش التطبيق).
class Vault2PickedFile {
  final String path;
  final String name;
  final String mime;
  final int size;

  const Vault2PickedFile({
    required this.path,
    required this.name,
    required this.mime,
    required this.size,
  });
}

/// نتيجة اختيار مفصّلة: الملفات المنسوخة وعدد ما تُخطّي
/// (فوق سقف العدد 100 أو فوق حد الحجم/الميزانية) حتى يُقال
/// للمستخدم بدل القص الصامت.
class Vault2PickResult {
  final List<Vault2PickedFile> files;
  final int skipped;
  const Vault2PickResult({required this.files, required this.skipped});
}

class Vault2PickerException implements Exception {
  final String message;

  /// كود الخطأ الأصلي (مثل too_large) حتى تترجم الواجهة السبب
  /// بدقة بدل رسالة عامة.
  final String? code;
  const Vault2PickerException(this.message, {this.code});

  @override
  String toString() => message;
}

/// اختيار الصور والملفات عبر نافذة أندرويد (SAF) بدون أي صلاحية تخزين.
class Vault2Picker {
  Vault2Picker._();

  static const MethodChannel _channel = MethodChannel(
    'com.au7md.thalab_app/vault2_picker',
  );

  static Future<List<Vault2PickedFile>> pick({
    required bool imagesOnly,
    bool multiple = true,
    String? mimeType,
    int? maxBytes,
    int? maxTotalBytes,
  }) async => (await pickDetailed(
    imagesOnly: imagesOnly,
    multiple: multiple,
    mimeType: mimeType,
    maxBytes: maxBytes,
    maxTotalBytes: maxTotalBytes,
  )).files;

  static Future<Vault2PickResult> pickDetailed({
    required bool imagesOnly,
    bool multiple = true,
    String? mimeType,
    int? maxBytes,
    int? maxTotalBytes,
  }) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('pick', {
        // mimeType صريح (مثل audio/* لاستيراد صوت أذان) يتقدّم على
        // imagesOnly؛ القناة الأصلية تمرّره كما هو لنافذة النظام.
        'mime': mimeType ?? (imagesOnly ? 'image/*' : '*/*'),
        'multiple': multiple,
        // سقف حجم اختياري يفرضه الطرف الأصلي قبل النسخ وأثناءه،
        // حتى لا يبتلع ملف ضخم الكاش قبل أن يرفضه Dart.
        if (maxBytes != null) 'maxBytes': maxBytes,
        // ميزانية إجمالية لنسخ الاختيار كله في الكاش، فوق
        // حد الملف الواحد: 100 ملف × 40MB كانت تملأ الجهاز.
        if (maxTotalBytes != null) 'maxTotalBytes': maxTotalBytes,
      });
      // العقد الحالي خريطة {files, skipped}؛ قائمة خام
      // (طرف أصلي أقدم) تُقرأ كما هي بلا متخطى.
      final List<dynamic> entries;
      var skipped = 0;
      if (raw is Map) {
        entries = (raw['files'] as List<dynamic>?) ?? const <dynamic>[];
        skipped = (raw['skipped'] as num?)?.toInt() ?? 0;
      } else if (raw is List) {
        entries = raw;
      } else {
        entries = const <dynamic>[];
      }
      final out = <Vault2PickedFile>[];
      for (final e in entries) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final path = '${m['path'] ?? ''}';
        if (path.isEmpty) continue;
        out.add(
          Vault2PickedFile(
            path: path,
            name: '${m['name'] ?? vaultL10n().vaultKindFile}',
            mime: '${m['mime'] ?? ''}',
            size: (m['size'] as num?)?.toInt() ?? 0,
          ),
        );
      }
      return Vault2PickResult(files: out, skipped: skipped);
    } on MissingPluginException {
      throw Vault2PickerException(vaultL10n().vaultPickerUnavailable);
    } on PlatformException catch (e) {
      throw Vault2PickerException(
        e.message ?? vaultL10n().vaultPickerOpenFailed,
        code: e.code,
      );
    }
  }

  /// مسح أي نسخ استيراد صريحة متبقية من جلسة قُتلت في المنتصف.
  static Future<void> sweepStale() async {
    try {
      final tmp = await getTemporaryDirectory();
      // مجلد الكاش الأصلي بجوار مجلد المؤقتات في أندرويد.
      final cache = Directory('${tmp.parent.path}/cache/vault2_import');
      if (await cache.exists()) await cache.delete(recursive: true);
      final alt = Directory('${tmp.path}/vault2_import');
      if (await alt.exists()) await alt.delete(recursive: true);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: temp cache clear failed',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:temp-cache-clear',
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// حذف النسخ المؤقتة بعد التشفير.
  static Future<void> cleanup(List<Vault2PickedFile> files) async {
    for (final f in files) {
      try {
        final file = File(f.path);
        if (await file.exists()) await file.delete();
      } catch (e) {
        ErrorLog.instance.record(
          'vault: temp file delete failed',
          StackTrace.current,
          kind: 'vault',
          where: 'vault:temp-file-delete',
          errorType: '${e.runtimeType}',
        );
        // نسخة مؤقتة في الكاش: تجاهل أي فشل.
      }
    }
  }
}
