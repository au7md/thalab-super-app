// توطين الأدوات السريعة (U9أ): رموز وحدات ثابتة والعربية كما كانت.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/more/utilities/quick_tools_math.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('العربية كما كانت والتحويل بالرموز', () {
    expect(ar.unitCategoryArea, 'المساحة');
    expect(ar.unitNameFeddan, 'فدان');
    expect(ar.unitNameSqm, 'متر مربع');
    expect(ar.unitNameCelsius, 'سيلزيوس');
    expect(ar.coordLatRange, 'خط العرض يجب أن يكون بين -90 و 90');
    expect(ar.ageValue(30, 2, 5), '30 سنة  •  2 شهر  •  5 يوم');
    expect(ar.passwordStrengthVeryStrong, 'قوية جداً');
    expect(ar.percentValue('50'), '50٪');
    expect(convertUnit('area', 'feddan', 'sqm', 1), closeTo(4200.8333, 1e-9));
    expect(convertUnit('temperature', 'celsius', 'fahrenheit', 100), 212);
    expect(unitCategories.first, 'area');
    expect(temperatureUnits, ['celsius', 'fahrenheit', 'kelvin']);
  });

  test('الإنجليزية بلا عربية', () {
    for (final text in [
      en.unitCategoryTemperature,
      en.unitNameNauticalMile,
      en.unitBelowAbsoluteZero,
      en.coordFractionalDegree,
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
