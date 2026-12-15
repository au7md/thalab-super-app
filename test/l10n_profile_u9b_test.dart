// توطين الملف الشخصي والتراخيص والنسخ (U9ب).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('العربية كما كانت', () {
    expect(ar.profileAvatarClassic, 'الثعلب القيادي');
    expect(ar.profileTitle, 'الملف الشخصي والهوية');
    expect(ar.licensesQuranTextTitle, 'نص القرآن الكريم');
    expect(ar.licensesQuranTextBody, contains('لا توثّق مصدر'));
    expect(ar.licensesAdhanBody, contains('لا توجد تسجيلات أذان مدمجة'));
    expect(ar.licensesAdhanBody, contains('تنبيه النظام القياسي'));
    expect(ar.backupTitle, 'النسخ الاحتياطي');
    expect(ar.backupIncludes, contains('لا يشمل الخزنة'));
    expect(ar.backupRestoreBody('العادات: 3'),
        'ستُستبدل بياناتك الحالية بالنسخة:\nالعادات: 3\n\nلا يمكن التراجع.');
    final card =
        ar.profileShareCard('أحمد', 'ثعلب', 5, 100, 7, 90, 3, 100, 17, 2, 10);
    expect(card, contains('بطاقة إنجازي في تطبيق الثعلب'));
    expect(card, contains('سلسلة الالتزام: 7 يوم متتالي'));
  });

  test('الإنجليزية بلا عربية مع بقاء الإسناد الصادق', () {
    expect(en.licensesQuranTextBody, contains('does not document'));
    expect(en.licensesAdhanBody, contains('no built-in adhan recordings'));
    expect(en.licensesAdhanBody, contains('standard system alert'));
    expect(en.licensesMushafImagesBody, contains('CC BY 4.0'));
    for (final text in [
      en.profileTitle,
      en.profileShareCard('Ahmed', 'Fox', 5, 100, 7, 90, 3, 100, 17, 2, 10),
      en.licensesLegalese,
      en.backupIncludes,
      en.backupUnencryptedWarning,
      en.backupRestoreHint,
    ]) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
    }
  });
}
