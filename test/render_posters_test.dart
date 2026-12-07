// لقطات الشاشات للعرض التقديمي (poster/site) — تُرسم من شجرة الودجت
// ببيانات تجريبية، مش من موبايل حد.
//
// التشغيل: flutter test test/render_posters_test.dart --update-goldens
// الناتج: test/render_out/*.png
//
// مقاسان:
//   1080x2340 (392.7 منطقي عند 2.75) — موبايل حديث
//   714x1528  (357 منطقي عند 2.0)    — نفس مقاس لقطات أحمد بالظبط
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/thalab_background.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/vault2_store.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/qibla_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_screen.dart';
import 'package:thalab_app/features/rafiq/prayer_times_screen.dart';
import 'package:thalab_app/features/rafiq/tasbih_screen.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';
import 'package:thalab_app/features/more/vault2/vault2_screen.dart';
import 'package:thalab_app/main.dart';
import 'package:thalab_app/features/more/academic/academic_hub.dart';
import 'package:thalab_app/features/music/music_studio_screen.dart';
import 'package:thalab_app/features/music/music_controller.dart';
import 'package:thalab_app/features/media/gallery_screen.dart';

Future<void> _loadFonts() async {
  Future<void> one(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  }

  // google_fonts بيسجّل الخطوط تحت أسماء زي ReadexPro_regular/medium/bold،
  // فبنسجّلها كلها عشان ما يروحش للشبكة (اللي مقفولة في الاختبار) ويرجع
  // لخط من غير حروف عربي — اللي كان بيطلع مربعات فاضية.
  GoogleFonts.config.allowRuntimeFetching = false;
  const readex = [
    'assets/google_fonts/ReadexPro-Regular.ttf',
    'assets/google_fonts/ReadexPro-Medium.ttf',
    'assets/google_fonts/ReadexPro-Bold.ttf',
  ];
  for (final fam in const [
    // شريط التنقل السفلي بيعمل TextStyle من غير عائلة خط، فبيرجع للخط
    // الافتراضي (Roboto) اللي مافيهوش حروف عربي في بيئة الاختبار.
    'Roboto',
    'FlutterTest',
    'Ahem',
    'ReadexPro',
    'ReadexPro_regular',
    'ReadexPro_medium',
    'ReadexPro_bold',
    'ReadexPro_semibold',
    'ReadexPro_500',
    'ReadexPro_600',
    'ReadexPro_700',
  ]) {
    await one(fam, readex);
  }
  await one('Amiri', const [
    'assets/google_fonts/Amiri-Regular.ttf',
    'assets/google_fonts/Amiri-Bold.ttf',
  ]);
  for (final fam in const ['AmiriQuran', 'AmiriQuran_regular']) {
    await one(fam, const ['assets/google_fonts/AmiriQuran-Regular.ttf']);
  }

  final home = Platform.environment['HOME'] ?? '';
  for (final p in [
    '$home/flutter/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf',
    '/usr/lib/firefox-esr/fonts/TwemojiMozilla.ttf',
  ]) {
    try {
      final f = File(p);
      if (f.existsSync()) {
        final loader = FontLoader('NotoColorEmoji')
          ..addFont(Future<ByteData>.value(
              ByteData.view(f.readAsBytesSync().buffer)));
        await loader.load();
        break;
      }
    } catch (_) {}
  }
  for (final p in [
    '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '$home/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]) {
    try {
      final f = File(p);
      if (f.existsSync()) {
        final bytes = f.readAsBytesSync();
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
        await loader.load();
        break;
      }
    } catch (_) {}
  }
}

Widget _app(Widget home, {required bool dark}) {
  var theme = dark ? ThalabTheme.darkTheme : ThalabTheme.lightTheme;
  // في الاختبار مفيش شبكة، فـ google_fonts بيرجع لخط من غير حروف عربي.
  // بنثبّت عائلة الخط على الـTTF المرفق + fallback للإيموجي.
  theme = theme.copyWith(
    textTheme: theme.textTheme
        .apply(fontFamily: 'ReadexPro', fontFamilyFallback: ['NotoColorEmoji']),
    primaryTextTheme: theme.primaryTextTheme
        .apply(fontFamily: 'ReadexPro', fontFamilyFallback: ['NotoColorEmoji']),
  );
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
    builder: (context, child) =>
        ThalabBackground(child: child ?? const SizedBox.shrink()),
    home: home,
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('render_out/$name.png'),
  );
}

const _big = Size(1080, 2340);
const _phone714 = Size(714, 1528);


void _mockPhotoManager() {
  final dir = Directory('${Platform.environment['HOME']}/poster/nature');
  final files = dir.listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  Map<String, dynamic> asset(int i) => {
        'id': 'a$i', 'type': 1, 'width': 700, 'height': 700, 'duration': 0,
        'title': files[i % files.length].uri.pathSegments.last,
        'createDt': now - i * 3600, 'modifiedDt': now - i * 3600,
        'mimeType': 'image/jpeg', 'isFavorite': i == 1,
        'relativePath': '/DCIM/Camera', 'orientation': 0, 'subtype': 0,
      };
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('com.fluttercandies/photo_manager'),
    (call) async {
      // ignore: avoid_print
      print('PM ${call.method}');
      switch (call.method) {
        case 'requestPermissionExtend':
          return 3;
        case 'getAssetPathList':
          return {
            'data': [
              {'id': 'all', 'name': 'Recent', 'type': 0,
               'assetCount': files.length, 'modified': now, 'isAll': true,
               'albumType': 1, 'darwinAssetCollectionType': 0,
               'darwinAssetCollectionSubtype': 0},
            ]
          };
        case 'getAssetListPaged':
          return {'data': [for (var i = 0; i < files.length; i++) asset(i)],
                  'totalCount': files.length};
        case 'getAssetCountFromPath':
          return files.length;
        case 'getAssetListRange':
          final a = call.arguments as Map;
          final start = (a['start'] as num?)?.toInt() ?? 0;
          final end = (a['end'] as num?)?.toInt() ?? files.length;
          final list = [
            for (var i = start; i < end && i < files.length; i++) asset(i)
          ];
          return {'data': list, 'totalCount': files.length};
        case 'getThumb':
          final id = (call.arguments as Map)['id'] as String;
          final idx = int.parse(id.substring(1));
          return files[idx % files.length].readAsBytesSync();
        case 'startChangeNotify':
        case 'stopChangeNotify':
          return true;
        default:
          return null;
      }
    },
  );
}

Future<void> _render(
  WidgetTester tester,
  String name,
  Widget screen, {
  bool dark = false,
  Size size = _big,
  double dpr = 2.75,
  Future<void> Function(WidgetTester)? prep,
}) async {
  debugDisableShadows = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpWidget(_app(screen, dark: dark));
  await _settle(tester);
  if (prep != null) {
    await prep(tester);
    await _settle(tester);
  }
  // إضافات المنصة (الحساسات، التوقيت، ملفات الجهاز) مش موجودة في بيئة
  // الاختبار، فبترمي MissingPluginException. بنستهلكها هنا عشان ما تفشّلش
  // التصوير، وبنطبعها للمراجعة.
  Object? err;
  while ((err = tester.takeException()) != null) {
    // ignore: avoid_print
    print('  [swallowed] $err');
  }
  await _shot(tester, name);
  debugDisableShadows = true;
}

// الصفوف الأفقية (اختصارات مواقيت الصلاة، تبويبات الأذكار) بتسكرول، فآخر عنصر
// بيبان مقطوع عند الحافة. منزحّلها شوية قبل التصوير عشان القطع يبقى أقل.
Future<void> _nudgeRows(WidgetTester tester) async {
  final rows = find.byWidgetPredicate(
    (w) => w is ListView && w.scrollDirection == Axis.horizontal,
  );
  final n = rows.evaluate().length;
  for (var i = 0; i < n; i++) {
    await tester.drag(rows.at(i), const Offset(26, 0), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  setUp(() {
    // المصحف محمّل بالكامل: الاختصار يبقى «المصحف محمّل» زي المستخدم الحقيقي.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => '/tmp/thalab_docs',
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mushaf_offline_downloaded': true,
      'mushaf_asked_offline_download': true,
      'mushaf_legacy_png_cleared': true,
      'quran_is_image_mode': false,
      'quran_font_size': 23.0,
    });
  });

  // ---- مقاس 1080 ----
  testWidgets('home 1080', (t) async {
    await _render(t, 'home_light', const MainShellScreen());
  });

  testWidgets('home dark 1080', (t) async {
    await _render(t, 'home_dark', const MainShellScreen(), dark: true);
  });

  testWidgets('quran 1080', (t) async {
    await _render(t, 'quran_light', const QuranScreen());
  });

  testWidgets('adhkar 1080', (t) async {
    await _render(t, 'adhkar_light', const AdhkarScreen(), prep: _nudgeRows);
  });

  testWidgets('prayer 1080', (t) async {
    await _render(t, 'prayer_light', const PrayerTimesScreen(), prep: _nudgeRows);
  });

  testWidgets('qibla 1080', (t) async {
    await _render(t, 'qibla_light', const QiblaScreen());
  });

  testWidgets('tasbih 1080', (t) async {
    await _render(t, 'tasbih_light', const TasbihScreen());
  });

  testWidgets('tools 1080', (t) async {
    await _render(t, 'tools_light', const MoreHubScreen());
  });

  testWidgets('tools dark 1080', (t) async {
    await _render(t, 'tools_dark', const MoreHubScreen(), dark: true);
  });

  // ---- مقاس لقطاته 714 ----
  testWidgets('quran 714', (t) async {
    await _render(t, 'quran_714', const QuranScreen(),
        size: _phone714, dpr: 714 / 360);
  });

  testWidgets('prayer 714', (t) async {
    await _render(t, 'prayer_714', const PrayerTimesScreen(),
        size: _phone714, dpr: 714 / 360, prep: _nudgeRows);
  });

  testWidgets('adhkar 714', (t) async {
    await _render(t, 'adhkar_714', const AdhkarScreen(),
        size: _phone714, dpr: 714 / 360, prep: _nudgeRows);
  });

  testWidgets('home 714', (t) async {
    await _render(t, 'home_714', const MainShellScreen(),
        size: _phone714, dpr: 714 / 360);
  });

  // ---- الخزنة مفتوحة على الملاحظات ----
  testWidgets('vault notes', (t) async {
    debugDisableShadows = false;
    final store = Vault2Store.instance;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      store.lock();
      await store.setup('123456');
      await store.addNote('حساب البنك', 'رقم الحساب وبيانات الدخول محفوظة هنا',
          tag: 'حسابات');
      await store.addNote('كلمات سر قديمة', 'كل اللي محتاج ترجعه', tag: 'حسابات');
      await store.addCapsule('رسالة للمستقبل', 'افتكر اليوم ده',
          openAtMs:
              DateTime.now().add(const Duration(days: 90)).millisecondsSinceEpoch);
      store.lock();
    });

    t.view.physicalSize = _big;
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);

    await t.pumpWidget(_app(const Vault2Screen(), dark: false));
    await _settle(t);

    await t.runAsync(() async {
      for (final d in ['1', '2', '3', '4', '5', '6']) {
        await t.tap(find.text(d).first);
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      await Future<void>.delayed(const Duration(seconds: 4));
    });
    await _settle(t);
    final notes = find.textContaining('ملاحظات').first;
    await t.ensureVisible(notes);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(notes, warnIfMissed: false);
    await _settle(t);
    await _shot(t, 'vault_notes_light');
    debugDisableShadows = true;
  });
  testWidgets('mushaf page reader', (t) async {
    await _render(
      t,
      'mushaf_light',
      QuranPageReaderScreen(initialPage: 3, onDownloadAllRequested: () {}),
    );
  });
  testWidgets('prayer full', (t) async {
    await _render(t, 'prayer_full', const PrayerTimesScreen());
  });
  testWidgets('student hub', (t) async {
    await _render(t, 'student_light', const StudentHubScreen());
  });
  testWidgets('music studio', (t) async {
    await t.runAsync(() async {
      await MusicController.instance.loadLibrary();
    });
    await _render(t, 'music_light', const MusicStudioScreen());
  });
  testWidgets('gallery', (t) async {
    _mockPhotoManager();
    await _render(t, 'gallery_light', const GalleryScreen(),
        prep: (t) async {
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 2));
      });
    });
  });
  testWidgets('dark set', (t) async {
    _mockPhotoManager();
    await t.runAsync(() async {
      await MusicController.instance.loadLibrary();
    });
    await _render(t, 'mushaf_dark', QuranPageReaderScreen(initialPage: 3, onDownloadAllRequested: () {}), dark: true);
    await _render(t, 'qibla_dark2', const QiblaScreen(), dark: true);
    await _render(t, 'gallery_dark2', const GalleryScreen(), dark: true,
        prep: (t) async {
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 2));
      });
    });
    await _render(t, 'music_dark2', const MusicStudioScreen(), dark: true);
  });
}
