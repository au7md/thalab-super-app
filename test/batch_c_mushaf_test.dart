// دفعة C: حجم تنزيل المصحف الحقيقي والمسار المرحلي.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('حجم تنزيل المصحف الحقيقي', () {
    test('الكامل 84.8 م.ب لا 177، والمرحلة بضعة ميجا', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(kMushafFullDownloadBytes, 88916808);
      expect(mushafApproxDownloadBytes(604), 88916808);
      expect(mushafFormatSize(ar, mushafApproxDownloadBytes(604)), '84.8 م.ب');
      expect(mushafFormatSize(en, mushafApproxDownloadBytes(604)), '84.8 MB');
      // جزء واحد نحو عشرين صفحة: مرحلة خفيفة أقل من 3 م.ب.
      final juz = mushafApproxDownloadBytes(20);
      expect(juz / (1024 * 1024), lessThan(3));
      expect(juz, lessThan(mushafApproxDownloadBytes(604) ~/ 20));
      // التناسب والحدود: لا تجاوز للكامل مهما زاد العدد.
      expect(mushafApproxDownloadBytes(302) * 2, 88916808);
      expect(mushafApproxDownloadBytes(9999), 88916808);
      expect(mushafApproxDownloadBytes(0), 0);
    });
  });
}
