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

/// سقف تحميلات ما قبل أول إطار (مواقيت/ثيم/لغة/خزنة): كلها
/// قراءة تفضيلات واحدة مشتركة ثم قراءات متزامنة، وقاسها
/// محليًا بضع مئات مللي ثانية في أول مرة وأقل من مللي
/// ثانية بعدها؛ ثانية واحدة هامش واسع، وإن تجاوزته قراءة
/// بطيئة أكملت في الخلفية وطبّقت قيمها عبر منبّهاتها أثناء
/// الافتتاحية بدل حجب أول إطار ثانيتين (GEN-17).
const Duration preFirstFrameLoadTimeout = Duration(seconds: 1);

/// سقف جلب حمولة الفتح البارد: ردّ أصلي متزامن من قيمة
/// محفوظة، لكن الجلب يستهلكها أصليًا فلا يُقصَّر سقفه؛
/// مكسبه أنه يعمل بالتوازي مع التحميلات لا بعدها، فأسوأ
/// انتظار قبل أول إطار سقفٌ واحد (ثانية) لا مجموعهما (2.7ث).
const Duration preFirstFramePayloadTimeout = Duration(milliseconds: 700);

/// ما قبل أول إطار: تحميلات الإعدادات وحمولة الفتح معًا
/// بالتوازي، لكلٍّ سقفه ووسمه، ولا رمي للخارج أبدًا.
///
/// الحمولة مستقلة تمامًا عن الإعدادات (تصنيفها أذان/منبّه/
/// غيرهما لا يقرأ أي إعداد)، فانتظارها بعد التحميلات كان
/// جمعًا للسقوف بلا سبب. فشل/تعليق أي مهمة يصل [onError]
/// بوسمها (`initial-payload` للحمولة) ويكمل الباقون،
/// ويرجع نص الحمولة أو null عند فشلها/غيابها.
Future<String?> runPreFirstFrame({
  required Map<String, Future<void> Function()> loads,
  required Future<String?> Function() fetchPayload,
  Duration loadTimeout = preFirstFrameLoadTimeout,
  Duration payloadTimeout = preFirstFramePayloadTimeout,
  void Function(String label, Object error, StackTrace stackTrace)? onError,
}) async {
  Future<void> guarded(
    String label,
    Future<void> Function() task,
    Duration timeout,
  ) async {
    try {
      await task().timeout(timeout);
    } catch (e, s) {
      onError?.call(label, e, s);
    }
  }

  String? payload;
  await Future.wait<void>([
    for (final entry in loads.entries)
      guarded(entry.key, entry.value, loadTimeout),
    guarded('initial-payload', () async {
      payload = await fetchPayload();
    }, payloadTimeout),
  ]);
  return payload;
}
