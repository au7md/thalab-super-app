import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';

/// ADH-10 (P3): بدء الهدوء بعد الفجر (٦ صباحًا والفجر ٥ مثلًا) كان
/// يجعل النافذة ٢٣ ساعة — اليوم كله تقريبًا بلا أي تحذير، فتُكتم
/// التنبيهات غير الأذانية كلها بصمت. التحذير يظهر في سطر الهدوء
/// نفسه (ar/en) متى غطّت النافذة أكثر من نصف اليوم، ويبقى اختيار
/// المستخدم محترمًا بلا قيد صامت يغيّر ما اختاره.
void main() {
  bool warns(int h, int m, {int fajr = 5 * 60}) =>
      quietWindowCoversMostOfDay(startHour: h, startMin: m, fajrMinutes: fajr);

  test('بدء بعد الفجر صباحًا يغطي اليوم كله تقريبًا فيُحذَّر', () {
    expect(warns(6, 0), isTrue); // ٢٣ ساعة حتى فجر الغد
    expect(warns(9, 30), isTrue);
    expect(warns(12, 0), isTrue); // ١٧ ساعة
    expect(warns(16, 0), isTrue); // ١٣ ساعة
  });

  test('بدء ليلي معتاد لا تحذير عليه', () {
    expect(warns(23, 0), isFalse); // الافتراضي: ٦ ساعات
    expect(warns(21, 0), isFalse);
    expect(warns(18, 0), isFalse); // ١١ ساعة
    expect(warns(1, 0), isFalse); // بعد منتصف الليل: ٤ ساعات
  });

  test('الحد نصف اليوم بالضبط: ١٢ ساعة لا تحذير، ودقيقة فوقها تحذير', () {
    expect(warns(17, 0), isFalse); // ١٧:٠٠ حتى ٥:٠٠ = ١٢ ساعة
    expect(warns(16, 59), isTrue);
    expect(warns(5, 0), isFalse); // البدء عند الفجر نفسه: نافذة فارغة
  });

  test('فجر مختلف يحرّك الحد معه', () {
    // فجر ٣:٣٠ صيفًا: بدء ١٥:٣٠ = ١٢ ساعة بالضبط، وقبله بدقيقة أطول.
    expect(warns(15, 30, fajr: 3 * 60 + 30), isFalse);
    expect(warns(15, 29, fajr: 3 * 60 + 30), isTrue);
    expect(warns(23, 0, fajr: 3 * 60 + 30), isFalse);
  });

  test('التحذير موصّل بسطر الهدوء ونصه موجود ar/en والمولّدات', () {
    final quiet = File('lib/features/rafiq/notifications_hub_quiet.dart')
        .readAsStringSync();
    expect(quiet, contains('quietWindowCoversMostOfDay'));
    expect(quiet, contains('notifQuietLongWindowWarning'));
    for (final path in [
      'lib/l10n/app_ar.arb',
      'lib/l10n/app_en.arb',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_ar.dart',
      'lib/l10n/app_localizations_en.dart',
    ]) {
      expect(
        File(path).readAsStringSync(),
        contains('notifQuietLongWindowWarning'),
        reason: path,
      );
    }
  });
}
