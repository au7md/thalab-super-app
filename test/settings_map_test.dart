// خريطة الإعدادات الموحدة + بحث الإعدادات: منطق نقي وواجهة.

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
      expect(byId('home_widgets').section, SettingsSection.appearance);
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
            s == SettingsSection.dataPrivacy ? 'البيانات والخصوصية' : '',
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
      expect(only.single.$1, SettingsSection.dataPrivacy);
      expect(groupSettingsEntries(const []), isEmpty);
    });
  });

  group('واجهة الإعدادات الموحدة', () {
    setUpAll(loadFonts);
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      LocaleController.instance.locale.value = LocaleController.arabic;
    });

    testWidgets('بحث «المؤذن» يعرض نتيجته مجمّعة ويخفي باقي المجموعات', (
      t,
    ) async {
      await _pump(t);
      expect(find.byType(TextField), findsOneWidget);
      await t.enterText(find.byType(TextField), 'المؤذن');
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.textContaining('مركز الإشعارات'), findsWidgets);
      expect(find.text('الأذان والتنبيهات'), findsOneWidget);
      expect(find.text('المظهر والهوية اللونية'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('بحث إنجليزي في الواجهة العربية يجد الوضع الليلي ويمسح', (
      t,
    ) async {
      await _pump(t);
      await t.enterText(find.byType(TextField), 'dark');
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('وضع المظهر'), findsOneWidget);
      expect(find.text('في هذه الشاشة'), findsWidgets);

      await t.tap(find.byTooltip('مسح البحث'));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      // بلا ملف شخصي مكرر في الإعدادات: مدخله الواحد في «المزيد».
      expect(find.text('الملف الشخصي'), findsNothing);
      expect(find.text('المظهر والهوية اللونية'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('نقر نتيجة داخلية يمسح البحث ويمرّر لمجموعتها', (t) async {
      await _pump(t);
      await t.enterText(find.byType(TextField), 'haptics');
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('الاهتزاز التفاعلي'), findsOneWidget);
      await t.tap(find.text('الاهتزاز التفاعلي'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      // البحث اتمسح والمجموعات رجعت، ومجموعة التجربة ظاهرة بعد التمرير.
      expect(find.text('مواقيت الصلاة'), findsNothing);
      expect(find.text('التجربة'), findsOneWidget);
      expect(find.byTooltip('مسح البحث'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('لا نتائج: حالة فارغة صادقة بالعربية', (t) async {
      await _pump(t);
      await t.enterText(find.byType(TextField), 'زززز');
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('لا إعداد بهذا الاسم'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('الإنجليزية: بحث ونتائج موطّنة', (t) async {
      await _pump(t, locale: LocaleController.english);
      await t.enterText(find.byType(TextField), 'licenses');
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Licenses & attribution'), findsOneWidget);
      expect(find.text('About & help'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('نقاط لون الهوية تعرض كل لون قبل التفعيل', (t) async {
      await _pump(t);
      // نقاط الألوان الخمسة بدلالاتها، واسم الحالي ظاهر كقيمة.
      expect(find.text('برتقالي الثعلب'), findsOneWidget);
      expect(find.bySemanticsLabel('الأزرق الملكي'), findsOneWidget);
      expect(find.bySemanticsLabel('الياقوتي الدافئ'), findsOneWidget);
      expect(find.textContaining('فاتح'), findsWidgets);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('بحث المواقيت والهلال والملف لا يعرض شيئًا في الإعدادات', (
      t,
    ) async {
      await _pump(t);
      for (final q in ['فرق الهلال', 'طريقة حساب المواقيت', 'الملف الشخصي']) {
        await t.enterText(find.byType(TextField), q);
        for (var i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        expect(find.text('لا إعداد بهذا الاسم'), findsOneWidget, reason: q);
      }
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
