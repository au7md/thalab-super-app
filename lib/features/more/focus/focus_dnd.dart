import 'package:flutter/services.dart';

import '../../../core/error_log.dart';

/// كتم إشعارات فعلي أثناء جلسة التركيز عبر «عدم الإزعاج» في
/// أندرويد (NotificationManager.setInterruptionFilter)، لا وعد
/// واجهة: يحتاج إذن «الوصول إلى عدم الإزعاج» الذي يمنحه
/// المستخدم بنفسه من إعدادات النظام، وبلا الإذن لا يتغيّر شيء
/// والواجهة تقول ذلك صراحة وتفتح صفحة الإذن.
///
/// نستخدم فلتر الأولوية (PRIORITY) لا الإسكات الكامل (NONE):
/// المنبّهات وما سمح به المستخدم في إعدادات نظامه قد يصل،
/// فلا نكتم أذانًا/منبّهًا بلا علمه. الحالة السابقة تُحفظ
/// وتُعاد كما كانت عند الإيقاف/الاستراحة/الانتهاء.
class FocusDndStatus {
  /// القناة الأصلية موجودة (أندرويد 6+ عمليًا).
  final bool available;

  /// المستخدم منح إذن الوصول لعدم الإزعاج.
  final bool granted;

  /// فلتر المقاطعة الحالي (1 الكل، 2 أولوية، 3 لا شيء، 4 منبّهات).
  final int filter;

  const FocusDndStatus({
    required this.available,
    required this.granted,
    required this.filter,
  });

  static const unavailable = FocusDndStatus(
    available: false,
    granted: false,
    filter: 0,
  );
}

class FocusDnd {
  FocusDnd._();

  static const String channelName = 'com.au7md.thalab_app/focus_dnd';
  static const MethodChannel _channel = MethodChannel(channelName);

  static const int filterAll = 1;
  static const int filterPriority = 2;
  static const int filterNone = 3;
  static const int filterAlarms = 4;

  static Future<FocusDndStatus> status() async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('status');
      if (raw == null) return FocusDndStatus.unavailable;
      return FocusDndStatus(
        available: raw['available'] == true,
        granted: raw['granted'] == true,
        filter: (raw['filter'] as num?)?.toInt() ?? 0,
      );
    } catch (e) {
      ErrorLog.instance.record(
        'focus: DND status read failed',
        StackTrace.current,
        kind: 'focus',
        where: 'focus:dnd-status',
        errorType: '${e.runtimeType}',
      );
      // منصة بلا قناة (اختبارات/غير أندرويد): غير متاح بصدق.
      return FocusDndStatus.unavailable;
    }
  }

  /// فتح صفحة إذن «الوصول إلى عدم الإزعاج» في إعدادات النظام.
  static Future<bool> openPolicySettings() async {
    try {
      return await _channel.invokeMethod<bool>('openPolicySettings') ?? false;
    } catch (e) {
      ErrorLog.instance.record(
        'focus: DND policy settings failed',
        StackTrace.current,
        kind: 'focus',
        where: 'focus:dnd-policy-settings',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }

  /// ضبط فلتر المقاطعة؛ يُرجع الفلتر الفعلي بعد المحاولة أو
  /// null إن رفض النظام/لا إذن. لا يدّعي نجاحًا لم يحدث.
  static Future<int?> setFilter(int filter) async {
    try {
      return await _channel.invokeMethod<int>('setFilter', filter);
    } catch (e) {
      ErrorLog.instance.record(
        'focus: DND filter set failed',
        StackTrace.current,
        kind: 'focus',
        where: 'focus:dnd-set-filter',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }
}
