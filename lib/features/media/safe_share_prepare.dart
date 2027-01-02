import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:photo_manager/photo_manager.dart';

import '../../core/error_log.dart';
import 'media_file_info.dart';

/// نتيجة تجهيز نسخة آمنة واحدة: ملف مؤقت جاهز للمشاركة،
/// أو سبب المنع. الأصل لا يُشارك صامتًا عند أي فشل.
class SafeSharePrepared {
  final File? file;
  final String? mimeType;
  final SafeShareBlock block;
  const SafeSharePrepared({this.file, this.mimeType, required this.block});
}

/// تجهيز نسخة آمنة (بلا EXIF/موقع) من صورة واحدة في [dir]:
/// فحص مسبق من البيانات الوصفية، فك نظامي لصيغ HEIC/HEIF/
/// AVIF، ثم نزع البيانات بإعادة الترميز في عزل. مسار واحد
/// يتقاسمه عارض الصورة والمشاركة الجماعية من المعرض.
Future<SafeSharePrepared> prepareSafeShareFile(
  AssetEntity asset,
  Directory dir,
) async {
  int? fileSizeBytes;
  try {
    fileSizeBytes = await asset.fileSize;
  } catch (e) {
    ErrorLog.recordSwallowed(e, where: 'media:safe-share-size');
    // فشل قراءة الحجم لا يمنع وحده: طول الملف الفعلي
    // يُفحص قبل قراءته أدناه.
  }
  final preflight = safeSharePreflight(
    width: asset.width,
    height: asset.height,
    fileSizeBytes: fileSizeBytes,
    mimeType: asset.mimeType,
    title: asset.title,
  );
  if (preflight.block != SafeShareBlock.none) {
    return SafeSharePrepared(block: preflight.block);
  }
  final Uint8List? bytes;
  if (preflight.needsSystemDecode) {
    bytes = await asset.thumbnailDataWithOption(
      ThumbnailOption(
        size: ThumbnailSize(asset.width, asset.height),
        format: ThumbnailFormat.jpeg,
        quality: 95,
      ),
    );
  } else {
    final file = await asset.originFile ?? await asset.file;
    if (file != null) {
      if (await file.length() > kSafeShareMaxBytes) {
        return const SafeSharePrepared(block: SafeShareBlock.tooLarge);
      }
      bytes = await file.readAsBytes();
    } else {
      bytes = await asset.originBytes;
    }
  }
  if (bytes == null || bytes.length > kSafeShareMaxBytes) {
    return const SafeSharePrepared(block: SafeShareBlock.tooLarge);
  }
  final safe = await compute(stripImageMetadataIsolate, bytes);
  // فشل النزع: لا ملف وبلا منع مسبق = فشل عام عند المستدعي،
  // والأصل لا يخرج بدلًا منه أبدًا.
  if (safe == null) {
    return const SafeSharePrepared(block: SafeShareBlock.none);
  }
  final temp = File(
    '${dir.path}/${safeShareFileName(asset.title, safe.extension)}',
  );
  await temp.writeAsBytes(safe.bytes, flush: true);
  return SafeSharePrepared(
    file: temp,
    mimeType: safe.mimeType,
    block: SafeShareBlock.none,
  );
}
