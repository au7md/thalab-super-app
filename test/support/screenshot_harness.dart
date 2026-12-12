// تهيئة لقطات الشاشة: نفس تهيئة الاختبارات + خط أيقونات Material الحقيقي.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screen_harness.dart';

/// خط الأيقونات مش محزوم في التطبيق (بيجي من Flutter نفسه)، فبنحمّله من SDK.
Future<void> loadIconFont() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/downloads/flutter';
  final f = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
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
}

/// يلتقط الشاشة كاملة كـPNG.
Future<void> capture(WidgetTester t, Widget screen, String name) async {
  await renderScreen(t, screen);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/$name.png'));
  await unmountScreen(t);
}
