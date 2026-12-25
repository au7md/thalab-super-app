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
    // بلا بحث في الإعدادات: المصادر صف في مجموعة حول التطبيق
    // يفتح شاشتها الأصلية مباشرة.
    expect(screen, contains('SettingsSection.about'));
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
        'sourcesMushafSection',
        'sourcesMushafNote',
        'sourcesNetworkNote',
        'sourcesMushafLink',
      ]) {
        expect(arb, contains('"$key"'), reason: '$path → $key');
      }
    }
  });

  test('إفصاح الخوادم الخارجية: صفحات المصحف والتلاوة بالاسم', () {
    for (final path in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
      final arb = File(path).readAsStringSync();
      // مضيف صفحات المصحف ومضيف التلاوة مذكوران صراحة، ومعنى
      // التنزيل للخصوصية (IP) مذكور، لا تلميح غامض.
      expect(arb, contains('au7md.github.io'), reason: path);
      expect(arb, contains('cdn.islamic.network'), reason: path);
      expect(arb, contains('IP'), reason: path);
    }
    final ui = libSource('lib/features/more/sources_rights_screen.dart');
    expect(ui, contains('sourcesMushafNote'));
    expect(ui, contains('sourcesNetworkNote'));
    expect(ui, contains('kMushafPagesHostUrl'));
    // رابط الإفصاح يطابق أصل جلب الصفحات الفعلي.
    final quran = libSource('lib/features/rafiq/quran_screen.dart');
    expect(
      quran,
      contains('https://au7md.github.io/thalab-legal/mushaf/v1.1.1'),
    );
    final sources = libSource('lib/core/content_sources.dart');
    expect(
      sources,
      contains('https://au7md.github.io/thalab-legal/mushaf/v1.1.1'),
    );
  });

  test('عدد التسجيلات بيتعرض بأرقام عربية-هندية في الواجهة العربية', () {
    expect(easternDigits('17'), '١٧');
    expect(easternDigits('1:2'), '١:٢');
  });
}
