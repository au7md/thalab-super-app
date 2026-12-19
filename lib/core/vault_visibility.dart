import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إخفاء بطاقة «جيب الثعلب السري» من شاشة «المزيد» فقط.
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
  static Future<bool>? _loading;

  /// قراءة الإعداد المحفوظ مرة واحدة عند أول حاجة إليه.
  /// الاستدعاءات المتزامنة (قبل أول إطار + شاشة المزيد + الضغط
  /// المطوّل) تنضم لقراءة واحدة بدل سباق يكشف البطاقة لحظيًا،
  /// وفشل التخزين لا يرمي خطأ غير مُمسك: يبقى الظاهر افتراضيًا
  /// وتُعاد المحاولة عند الاستدعاء التالي.
  static Future<bool> load() {
    if (_loaded) return Future<bool>.value(hidden.value);
    return _loading ??= () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        hidden.value = prefs.getBool(prefKey) ?? false;
        _loaded = true;
      } catch (_) {
        // لا إخفاء بالتخمين ولا كسر للفتح: الافتراضي ظاهر.
      } finally {
        _loading = null;
      }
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
