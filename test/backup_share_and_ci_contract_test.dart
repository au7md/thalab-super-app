import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/more/backup/backup_screen.dart';

import 'support/lib_source.dart';

/// عقود F-13 (نسخ احتياطي) وCI (بلا رفع تغطية ميت + قفل إصدار):
/// التسجيل بعد نجاح فعلي فقط، حذف المؤقت دائمًا، رسالة فشل
/// بلا استثناء خام، واختبارات CI بلا `--coverage` ولا رفع تقرير
/// لا يوجد أبدًا (GEN-29).
void main() {
  final backup = libSource('lib/features/more/backup/backup_screen.dart');
  final export = backup.substring(backup.indexOf('Future<void> _export'));

  group('F-13 النسخ الاحتياطي', () {
    test('اسم الملف المؤقت بالثواني وأجزائها فلا يتصادم بالدقيقة', () {
      final a = backupExportFileName(DateTime(2026, 12, 24, 2, 30, 5, 7));
      final b = backupExportFileName(DateTime(2026, 12, 24, 2, 30, 5, 8));
      final c = backupExportFileName(DateTime(2026, 12, 24, 2, 30, 6, 7));
      expect(a, isNot(b));
      expect(a, isNot(c));
      expect(
        backupExportFileName(
          DateTime(2026, 12, 24, 2, 30, 5, 7),
          encrypted: true,
        ),
        endsWith('-encrypted.json'),
      );
    });

    test('لا تسجيل قبل نجاح المشاركة: النجاح وحده يُسجَّل', () {
      final shareAt = export.indexOf('Share.shareXFiles');
      final successAt = export.indexOf('ShareResultStatus.success');
      final recordAt = export.indexOf('_recordLastBackup', shareAt);
      expect(shareAt, greaterThanOrEqualTo(0));
      expect(successAt, greaterThan(shareAt));
      expect(recordAt, greaterThan(successAt));
      // كتابة الحالة في مكان واحد (_recordLastBackup) لا في _export.
      expect(export, isNot(contains("setInt('last_backup_at_ms'")));
      expect("setInt('last_backup_at_ms'".allMatches(backup).length, 1);
    });

    test('النسخ للحافظة يُسجَّل بعد كتابته لا قبلها', () {
      final clipboardAt = export.indexOf('Clipboard.setData');
      final recordAt = export.indexOf('_recordLastBackup', clipboardAt);
      expect(clipboardAt, greaterThanOrEqualTo(0));
      expect(recordAt, greaterThan(clipboardAt));
    });

    test('الملف المؤقت يُحذف في finally مهما كانت النتيجة', () {
      final shareAt = export.indexOf('Share.shareXFiles');
      final finallyAt = export.indexOf('} finally {', shareAt);
      final deleteAt = export.indexOf('tempFile.delete()', shareAt);
      expect(finallyAt, greaterThan(shareAt));
      expect(deleteAt, greaterThan(finallyAt));
    });

    test('رسالة الفشل موطّنة بلا استثناء خام', () {
      expect(backup, isNot(contains("backupCreateFailed('\$e')")));
      expect(backup, contains('_toast(l10n.backupCreateFailed);'));
      // الاستثناء يُسجَّل داخليًا بنوعه فقط كما في الاستيراد.
      expect(backup, contains("where: 'backup:export'"));
      final ar = libSource('lib/l10n/app_ar.arb');
      final en = libSource('lib/l10n/app_en.arb');
      expect(
        ar,
        contains('"backupCreateFailed": "تعذر إنشاء النسخة الاحتياطية"'),
      );
      expect(
        en,
        contains('"backupCreateFailed": "Could not create the backup"'),
      );
    });
  });

  group('CI بلا رفع تغطية ميت وقفل إصدار', () {
    test('الاختبارات بلا --coverage ولا خطوة رفع تقرير', () {
      final ci = File('.github/workflows/ci.yml').readAsStringSync();
      expect(ci, contains('flutter test --concurrency=1'));
      // GEN-29: بلا --coverage لا يوجد lcov أبدًا، فالرفع كان ميتًا.
      expect(ci, isNot(contains('coverage/lcov.info')));
      expect(ci, isNot(contains('Upload coverage')));
      final gitignore = File('.gitignore').readAsStringSync();
      expect(gitignore, contains('\ncoverage/\n'));
    });

    test('مسار الإصدار مقفول التزامن بلا إلغاء للجاري', () {
      final release = File('.github/workflows/release-signed-apk.yml')
          .readAsStringSync();
      final concurrencyAt = release.indexOf('concurrency:');
      expect(concurrencyAt, greaterThanOrEqualTo(0));
      // على مستوى الـworkflow قبل الوظائف، فيغطي البناء والـdraft معًا.
      expect(concurrencyAt, lessThan(release.indexOf('\njobs:')));
      expect(release, contains('group: release-signed-apk'));
      expect(release, contains('cancel-in-progress: false'));
    });
  });
}
