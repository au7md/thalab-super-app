// المصادر والحقوق: المؤذن الاحتياطي CC0 المدمج، وربطه بالناحية
// الأصلية، وشاشة «المصادر والحقوق» اللي بتسمّي المؤذنين من الكتالوج
// نفسه (لا أسماء منسوخة) وتفتح بيان حقوق المجمع.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../lib/core/arabic_text.dart';

import 'support/lib_source.dart';

void main() {
  test('الملف الاحتياطي CC0 مدمج فعلًا في res/raw', () {
    final file = File('android/app/src/main/res/raw/fallback_cc0_adhan.ogg');
    expect(file.existsSync(), isTrue, reason: 'الملف الاحتياطي مش مدمج');
    expect(file.lengthSync(), greaterThan(200000));
  });

  test('الناحية الأصلية بتشغّل الاحتياطي قبل ما تسيب الصوت أخرس', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
    ).readAsStringSync();
    expect(kotlin, contains('FALLBACK_ADHAN_RAW = "fallback_cc0_adhan"'));
    final fallbackUse = kotlin.indexOf('getIdentifier(FALLBACK_ADHAN_RAW');
    final lastFalse = kotlin.lastIndexOf('return false');
    expect(fallbackUse, isNonNegative, reason: 'الاحتياطي مش مستخدم');
    expect(fallbackUse, lessThan(lastFalse), reason: 'الاحتياطي بعد الرفض');
    final sources = libSource('lib/core/content_sources.dart');
    expect(sources, contains("kFallbackAdhanRawName = 'fallback_cc0_adhan'"));
    expect(sources, contains('CC0'));
  });

  test('شاشة المصادر مربوطة بخريطة الإعدادات وتفتح من الإعدادات', () {
    final map = libSource('lib/core/settings_map.dart');
    expect(map, contains("id: 'sources_rights'"));
    expect(map, contains('SettingsDestination.sourcesRights'));
    final screen = libSource(
      'lib/features/more/system/app_settings_screen.dart',
    );
    expect(screen, contains('SettingsDestination.sourcesRights'));
    expect(screen, contains('showSourcesRights'));
    expect(
      File('lib/features/more/sources_rights_screen.dart').existsSync(),
      isTrue,
    );
  });

  test('أسماء المؤذنين تيجي من الكتالوج نفسه، مش مكتوبة في الشاشة', () {
    final ui = libSource('lib/features/more/sources_rights_screen.dart');
    expect(ui, contains('MuezzinCatalog.bundled'));
    expect(ui, isNot(contains('إسلام صبحي')));
    expect(ui, isNot(contains('العفاسي')));
  });

  test('مقاطع قبل الفجر الثلاثة متسمّية من كتالوجها نفسه', () {
    final ui = libSource('lib/features/more/sources_rights_screen.dart');
    expect(ui, contains('FajrPreAlarmSettings.catalog'));
    expect(ui, contains('notifFajrPreTitle'));
    expect(ui, contains('sourcesFajrPreNote'));
    // الأسماء نفسها في كتالوج قبل الفجر، لا منسوخة في الشاشة.
    expect(ui, isNot(contains('أجيبوا داعي الله')));
    expect(ui, isNot(contains('الله يناديك سحيرًا')));
  });

  test('نصوص الشاشة موطَّنة في اللغتين بلا نصوص عربية في الكود', () {
    for (final path in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
      final arb = File(path).readAsStringSync();
      for (final key in [
        'settingsSourcesRightsTitle',
        'settingsSourcesRightsSub',
        'sourcesAdhanNote',
        'sourcesAdhanCount',
        'sourcesFallbackNote',
        'sourcesFajrPreNote',
        'notifFajrPreTitle',
        'sourcesTafsirNote',
        'sourcesTafsirLink',
        'sourcesOpenLicenses',
      ]) {
        expect(arb, contains('"$key"'), reason: '$path → $key');
      }
    }
  });

  test('عدد التسجيلات بيتعرض بأرقام عربية-هندية في الواجهة العربية', () {
    expect(easternDigits('17'), '١٧');
    expect(easternDigits('1:2'), '١:٢');
  });
}
