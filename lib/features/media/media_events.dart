import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

/// إشعار داخلي بسيط: أي شاشة (محرر/عارض) تحفظ أو تنقل أو تحذف ملفًا تستدعي bump()
/// فيحدّث المعرض نفسه فورًا، بدون الاعتماد على إشعارات النظام (اللي بتتأخر أو متوصلش).
class MediaEvents {
  MediaEvents._();
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// آخر أصل اتفحص من داخل التطبيق (صورة/فيديو). المعرض بيضيفه لقائمته على طول
  /// بدل ما يستنى فهرسة النظام، فالصورة المعدّلة تظهر في نفس اللحظة.
  static final StreamController<AssetEntity> _saved =
      StreamController<AssetEntity>.broadcast();
  static Stream<AssetEntity> get savedStream => _saved.stream;

  static void bump() => revision.value++;

  /// يُنادى بعد حفظ صورة/فيديو جديد: يبلّغ المعرض بالأصل نفسه + إشارة تحديث عامة.
  static void savedAsset(AssetEntity? asset) {
    if (asset != null) _saved.add(asset);
    bump();
  }
}
