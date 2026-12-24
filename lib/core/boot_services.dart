import 'dart:async';

/// إقلاع الخدمات الثقيلة بلا ربط مصائرها ببعضها.
///
/// المنبّه المتكامل يبدأ فورًا ومستقلًا تمامًا: تعليق تهيئة
/// الإشعارات أو فشلها لا يؤخّره ولا يمنعه (كان `_bootServices`
/// ينتظر `init` أولًا داخل `try` واحد، فمهلة الثماني ثوانٍ
/// تقفز للـ`catch` ولا تصل لمزامنة المنبّه أصلًا في هذا التشغيل).
///
/// إعادة جدولة الأذان تُحاوَل بعد محاولة التهيئة سواء نجحت أم
/// فشلت أم انتهت مهلتها — لا تُشترط بنجاحها — لكنها لا تبدأ
/// بالتوازي معها: المزامنة نفسها تستدعي `init` داخليًا، ونداءان
/// متزامنان يتنافسان على تهيئة إضافة الإشعارات. وإن كانت
/// التهيئة بطيئة فقط (>المهلة) ثم اكتملت، تجدها إعادة الجدولة
/// جاهزة فتكمل الجدولة في نفس التشغيل.
///
/// لا ترمي أبدًا: كل فشل يصل [onError] بوسمه ويكمل الباقون.
Future<void> runBootServices({
  required Future<void> Function() initNotifications,
  required Future<void> Function() resyncAdhan,
  required Future<void> Function() syncAlarm,
  Duration initTimeout = const Duration(seconds: 8),
  void Function(String label, Object error, StackTrace stackTrace)? onError,
}) async {
  Future<void> guarded(
    String label,
    Future<void> Function() task, {
    Duration? timeout,
  }) async {
    try {
      final future = task();
      await (timeout == null ? future : future.timeout(timeout));
    } catch (e, s) {
      onError?.call(label, e, s);
    }
  }

  Future<void> notifications() async {
    await guarded(
      'notifications-init',
      initNotifications,
      timeout: initTimeout,
    );
    await guarded('adhan-resync', resyncAdhan);
  }

  await Future.wait<void>([notifications(), guarded('alarm-sync', syncAlarm)]);
}
