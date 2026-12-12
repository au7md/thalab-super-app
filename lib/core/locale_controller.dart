import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// متحكم لغة الواجهة (أساس التوطين M1).
///
/// الافتراضي عربي دائمًا في هذه المرحلة: غياب `app_locale` أو قيمة غير
/// معروفة يعني العربية، فلا يتغير سلوك أي مستخدم حالي. الإنجليزية لا تُفعَّل
/// إلا باختيار صريح محفوظ، وزر الاختيار في الإعدادات وحدة لاحقة بعد
/// استخراج نصوص كافية. قرار «اتباع لغة النظام عند الاكتمال» لأحمد.
class LocaleController {
  LocaleController._();
  static final LocaleController instance = LocaleController._();

  static const Locale arabic = Locale('ar', 'EG');
  static const Locale english = Locale('en');
  static const List<Locale> supported = [arabic, english];

  final ValueNotifier<Locale> locale = ValueNotifier<Locale>(arabic);

  static Locale fromStorage(String? raw) =>
      raw == 'en' ? english : arabic;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    locale.value = fromStorage(prefs.getString('app_locale'));
  }

  Future<void> setLocale(Locale newLocale) async {
    locale.value = newLocale.languageCode == 'en' ? english : arabic;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_locale', locale.value.languageCode);
  }
}
