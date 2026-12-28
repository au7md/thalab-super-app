// عقد تصميم رئيسية الموسيقى المعتمد: بحث اختصار، بلا قمر، عنوان يمين.
// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/features/music/music_studio_screen.dart';

import 'support/screen_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadFonts);

  testWidgets('الرئيسية: ثلاثة اختصارات فقط وبلا قمر أو شريط بحث عريض', (
    tester,
  ) async {
    seedPreferences();
    await renderScreen(tester, const MusicStudioScreen());

    // لا قمر ولا حقل بحث عريض في الرئيسية.
    expect(find.byIcon(Icons.bedtime_rounded), findsNothing);
    expect(find.byType(TextField), findsNothing);

    // ثلاثة اختصارات فقط: بحث وتحديث وفرز، بصريًا من اليمين لليسار
    // البحث أقرب للعنوان والفرز أقصى اليسار مكان القمر المحذوف.
    final search = find.byIcon(Icons.search_rounded);
    final refresh = find.byIcon(Icons.refresh_rounded);
    final sort = find.byIcon(Icons.sort_rounded);
    expect(search, findsOneWidget);
    expect(refresh, findsOneWidget);
    expect(sort, findsOneWidget);
    expect(tester.getCenter(sort).dx, lessThan(tester.getCenter(refresh).dx));
    expect(tester.getCenter(refresh).dx, lessThan(tester.getCenter(search).dx));

    // العنوان عند حافة البداية يمينًا مثل «المعرض».
    final title = find.textContaining('الصوتيات');
    expect(title, findsWidgets);
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(tester.getTopRight(title.first).dx, greaterThan(width - 24));

    // اختصار البحث يفتح البحث فعليًا بنفس التلميح، والرجوع يغلقه.
    await tester.tap(search);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('ابحث بالاسم أو المجلد أو المؤدي...'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'أذان');
    await tester.pump();
    expect(find.byIcon(Icons.clear_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pump();
    expect(find.byType(TextField), findsNothing);

    await unmountScreen(tester);
  });

  test('زرا تشغيل وعشوائي أصغر: ارتفاع 40 ومرفوعان لأعلى', () {
    final widgets = File('lib/features/music/music_studio_widgets.dart')
        .readAsStringSync();
    expect(widgets, contains('BoxConstraints(minHeight: 40)'));
    final build = File('lib/features/music/music_studio_build.dart')
        .readAsStringSync();
    expect(build, isNot(contains('_buildSearchField')));
    expect(build, isNot(contains('Icons.bedtime_rounded')));
    expect(build, contains('centerTitle: false'));
  });
}
