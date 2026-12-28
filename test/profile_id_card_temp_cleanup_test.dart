import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

/// عقد M-10 (P3): PNG كارت التعريف المؤقت يُحذف في finally
/// بعد المشاركة — نجاحًا أو إلغاءً أو فشلًا — فلا تتراكم
/// نسخ الكارت في مجلد مؤقت مع كل مشاركة.
void main() {
  final profile = libSource(
    'lib/features/more/system/profile_and_settings.dart',
  );
  final start = profile.indexOf('Future<void> _shareIdCard()');
  final end = profile.indexOf('Future<bool> _confirmDiscard()', start);
  final share = profile.substring(start, end);

  test('الملف المؤقت معرّف خارج try فيصل إليه finally', () {
    final declAt = share.indexOf('File? tempFile;');
    final tryAt = share.indexOf('try {');
    expect(start, greaterThanOrEqualTo(0));
    expect(declAt, greaterThanOrEqualTo(0));
    expect(declAt, lessThan(tryAt));
    expect(share, contains('tempFile = File('));
  });

  test('الحذف في finally بعد المشاركة لا قبلها', () {
    final shareAt = share.indexOf('Share.shareXFiles');
    final finallyAt = share.indexOf('} finally {', shareAt);
    final deleteAt = share.indexOf('tempFile.delete()', shareAt);
    expect(shareAt, greaterThanOrEqualTo(0));
    expect(finallyAt, greaterThan(shareAt));
    expect(deleteAt, greaterThan(finallyAt));
    // لا حذف قبل أن تقرأ المنصة الملف للمشاركة.
    expect(share.indexOf('tempFile.delete()'), deleteAt);
  });

  test('فشل الحذف يُسجَّل ولا يُبتلع صامتًا ولا يخفي النتيجة', () {
    expect(share, isNot(contains('catch (_)')));
    expect(share, contains("where: 'profile:id-card-temp-delete'"));
    // حالة المشاركة تُصفَّر في finally نفسه بعد محاولة الحذف.
    final deleteAt = share.indexOf('tempFile.delete()');
    final resetAt = share.indexOf('_sharing = false', deleteAt);
    expect(resetAt, greaterThan(deleteAt));
  });
}
