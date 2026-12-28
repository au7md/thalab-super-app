// GEN-28: التحليل يشمل الاختبارات — لا استبعاد لـ test/** في
// analysis_options.yaml حتى لا تختبئ أخطاء الاختبارات عن بوابة CI.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('analysis_options لا يستبعد test من التحليل', () {
    final src = File('analysis_options.yaml').readAsStringSync();
    final excludes = RegExp(
      r'^\s*-\s*"?([^"\n]+)"?\s*(?:#.*)?$',
      multiLine: true,
    ).allMatches(src).map((m) => m.group(1)!.trim()).toList();
    expect(
      excludes.where((e) => e == 'test/**' || e.startsWith('test/')),
      isEmpty,
      reason: 'استبعاد test من التحليل يخفي أخطاء الاختبارات (GEN-28)',
    );
  });
}
