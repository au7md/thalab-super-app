import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-29 (P3): خطوة رفع التغطية في CI كانت ميتة — الاختبارات تعمل
/// بلا `--coverage` (معه ينهار الـshell بـsegfault ويعلّق الوظيفة)،
/// فملف `coverage/lcov.info` لا يوجد أبدًا، والرفع كان صامتًا بـ
/// `if-no-files-found: ignore`. حُذفت الخطوة، وبوابات الـlint
/// القائمة (analyze بـflutter_lints + format إجباري) محروسة هنا
/// فلا تختفي بصمت ولا يعود الرفع الميت.
void main() {
  final ci = File('.github/workflows/ci.yml').readAsStringSync();
  final runLines = ci
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.startsWith('run:'))
      .toList();

  group('GEN-29 لا رفع تغطية ميت في CI', () {
    test('لا خطوة Upload coverage ولا lcov ولا upload-artifact في ci.yml', () {
      expect(ci, isNot(contains('Upload coverage')));
      expect(ci, isNot(contains('coverage/lcov.info')));
      expect(ci, isNot(contains('actions/upload-artifact')));
      expect(ci, isNot(contains('if-no-files-found')));
    });

    test('الاختبارات تعمل بلا --coverage في أي أمر run', () {
      expect(runLines, contains('run: flutter test --concurrency=1'));
      expect(
        runLines.where((l) => l.contains('--coverage')),
        isEmpty,
        reason: '--coverage ينهار بـsegfault ويعلّق وظيفة analyze-test',
      );
    });

    test('توليد تغطية محلي يبقى غير متتبَّع في git', () {
      final gitignore = File('.gitignore').readAsStringSync();
      expect(gitignore, contains('\ncoverage/\n'));
    });
  });

  group('GEN-29 بوابات lint قائمة ومحروسة', () {
    test('flutter analyze يعمل وflutter_lints مضمّن', () {
      expect(runLines, contains('run: flutter analyze'));
      final options = File('analysis_options.yaml').readAsStringSync();
      expect(options, contains('include: package:flutter_lints/flutter.yaml'));
    });

    test('format-check إجباري بـdart format --set-exit-if-changed', () {
      expect(ci, contains('\n  format-check:'));
      expect(
        runLines,
        contains(
          'run: dart format --output=none --set-exit-if-changed lib test',
        ),
      );
    });

    test('وظائف CI الأربع كما هي بلا وظيفة جديدة', () {
      for (final job in [
        'analyze-test',
        'format-check',
        'repo-guard',
        'android-build',
      ]) {
        expect(ci, contains('\n  $job:'), reason: 'وظيفة $job مفقودة');
      }
    });
  });

  group('GEN-29 توثيق WORKFLOW صادق عن CI', () {
    test('لا ادعاء --coverage ولا format استشاري', () {
      final workflow = File('docs/WORKFLOW.md').readAsStringSync();
      expect(workflow, isNot(contains('flutter test --coverage')));
      expect(workflow, isNot(contains('استشاري (مش بوابة)')));
    });
  });
}
