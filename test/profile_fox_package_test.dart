// حزمة الملف الشخصي والإعدادات: ثعالب تعبيرية، حفظ التفاصيل،
// ومعاينة لون الثيم قبل التفعيل.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/fox_expression.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/user_gender.dart';
import 'package:thalab_app/features/more/system/profile_and_settings.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home) => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: LocaleController.arabic,
  supportedLocales: LocaleController.supported,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: home,
);

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(1080, 4400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(home));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  group('الثعالب التعبيرية الثمانية', () {
    test('ثمانية تعبيرات مستقلة بمعرّفات ثابتة وأصول شفافة', () {
      expect(FoxExpression.values.length, 8);
      expect(FoxExpression.values.map((e) => e.name).toSet().length, 8);
      for (final e in FoxExpression.values) {
        expect(e.asset, 'assets/images/fox_moods/fox_${e.name}.webp');
      }
    });

    test('معرّف التعبير المجهول يعود للضاحك', () {
      expect(FoxExpression.fromId('sleepy'), FoxExpression.sleepy);
      expect(FoxExpression.fromId('nope'), FoxExpression.laughing);
    });
  });

  group('حفظ تفاصيل الملف في التخزين القائم', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('الثعلب والجنس ويوم الميلاد تُحفظ وتنعكس وتسافر في النسخة', () async {
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      final birth = DateTime(2000, 5, 4).millisecondsSinceEpoch;
      await hub.updateProfileBasic(
        name: 'أحمد',
        bio: 'نبذة قصيرة',
        photoB64: '',
        colorValue: kProfileColors.first,
        focusGoalMin: 90,
        moodId: 'sleepy',
        gender: UserGender.female,
        birthdate: '2000-05-04',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('profile_mood'), 'sleepy');
      expect(prefs.getString('user_gender'), 'female');
      // مفتاح أداة حساب العمر نفسه: ينعكس فيها فورًا.
      expect(prefs.getInt('age_birth_date_ms'), birth);
      expect(prefs.getString('profile_bio'), 'نبذة قصيرة');
      expect(hub.profileBirthdate, '2000-05-04');

      final json = await hub.exportBackupJson();
      expect(json.contains('"profileBirthdate": "2000-05-04"'), isTrue);
      expect(json.contains('"profileMoodId": "sleepy"'), isTrue);

      // حذف يوم الميلاد يمسح المفتاح لا يترك قيمة قديمة.
      await hub.updateProfileBasic(
        name: 'أحمد',
        bio: '',
        photoB64: '',
        colorValue: kProfileColors.first,
        focusGoalMin: 90,
        moodId: 'sleepy',
        gender: UserGender.male,
        birthdate: '',
      );
      expect(prefs.getInt('age_birth_date_ms'), isNull);
      expect(hub.profileBirthdate, '');
    });
  });

  group('واجهة الملف والإعدادات', () {
    setUpAll(loadFonts);
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      LocaleController.instance.locale.value = LocaleController.arabic;
      ThemeController.instance.accent.value = ThalabAccentPreset.foxOrange;
      ThemeController.instance.mode.value = ThemeMode.light;
    });

    testWidgets('الملف: ثعالب تعبيرية ونبذة وتفاصيل بلا دوائر ألوان', (
      t,
    ) async {
      await _pump(t, const UserProfileScreen());
      expect(find.byType(FoxExpressionAvatar), findsWidgets);
      expect(find.text('نبذة'), findsOneWidget);
      expect(find.text('المحتوى'), findsNothing);
      await t.scrollUntilVisible(
        find.textContaining('أنثى').first,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('ذكر'), findsWidgets);
      expect(find.textContaining('أنثى'), findsWidgets);
      // ذكر/أنثى فقط بأمر أحمد.
      expect(find.text('أفضّل عدم القول'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('الإعدادات: لا ملف مكرر ولا مواقيت ولا فرق هلال', (t) async {
      await _pump(t, const AppSettingsScreen());
      expect(find.text('الملف الشخصي'), findsNothing);
      expect(find.text('مواقيت الصلاة'), findsNothing);
      expect(find.textContaining('فرق الهلال'), findsNothing);
      expect(find.text('المظهر والهوية اللونية'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('معاينة اللون لا تفعّله حتى زر التفعيل', (t) async {
      await _pump(t, const AppSettingsScreen());
      // اختيار مصغّرة الأزرق يعاين فقط: اللون الحالي لا يتغير.
      await t.scrollUntilVisible(
        find.text('الأزرق الملكي').last,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.text('الأزرق الملكي').last);
      await t.pumpAndSettle();
      await t.tap(find.text('الأزرق الملكي').last);
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(
        ThemeController.instance.accent.value,
        ThalabAccentPreset.foxOrange,
      );
      expect(find.textContaining('تفعيل اللون'), findsOneWidget);
      await t.ensureVisible(find.textContaining('تفعيل اللون'));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('تفعيل اللون'));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(
        ThemeController.instance.accent.value,
        ThalabAccentPreset.royalBlue,
      );
      expect(find.text('اللون الحالي'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
