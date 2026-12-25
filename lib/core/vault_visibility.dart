import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import './error_log.dart';

/// إخفاء بطاقة «خزنة الثعلب السرية» من شاشة «المزيد» فقط.
///
/// الإخفاء لا يمس الخزنة ولا رقمها ولا محتواها: البطاقة تختفي من
/// «المزيد»، والوصول يبقى بالضغط المطوّل على تبويب «المزيد» في
/// الشريط السفلي. الافتراضي ظاهر حتى لا تختفي الخزنة عن مستخدم
/// لم يطلب إخفاءها.
class VaultVisibility {
  VaultVisibility._();

  static const String prefKey = 'vault_hidden_from_more';

  /// الحالة الحية التي تستمع لها شاشة «المزيد» والشريط السفلي،
  /// فتبديل الإعداد ينعكس فورًا بلا إعادة تشغيل.
  static final ValueNotifier<bool> hidden = ValueNotifier<bool>(false);

  static bool _loaded = false;

  /// تحميل جارٍ واحد تنضم إليه كل النداءات المتزامنة، فلا
  /// سباق بين تحميل الإقلاع وضغط التبويب المطوّل على الحكم.
  static Future<bool>? _loading;

  /// قراءة الإعداد المحفوظ مرة واحدة عند أول حاجة إليه.
  /// فشل التخزين لا يرمي: تبقى البطاقة ظاهرة (الافتراضي) ولا
  /// يُحسم التحميل، فيُعاد المحاولة عند الحاجة التالية.
  static Future<bool> load() {
    if (_loaded) return Future<bool>.value(hidden.value);
    return _loading ??= () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        // اختيار صريح أثناء التحميل (setHidden) لا يُدهس بنتيجته.
        if (!_loaded) hidden.value = prefs.getBool(prefKey) ?? false;
      } catch (e) {
        ErrorLog.instance.record(
          'vault: visibility pref load failed',
          StackTrace.current,
          kind: 'vault',
          where: 'vault:visibility-load',
          errorType: '${e.runtimeType}',
        );
        _loading = null;
        return hidden.value;
      }
      _loaded = true;
      return hidden.value;
    }();
  }

  /// حفظ اختيار المستخدم وتحديث الحالة الحية معًا.
  static Future<void> setHidden(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKey, value);
    hidden.value = value;
    _loaded = true;
  }

  /// للاختبارات: إعادة الحالة كما لو أن التطبيق فُتح من جديد.
  @visibleForTesting
  static void resetForTest() {
    hidden.value = false;
    _loaded = false;
    _loading = null;
  }
}
