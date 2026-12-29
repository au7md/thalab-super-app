// M-02: خريطة الإعدادات كانت سجلًا ميتًا بلا مستهلك واجهة
// وانحرفت عن الشاشة الفعلية (المظهر واللغة فقط)، فحُذفت
// ومراجعها. هذا الحارس يمنع عودتها أو عودة أي مرجع لها.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('لا ملف خريطة إعدادات ولا مرجع لها في lib', () {
    expect(File('lib/core/settings_map.dart').existsSync(), isFalse);
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      if (source.contains('settings_map') ||
          source.contains('kSettingsMap') ||
          source.contains('SettingsSection') ||
          source.contains('SettingsDestination') ||
          source.contains('SettingsAnchor') ||
          source.contains('searchSettingsMap') ||
          source.contains('groupSettingsEntries')) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
