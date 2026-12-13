// المشترك المتبقي (U10): ملاحظات الإصدار وتنسيق الفدان من ARB.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/release_notes.dart';
import 'package:thalab_app/features/more/utilities/geo_math.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('ملاحظات الإصدار باللغتين والعربية كما كانت', () {
    expect(releaseNotesFor('1.1.1', ar)!.first,
        'نسخة مقسومة حسب نوع المعالج، فحجم التحميل أصغر لكل جهاز.');
    expect(releaseNotesFor('1.1.0', ar), hasLength(3));
    expect(releaseNotesFor('99.0.0', ar), isNull);
    for (final line in releaseNotesFor('1.1.1', en)!) {
      expect(arabic.hasMatch(line), isFalse, reason: line);
    }
  });

  test('تنسيق الفدان بلغة الواجهة', () {
    final parts = feddanBreakdown(feddanM2);
    expect(parts.format(ar), '1 فدان  0 قيراط  0.00 سهم');
    expect(parts.format(en), '1 feddan  0 qirat  0.00 sahm');
  });
}
