// خريطة الإعدادات الخمس: منطق نقي وواجهة بلا بحث.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/settings_map.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/app_settings_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

/// نص عرض عربي ثابت للاختبار النقي (الواجهة تأخذه من ARB فعليًا).
String _arText(SettingsEntry e) => switch (e.id) {
  'notifications_center' => 'مركز الإشعارات المؤذن وصوت الأذان وأوقات التذكير',
  'theme_mode' => 'وضع المظهر فاتح أو ليلي أو حسب نظام الجهاز',
  'backup' => 'النسخ الاحتياطي والاستعادة تصدير بياناتك',
  'licenses' => 'التراخيص والإسناد تراخيص الحزم',
  _ => e.id,
};

List<String> _ids(String q) =>
    searchSettingsMap(q, displayTextOf: _arText).map((e) => e.id).toList();

Widget _app({Locale locale = LocaleController.arabic}) => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: locale,
  supportedLocales: LocaleController.supported,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const AppSettingsScreen(),
);

Future<void> _pump(WidgetTester t, {Locale? locale}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(locale: locale ?? LocaleController.arabic));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  group('سجل الخريطة', () {
    test('معرّفات فريدة وكل قسم له إدخالات وكل داخلي له مرساة', () {
      final ids = kSettingsMap.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final section in SettingsSection.values) {
        expect(
          kSettingsMap.any((e) => e.section == section),
          isTrue,
          reason: 'قسم فارغ: $section',
        );
      }
      for (final e in kSettingsMap) {
        if (e.destination == SettingsDestination.inPlace) {
          expect(e.anchor, isNotNull, reason: e.id);
        }
      }
    });

    test('الإعدادات المبعثرة كلها في الخريطة بوجهاتها الأصلية', () {
      SettingsEntry byId(String id) =>
          kSettingsMap.firstWhere((e) => e.id == id);
      expect(
        byId('notifications_center').destination,
        SettingsDestination.notificationsHub,
      );
      // الملف الشخصي ومواقيت الصلاة وفرق الهلال محذوفة من الإعدادات
      // نهائيًا: لكلٍّ مكانه الأصلي وحده بلا مدخل مكرر هنا.
      for (final gone in [
        'profile',
        'prayer_location',
        'calculation_method',
        'manual_offset',
        'hijri_offset',
      ]) {
        expect(kSettingsMap.any((e) => e.id == gone), isFalse, reason: gone);
      }
      expect(
        byId('home_widgets').destination,
        SettingsDestination.widgetCustomization,
      );
      expect(byId('home_widgets').section, SettingsSection.appearanceLanguage);
      expect(byId('backup').destination, SettingsDestination.backup);
      expect(byId('licenses').destination, SettingsDestination.licenses);
      expect(byId('error_log').destination, SettingsDestination.errorLog);
      expect(
        byId('report_problem').destination,
        SettingsDestination.reportProblem,
      );
    });
  });

  group('بحث الإعدادات', () {
    test('عربي بلا همزات وتاء مربوطة يجد الإعداد', () {
      expect(_ids('الاذان'), contains('notifications_center'));
      expect(_ids('التراخيص'), contains('licenses'));
      expect(_ids('نسخ احتياطي'), contains('backup'));
      expect(_ids('اللغه'), contains('language'));
      expect(_ids('الخط'), contains('app_font'));
      expect(_ids('ويدجت'), contains('home_widgets'));
      expect(_ids('الشاشة الرئيسية'), contains('home_widgets'));
    });

    test('إنجليزي يجد الإعداد نفسه من كلمات البحث', () {
      expect(_ids('muezzin'), contains('notifications_center'));
      expect(_ids('dark'), contains('theme_mode'));
      expect(_ids('screenshot'), contains('vault_secure'));
      expect(_ids('font'), contains('app_font'));
      expect(_ids('widgets'), contains('home_widgets'));
      expect(_ids('home screen'), contains('home_widgets'));
    });

    test('كل كلمات البحث مطلوبة معًا', () {
      expect(_ids('صوت الأذان'), contains('notifications_center'));
      expect(_ids('صوت النسخ'), isNot(contains('notifications_center')));
      expect(_ids('صوت النسخ'), isNot(contains('backup')));
    });

    test('بحث فارغ يعيد الكل، وبلا نتيجة يعيد فارغًا', () {
      expect(_ids('  ').length, kSettingsMap.length);
      expect(_ids('زززز'), isEmpty);
    });

    test('اسم القسم نفسه قابل للبحث', () {
      final hits = searchSettingsMap(
        'الخصوصية',
        displayTextOf: _arText,
        sectionTextOf: (s) =>
            s == SettingsSection.privacyData ? 'الخصوصية والبيانات' : '',
      ).map((e) => e.id);
      expect(hits, containsAll(['backup', 'vault_secure']));
    });
  });

  group('تجميع الأقسام', () {
    test('ترتيب الأقسام ثابت والفارغ يسقط', () {
      final groups = groupSettingsEntries(kSettingsMap);
      expect(groups.map((g) => g.$1), SettingsSection.values);
      final only = groupSettingsEntries(
        kSettingsMap.where((e) => e.id == 'backup').toList(),
      );
      expect(only.length, 1);
      expect(only.single.$1, SettingsSection.privacyData);
      expect(groupSettingsEntries(const []), isEmpty);
    });
  });

  group('واجهة الإعدادات الخمس', () {
    setUpAll(loadFonts);
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      LocaleController.instance.locale.value = LocaleController.arabic;
    });

    testWidgets('خمس مجموعات بلا بحث وبلا ملف مكرر', (t) async {
      await _pump(t);
      expect(find.byType(TextField), findsNothing);
      for (final group in [
        'المظهر واللغة',
        'الصلاة والأذان',
        'الإشعارات',
        'الخصوصية والبيانات',
        'حول التطبيق',
      ]) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
      expect(find.text('الملف الشخصي'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('الصلاة والأذان تفتح مركزها، والإشعارات أذكارها', (t) async {
      await _pump(t);
      await t.tap(find.text('الصلاة والأذان'));
      await t.pumpAndSettle();
      expect(find.text('مواقيت الصلاة والمؤذن'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('settings-back')));
      await t.pumpAndSettle();
      await t.tap(find.text('الإشعارات'));
      await t.pumpAndSettle();
      expect(find.text('الأذكار والتنبيهات اليومية'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('نقاط لون الثيم تعرض كل لون قبل التفعيل', (t) async {
      await _pump(t);
      await t.tap(find.text('المظهر واللغة'));
      await t.pumpAndSettle();
      expect(find.text('برتقالي الثعلب'), findsWidgets);
      expect(find.bySemanticsLabel('الأزرق الملكي'), findsOneWidget);
      expect(find.bySemanticsLabel('الياقوتي الدافئ'), findsOneWidget);
      expect(find.textContaining('فاتح'), findsWidgets);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('حول التطبيق: مطوّر ومشاركة ومصادر وتراخيص وإبلاغ', (t) async {
      await _pump(t);
      await t.tap(find.text('حول التطبيق'));
      await t.pumpAndSettle();
      expect(find.text('عن المطوّر'), findsOneWidget);
      expect(find.text('مشاركة التطبيق'), findsOneWidget);
      expect(find.text('المصادر والحقوق'), findsOneWidget);
      expect(find.text('التراخيص والإسناد'), findsOneWidget);
      expect(find.text('بلّغ عن مشكلة'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('الإنجليزية: المجموعات الخمس موطّنة', (t) async {
      await _pump(t, locale: LocaleController.english);
      expect(find.text('Appearance & language'), findsOneWidget);
      expect(find.text('Prayer & adhan'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Privacy & data'), findsOneWidget);
      expect(find.text('About the app'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
