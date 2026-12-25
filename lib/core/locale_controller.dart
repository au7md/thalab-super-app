import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// متحكم لغة الواجهة.
///
/// قرار أحمد 2026-12-25: أول فتح بلغة جهاز المستخدم (إنجليزي
/// الجهاز يفتح إنجليزيًا، وغيره عربيًا) بلا سؤال في شاشات
/// البداية، ويُحفظ الاختيار فيعلو بعدها. من أكمل البداية قبل
/// هذا القرار بلا اختيار محفوظ يبقى عربيًا كما كان، فلا تقفز
/// لغته بلا سبب.
class LocaleController {
  LocaleController._();
  static final LocaleController instance = LocaleController._();

  static const Locale arabic = Locale('ar', 'EG');
  static const Locale english = Locale('en');
  static const List<Locale> supported = [arabic, english];

  final ValueNotifier<Locale> locale = ValueNotifier<Locale>(arabic);

  static Locale fromStorage(String? raw) => raw == 'en' ? english : arabic;

  /// لغة الجهاز عند أول فتح: الإنجليزية وحدها تُقابل بالإنجليزية،
  /// وكل لغة أخرى بالعربية (لغتا التطبيق).
  static Locale fromDevice(Locale device) =>
      device.languageCode == 'en' ? english : arabic;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('app_locale');
    if (saved != null) {
      locale.value = fromStorage(saved);
      return;
    }
    final firstLaunch = prefs.getBool('first_launch_v1.7') ?? true;
    locale.value = firstLaunch
        ? fromDevice(WidgetsBinding.instance.platformDispatcher.locale)
        : arabic;
    if (firstLaunch) {
      await prefs.setString('app_locale', locale.value.languageCode);
    }
  }

  Future<void> setLocale(Locale newLocale) async {
    locale.value = newLocale.languageCode == 'en' ? english : arabic;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_locale', locale.value.languageCode);
  }
}
