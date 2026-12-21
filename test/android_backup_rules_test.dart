import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('المانيفست يمنع النسخ السحابي ونقل الجهاز معًا', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    // allowBackup=false لوحده لا يوقف النقل المباشر بين جهازين عند كل
    // المصنّعين في أندرويد 12+ — dataExtractionRules هي الحاكمة هناك.
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('قواعد الاستخراج تستثني كل النطاقات في القسمين', () {
    final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml')
        .readAsStringSync();
    expect(rules, contains('<cloud-backup>'));
    expect(rules, contains('<device-transfer>'));
    for (final domain in [
      'root',
      'file',
      'database',
      'sharedpref',
      'external',
    ]) {
      // استثناء في كل قسم: نسخ سحابي ونقل جهاز.
      expect(
        '<exclude domain="$domain"'.allMatches(rules).length,
        2,
        reason: 'نطاق $domain لازم يُستثنى من القسمين',
      );
    }
  });

  test('مستقبِل إجراءات التسجيل غير مُصدَّر على كل الإصدارات', () {
    final main = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    expect(main, contains('ContextCompat.RECEIVER_NOT_EXPORTED'));
    // الصيغة ذات الوسيطين مُصدَّرة افتراضيًا قبل API 33: أي تطبيق كان
    // يقدر يبعت THALAB_REC_CANCEL ويلغي التسجيل.
    expect(main, isNot(contains('registerReceiver(actionReceiver, filter)')));
  });
}
