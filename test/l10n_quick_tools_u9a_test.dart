// توطين الأدوات الصغيرة الخمس: العربية كما كانت والإنجليزية بلا عربية.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('العربية كما كانت', () {
    expect(ar.ageValue(30, 2, 5), '30 سنة  •  2 شهر  •  5 يوم');
    expect(ar.passwordStrengthVeryStrong, 'قوية جداً');
    expect(ar.percentValue('50'), '50٪');
  });

  test('الإنجليزية بلا عربية', () {
    for (final text in [
      en.agePickHint,
      en.passwordExcludeAmbiguous,
      en.textTimesHint,
      en.percentValue('50'),
    ]) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
    }
    expect(en.percentValue('50'), '50%');
  });
}
