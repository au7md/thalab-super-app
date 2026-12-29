// GEN-26: فحص اعتماديات دوري بـDependabot يقرأه أحمد بلا ضجيج:
// ثلاث منظومات (pub/Gradle/GitHub Actions) أسبوعيًا بتوقيت القاهرة،
// minor/patch مجمّعة في PR واحد لكل منظومة، وmajor وحده ظاهرًا،
// وبلا دمج تلقائي — الدمج بقرار أحمد بعد CI أخضر.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final dependabotFile = File('.github/dependabot.yml');
  final guideFile = File('docs/DEPENDENCY_UPDATES.md');

  String section(String src, String ecosystem) {
    final start = src.indexOf('package-ecosystem: "$ecosystem"');
    expect(start, greaterThanOrEqualTo(0), reason: 'منظومة $ecosystem غائبة');
    final next = src.indexOf('package-ecosystem:', start + 1);
    return src.substring(start, next < 0 ? src.length : next);
  }

  test('الملف موجود ويغطي المنظومات الثلاث بمساراتها الحقيقية', () {
    expect(dependabotFile.existsSync(), isTrue);
    final src = dependabotFile.readAsStringSync();
    expect(src, contains('version: 2'));
    expect(
      'package-ecosystem:'.allMatches(src).length,
      3,
      reason: 'ثلاث منظومات فقط: pub وgradle وgithub-actions',
    );
    expect(section(src, 'pub'), contains('directory: "/"'));
    expect(section(src, 'gradle'), contains('directory: "/android"'));
    expect(section(src, 'github-actions'), contains('directory: "/"'));
    // المسارات المعلنة لها ملفات بيان حقيقية في المستودع.
    expect(File('pubspec.yaml').existsSync(), isTrue);
    expect(File('android/settings.gradle.kts').existsSync(), isTrue);
    expect(File('android/app/build.gradle.kts').existsSync(), isTrue);
    expect(Directory('.github/workflows').existsSync(), isTrue);
  });

  test('الفحص أسبوعي الاثنين 9 صباحًا بتوقيت القاهرة وبحد PRs قليل', () {
    final src = dependabotFile.readAsStringSync();
    final limits = {'pub': 3, 'gradle': 3, 'github-actions': 2};
    for (final entry in limits.entries) {
      final s = section(src, entry.key);
      expect(s, contains('interval: "weekly"'), reason: entry.key);
      expect(s, contains('day: "monday"'), reason: entry.key);
      expect(s, contains('time: "09:00"'), reason: entry.key);
      expect(s, contains('timezone: "Africa/Cairo"'), reason: entry.key);
      expect(
        s,
        contains('open-pull-requests-limit: ${entry.value}'),
        reason: '${entry.key}: حد مفتوح قليل حتى لا تغرق القائمة',
      );
    }
  });

  test('minor وpatch مجمّعة، وmajor وحده بلا ignore يخفيه', () {
    final src = dependabotFile.readAsStringSync();
    for (final ecosystem in ['pub', 'gradle', 'github-actions']) {
      final s = section(src, ecosystem);
      expect(s, contains('applies-to: version-updates'), reason: ecosystem);
      expect(s, contains('patterns: ["*"]'), reason: ecosystem);
      expect(
        s,
        contains('update-types: ["minor", "patch"]'),
        reason: '$ecosystem: التجميع للصغير فقط',
      );
      expect(
        s,
        isNot(contains('"major"')),
        reason: '$ecosystem: major لا يدخل مجموعة',
      );
    }
    expect(
      src,
      isNot(contains('\n    ignore:')),
      reason: 'لا ignore يخفي تحديثًا كبيرًا عن أحمد',
    );
    expect(
      src,
      isNot(contains('\n    labels:')),
      reason: 'بلا labels مخصصة: الافتراضية تُنشأ تلقائيًا وتُقرأ',
    );
    expect(src, contains('prefix: "chore"'));
    expect(src, contains('include: "scope"'));
  });

  test('مهلة تهدئة قبل اقتراح إصدار جديد، والأمني لا ينتظرها', () {
    final src = dependabotFile.readAsStringSync();
    for (final ecosystem in ['pub', 'gradle', 'github-actions']) {
      final s = section(src, ecosystem);
      expect(s, contains('semver-major-days: 30'), reason: ecosystem);
      expect(s, contains('semver-minor-days: 7'), reason: ecosystem);
      expect(s, contains('semver-patch-days: 3'), reason: ecosystem);
    }
    final guide = guideFile.readAsStringSync();
    expect(guide, contains('لا تنطبق على إصلاحات الثغرات'));
  });

  test('الدليل يشرح لأحمد التفعيل الأمني والقراءة وبلا دمج تلقائي', () {
    expect(guideFile.existsSync(), isTrue);
    final guide = guideFile.readAsStringSync();
    // تنبيهات/إصلاحات الثغرات إعداد مستودع مرة واحدة، لا سطر YAML.
    expect(guide, contains('Settings'));
    expect(guide, contains('Advanced Security'));
    expect(guide, contains('Dependabot alerts'));
    expect(guide, contains('Dependabot security updates'));
    // طريقة القراءة والقرار.
    expect(guide, contains('الاثنين'));
    expect(guide, contains('major'));
    expect(guide, contains('CI'));
    expect(guide, contains('لا دمج تلقائي'));
    // حدود صريحة: نسخة Flutter المثبتة لا يحدّثها Dependabot.
    expect(guide, contains('Flutter'));
    expect(guide, contains('لا يحدّثها'));
    // الدليل مربوط من SECURITY.md حتى يُوجد.
    final security = File('SECURITY.md').readAsStringSync();
    expect(security, contains('docs/DEPENDENCY_UPDATES.md'));
  });

  test('لا workflow يدمج PRs الاعتماديات تلقائيًا', () {
    for (final entity in Directory('.github/workflows').listSync()) {
      if (entity is! File) continue;
      final src = entity.readAsStringSync();
      expect(
        src.toLowerCase(),
        isNot(contains('dependabot')),
        reason: '${entity.path}: لا أتمتة دمج لـDependabot',
      );
      expect(src, isNot(contains('gh pr merge')), reason: entity.path);
    }
  });
}
