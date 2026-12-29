import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-32 (P3): لا 🎉 في نصوص التطبيق.
///
/// القاعدة المعتمدة: بلا ✨/🎉 في التطبيق. بقيت 🎉 في مفتاحين
/// بالعربية والإنجليزية (تنبيه عيد الميلاد وفقاعة «كله جاهز»
/// في الجولة التعريفية) وملفات l10n المولّدة منهما. الحذف
/// يحافظ على المعنى كاملًا: النص نفسه بلا الرمز فقط.
void main() {
  Map<String, dynamic> arb(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

  final ar = arb('lib/l10n/app_ar.arb');
  final en = arb('lib/l10n/app_en.arb');

  test('لا 🎉 في أي قيمة عربية أو إنجليزية', () {
    for (final entry in ar.entries) {
      expect(
        entry.value.toString().contains('🎉'),
        isFalse,
        reason: 'ar/${entry.key}',
      );
    }
    for (final entry in en.entries) {
      expect(
        entry.value.toString().contains('🎉'),
        isFalse,
        reason: 'en/${entry.key}',
      );
    }
  });

  test('لا 🎉 في ملفات l10n المولّدة', () {
    for (final path in const [
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_ar.dart',
      'lib/l10n/app_localizations_en.dart',
    ]) {
      expect(
        File(path).readAsStringSync().contains('🎉'),
        isFalse,
        reason: path,
      );
    }
  });

  test('المعنى محفوظ بعد حذف الرمز', () {
    expect(ar['notifBirthdayBody'], contains('سنة سعيدة مليانة خير'));
    expect(en['notifBirthdayBody'], contains('have a wonderful year'));
    expect(ar['onboardingTourBubbleAllReady'], contains('كله جاهز'));
    expect(en['onboardingTourBubbleAllReady'], contains('All ready'));
  });
}
