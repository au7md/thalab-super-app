// الملف الشخصي «دفترك الأنيق»: كارت غلاف دفتر فوق فيه الاسم وتاريخ
// الميلاد والمتبقي، وصفحات مسطرة: صورتك أو ثعلبك، اسمك ونبذتك، تفاصيلك،
// ذكر/أنثى فقط بلا خيار ثالث، وحفظ فعلي ونسخ احتياطي.
// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/fox_expression.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/core/user_gender.dart';
import 'package:thalab_app/features/more/system/profile_and_settings.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Widget _app() => const MaterialApp(
  locale: Locale('ar'),
  localizationsDelegates: [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: [Locale('ar'), Locale('en')],
  home: UserProfileScreen(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'أحمد تعلب',
      'profile_bio': 'نبذة قصيرة',
      'profile_mood': 'confident',
      'user_gender': 'male',
      'profile_birthdate': '1995-03-15',
    });
    await ThalabHubService.instance.init(force: true);
  });

  testWidgets('ثمانية تعبيرات وذكر/أنثى فقط وحفظ ينعكس في التخزين', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final ar = lookupAppLocalizations(const Locale('ar'));
    for (final e in FoxExpression.values) {
      expect(find.text(e.labelFor(ar)), findsWidgets, reason: e.id);
    }
    // كارت غلاف الدفتر فوق: الاسم وتاريخ الميلاد والمتبقي ومشاركة.
    expect(find.text(ar.profileNotebookCardSub), findsOneWidget);
    expect(find.textContaining('مارس 1995'), findsOneWidget);
    expect(find.textContaining('متبقي'), findsWidgets);
    expect(find.text(ar.commonShare), findsOneWidget);
    // الصفحات المسطرة، وأول بلاطة «صورتك» من الجهاز.
    expect(find.text(ar.profileStepPhotoTitle), findsOneWidget);
    expect(find.text(ar.profileNameBioTitle), findsOneWidget);
    expect(find.text(ar.profileDetailsTitle), findsOneWidget);
    expect(find.text(ar.profileYourPhoto), findsOneWidget);
    // صورة من جهاز المستخدم بمنتقي النظام موجودة فعليًا.
    expect(find.byIcon(Icons.photo_camera_rounded), findsWidgets);
    for (final e in FoxExpression.values) {
      expect(File(e.asset).existsSync(), isTrue, reason: e.asset);
      expect(File(e.asset).lengthSync(), lessThan(80 * 1024), reason: e.asset);
    }
    expect(find.text('أفضّل عدم القول'), findsNothing);
    expect(find.text(ar.profileMale), findsOneWidget);
    expect(find.text(ar.profileFemale), findsOneWidget);

    await tester.tap(find.text(ar.profileMoodTender).first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(ar.profileFemale));
    await tester.tap(find.text(ar.profileFemale));
    await tester.pumpAndSettle();

    await tester.tap(find.text(ar.profileSaveChanges));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('profile_mood'), 'tender');
    expect(prefs.getString('user_gender'), 'female');
    expect(ThalabHubService.instance.profileMoodId, 'tender');
    expect(ThalabHubService.instance.userGender, UserGender.female);
  });

  testWidgets('الاسم العربي الطويل يلتف في بطاقة الملف وحقل التحرير', (
    tester,
  ) async {
    final longName = List.filled(7, 'عبد الرحمن').join(' ');
    SharedPreferences.setMockInitialValues({
      'user_name': longName,
      'profile_bio': '',
    });
    await ThalabHubService.instance.init(force: true);
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final cardNameFinder = find.byWidgetPredicate(
      (widget) => widget is Text && widget.data == longName,
    );
    expect(cardNameFinder, findsOneWidget);
    final cardName = tester.widget<Text>(
      cardNameFinder,
    );
    expect(cardName.maxLines, 2);
    final nameField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) => widget is TextField && widget.controller?.text == longName,
      ),
    );
    expect(nameField.maxLines, 2);
  });

  test('يوم الميلاد والتعبير يسافران في النسخة ويُستعادان', () async {
    final hub = ThalabHubService.instance;
    await hub.updateProfileBasic(
      name: 'أحمد تعلب',
      bio: 'نبذة',
      photoB64: '',
      colorValue: 0,
      gender: UserGender.female,
      moodId: 'shy',
      birthdate: '2000-05-04',
    );
    final json = await hub.exportBackupJson();
    expect(json, contains('"profileMoodId": "shy"'));
    expect(json, contains('"profileBirthdate": "2000-05-04"'));

    SharedPreferences.setMockInitialValues({});
    await hub.init(force: true);
    expect(await hub.importBackupJson(json), isTrue);
    await hub.init(force: true);
    expect(hub.profileMoodId, 'shy');
    expect(hub.profileBirthdate, '2000-05-04');
    expect(hub.userGender, UserGender.female);
  });
}
