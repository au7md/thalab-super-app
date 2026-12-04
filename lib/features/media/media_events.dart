import 'package:flutter/foundation.dart';

/// إشعار داخلي بسيط: أي شاشة (محرر/عارض) تحفظ أو تنقل أو تحذف ملفًا تستدعي bump()
/// فيحدّث المعرض نفسه فورًا، بدون الاعتماد على إشعارات النظام (اللي بتتأخر أو متوصلش).
class MediaEvents {
  MediaEvents._();
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static void bump() => revision.value++;
}
