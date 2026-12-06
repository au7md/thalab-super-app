// لقطات شاشة حقيقية من شجرة الودجت (مش من الموبايل):
// تُستخدم للتأكد إن «المزيد» فيه مدخل خزنة واحد بس، وإن الخزنة الموحّدة
// بتعرض الملاحظات والكبسولات والصور والملفات في شاشة واحدة.
//
// التشغيل: flutter test test/vault_render_test.dart --update-goldens
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/thalab_background.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/vault2_store.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/vault2/vault2_screen.dart';

Future<void> _loadFonts() async {
  Future<void> one(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  }

  await one('ReadexPro', const [
    'assets/google_fonts/ReadexPro-Regular.ttf',
    'assets/google_fonts/ReadexPro-Medium.ttf',
    'assets/google_fonts/ReadexPro-Bold.ttf',
  ]);
  await one('Amiri', const [
    'assets/google_fonts/Amiri-Regular.ttf',
    'assets/google_fonts/Amiri-Bold.ttf',
  ]);

  // خط أيقونات Material حتى تظهر الأيقونات في اللقطات (مش مربعات فاضية).
  try {
    final f = File(
      '/tmp/flutter/bin/cache/artifacts/material_fonts/'
      'MaterialIcons-Regular.otf',
    );
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  } catch (_) {}
}

Widget _app(Widget home, {required bool dark}) {
  final theme = dark ? ThalabTheme.darkTheme : ThalabTheme.lightTheme;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: theme,
    // نفس اللي التطبيق بيعمله في main.dart: الخلفية المرسومة ورا كل الشاشات
    // (الشاشات نفسها backgroundColor: transparent).
    builder: (context, child) =>
        ThalabBackground(child: child ?? const SizedBox.shrink()),
    home: home,
  );
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('render_out/$name.png'),
  );
}

Future<void> _tab(WidgetTester tester, String label) async {
  final f = find.textContaining(label).first;
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f, warnIfMissed: false);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('المزيد: مدخل خزنة واحد فقط (فاتح وغامق)', (tester) async {
    // flutter_test بيستبدل الظلال بخطوط سوداء صلبة افتراضياً
    // (debugDisableShadows = true)، فالكروت تطلع بإطار أسود مش موجود في
    // التطبيق الحقيقي. نرجّع الظلال الحقيقية، ونعيدها قبل نهاية الاختبار.
    debugDisableShadows = false;
    // «استخدمتها مؤخراً» فيها المعرّفين القديمين مع بعض، زي ما كان على جهازه.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'thalab_recent_tools': <String>['vault2', 'vault', 'habits'],
    });
    await tester.binding.setSurfaceSize(const Size(430, 940));

    await tester.pumpWidget(_app(const MoreHubScreen(), dark: false));
    await _settle(tester);

    // فحص البيانات: مدخل واحد بمعرّف vault، ولا وجود لـ vault2.
    final vaultTools = MoreRegistry.all.where((t) => t.id == 'vault').toList();
    expect(vaultTools.length, 1);
    expect(MoreRegistry.byId('vault2'), isNull);
    expect(MoreRegistry.all.where((t) => t.title.contains('خزنة')).length, 1);

    await _shot(tester, 'more_light');

    await tester.pumpWidget(_app(const MoreHubScreen(), dark: true));
    await _settle(tester);
    await _shot(tester, 'more_dark');
    debugDisableShadows = true;
  });

  testWidgets('الخزنة الموحّدة: قفل، ملاحظات، كبسولات', (tester) async {
    debugDisableShadows = false;
    final store = Vault2Store.instance;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      store.lock();
      expect(await store.setup('123456'), isTrue);
      await store.addNote('ملاحظة من الخزنة القديمة', 'نص محفوظ ومشفّر',
          tag: 'حسابات');
      await store.addNote('ملاحظة تانية', 'محتوى تاني', tag: 'دراسة');
      await store.addCapsule(
        'رسالة للمستقبل',
        'افتكر اليوم ده',
        openAtMs:
            DateTime.now().add(const Duration(days: 90)).millisecondsSinceEpoch,
      );
      store.lock();
    });

    await tester.binding.setSurfaceSize(const Size(430, 940));

    await tester.pumpWidget(_app(const Vault2Screen(), dark: false));
    await _settle(tester);
    await _shot(tester, 'vault_locked_light');

    // فتح بالرقم 123456 من لوحة الأرقام الحقيقية (خارج الزمن الوهمي).
    await tester.runAsync(() async {
      for (final d in ['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(d).first);
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      await Future<void>.delayed(const Duration(seconds: 4));
    });
    await _settle(tester);

    await _tab(tester, 'ملاحظات');
    await _settle(tester);
    await _shot(tester, 'vault_notes_light');

    await _tab(tester, 'كبسولات');
    await _settle(tester);
    await _shot(tester, 'vault_capsules_light');

    // نفس الشاشة بالوضع الغامق (نفك الشجرة الأول حتى تُبنى من جديد)
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(_app(const Vault2Screen(), dark: true));
    await _settle(tester);
    await tester.runAsync(() async {
      for (final d in ['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(d).first);
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      await Future<void>.delayed(const Duration(seconds: 4));
    });
    await _settle(tester);
    await _tab(tester, 'ملاحظات');
    await _settle(tester);
    await _shot(tester, 'vault_notes_dark');
    await _tab(tester, 'كبسولات');
    await _settle(tester);
    await _shot(tester, 'vault_capsules_dark');
    debugDisableShadows = true;
  });
}
