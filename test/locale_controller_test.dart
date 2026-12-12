import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocaleController', () {
    test('الافتراضي عربي عند الغياب أو قيمة مجهولة', () {
      expect(LocaleController.fromStorage(null), LocaleController.arabic);
      expect(LocaleController.fromStorage('ar'), LocaleController.arabic);
      expect(LocaleController.fromStorage('fr'), LocaleController.arabic);
      expect(LocaleController.fromStorage('en'), LocaleController.english);
    });

    test('التحميل بلا اختيار محفوظ يبقى عربيًّا', () async {
      SharedPreferences.setMockInitialValues({});
      await LocaleController.instance.load();
      expect(LocaleController.instance.locale.value, LocaleController.arabic);
    });

    test('الاختيار الصريح يُحفظ ويُقرأ', () async {
      SharedPreferences.setMockInitialValues({});
      await LocaleController.instance.setLocale(LocaleController.english);
      expect(
          LocaleController.instance.locale.value, LocaleController.english);
      await LocaleController.instance.setLocale(LocaleController.arabic);
      expect(LocaleController.instance.locale.value, LocaleController.arabic);
    });
  });

  group('AppLocalizations', () {
    test('العربية هي القالب والإنجليزية مترجمة للمفاتيح البذرة', () async {
      final ar = await AppLocalizations.delegate
          .load(const Locale('ar', 'EG'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(ar.appTitle, 'الثعلب');
      expect(en.appTitle, 'Thalab');
      expect(ar.genderFemale, 'أنثى');
      expect(en.genderFemale, 'Female');
      expect(AppLocalizations.supportedLocales,
          containsAll([const Locale('ar'), const Locale('en')]));
    });
  });
}
