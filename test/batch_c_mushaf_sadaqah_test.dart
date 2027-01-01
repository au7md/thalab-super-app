// دفعة C: حجم تنزيل المصحف الحقيقي والمسار المرحلي،
// وتصفح الصدقات بالبحث والتصنيف والاختيار المحفوظ.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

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

  group('تصفح الصدقات', () {
    test('84 فكرة فريدة عربي وإنجليزي وتصنيف يغطيها كلها', () {
      for (final locale in [const Locale('ar'), const Locale('en')]) {
        final l10n = lookupAppLocalizations(locale);
        expect(sadaqahFilterIdeas(l10n), hasLength(84));
        expect(sadaqahIdeas(l10n).toSet(), hasLength(84));
        var covered = 0;
        for (var kind = 0; kind < 7; kind++) {
          final inKind = sadaqahFilterIdeas(l10n, kind: kind);
          expect(inKind, isNotEmpty, reason: 'kind $kind');
          covered += inKind.length;
        }
        expect(covered, 84);
      }
    });

    test('بحث عربي مطبّع وبحث إنجليزي وتصنيف معًا', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      // «شجرة» بتاء مربوطة وبدونها تجد الفكرة نفسها.
      expect(sadaqahFilterIdeas(ar, query: 'شجرة'), isNotEmpty);
      expect(
        sadaqahFilterIdeas(ar, query: 'شجره'),
        sadaqahFilterIdeas(ar, query: 'شجرة'),
      );
      expect(sadaqahFilterIdeas(ar, query: 'كلمة-غير-موجودة-أبدًا'), isEmpty);
      final en = lookupAppLocalizations(const Locale('en'));
      expect(sadaqahFilterIdeas(en, query: 'tree'), isNotEmpty);
      // البحث داخل تصنيف لا يخرج عنه.
      for (final i in sadaqahFilterIdeas(ar, query: 'شجرة', kind: 0)) {
        expect(sadaqahIdeaKind(i), 0);
      }
    });

    test('مفاتيح اختيار اليوم في قائمة سماح النسخ الاحتياطي', () {
      expect(isBackupAllowedKey(SadaqahPrefs.selectedIdea), isTrue);
      expect(isBackupAllowedKey(SadaqahPrefs.selectedDay), isTrue);
    });

    testWidgets('التصفح ظاهر والاختيار يُحفظ لبذرة اليوم', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SadaqahPrefs.reminderEnabled: false,
      });
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(appFor(const SadaqahScreen()));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final l10n = lookupAppLocalizations(const Locale('ar'));
      await tester.scrollUntilVisible(
        find.text(l10n.sadaqahBrowseTitle),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('sadaqah_browse_search')), findsOneWidget);
      expect(find.byKey(const Key('sadaqah_browse_kind_-1')), findsOneWidget);
      // اختيار فكرة من التصفح يحفظها في التفضيلات ليومها.
      final idea = find.byKey(const Key('sadaqah_browse_idea_5'));
      await tester.ensureVisible(idea);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(idea);
      await tester.pump(const Duration(milliseconds: 300));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(SadaqahPrefs.selectedIdea), 5);
      expect(
        prefs.getString(SadaqahPrefs.selectedDay),
        sadaqahDayKey(DateTime.now()),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
