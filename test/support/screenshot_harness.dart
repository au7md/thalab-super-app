// تهيئة لقطات الشاشة: نفس تهيئة الاختبارات + خط أيقونات Material الحقيقي.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screen_harness.dart';

/// خط الأيقونات مش محزوم في التطبيق (بيجي من Flutter نفسه)، فبنحمّله من SDK.
Future<void> loadIconFont() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/downloads/flutter';
  final f =
      File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (!f.existsSync()) {
    // ignore: avoid_print
    print('WARNING: MaterialIcons font not found at ${f.path}');
    return;
  }
  final loader = FontLoader('MaterialIcons');
  loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await loader.load();
}

Future<void> prepareScreenshots() async {
  await loadFonts();
  await loadIconFont();
  mockPlatformChannels();
}

/// قنوات المنصّة اللي الشاشات بتناديها (مسار الملفات، البوصلة، الإشعارات،
/// الموقع). من غير البدائل دي الاختبار بيفشل بـMissingPluginException،
/// وده عيب في بيئة اللقطات مش في الشاشة نفسها.
void mockPlatformChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => Directory.systemTemp.createTempSync('thalab_shots').path,
  );

  messenger.setMockMethodCallHandler(
    const MethodChannel('hemanthraj/flutter_compass'),
    (call) async => null,
  );
  messenger.setMockStreamHandler(
    const EventChannel('hemanthraj/flutter_compass'),
    MockStreamHandler.inline(
      onListen: (args, sink) => sink.success(<double>[45.0]),
    ),
  );

  for (final name in const [
    'dexterous.com/flutter/local_notifications',
    'flutter.baseflow.com/geolocator',
    'flutter_timezone',
    'plugins.flutter.io/share',
  ]) {
    messenger.setMockMethodCallHandler(
        MethodChannel(name), (call) async => null);
  }
}

/// يلتقط الشاشة كاملة كـPNG.
Future<void> capture(
  WidgetTester t,
  Widget screen,
  String name, {
  bool dark = false,
  double height = 2340,
}) async {
  await renderScreen(t, screen, dark: dark, height: height);
  // الرسائل المنبثقة (زي تذكير تفعيل الإشعارات) بتغطي الشاشة، فبنسيبها تختفي
  // قبل اللقطة عشان الصورة تعرض الشاشة نفسها.
  await t.pump(const Duration(seconds: 5));
  await t.pump(const Duration(milliseconds: 400));
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('screens/$name.png'));
  await unmountScreen(t);
}
