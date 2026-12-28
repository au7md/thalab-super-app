import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/recording_logic.dart';

import 'support/lib_source.dart';

void main() {
  group('AUD-19: فصول القاص تُحفظ على الناتج الجديد', () {
    final trimmer = libSource('lib/features/music/audio_trimmer_screen.dart');
    final save = trimmer.substring(trimmer.indexOf('Future<void> _save()'));

    test(
      'الحفظ يكتب الفصول بمفتاح المسار الفعلي المُصدَّر لا الاسم المطلوب',
      () {
        // التصدير يرجع المسار الفعلي (النظام قد يضيف (1) عند التصادم)؛
        // مفتاح الفصول اسم الملف، فالحفظ بالاسم المطلوب يعلّق الفصول
        // بملف آخر أو يضيّعها.
        expect(save, contains('AudioStudioUtils.saveBookmarks('));
        final callAt = save.indexOf('AudioStudioUtils.saveBookmarks(');
        expect(save.substring(callAt, callAt + 80), contains('exported,'));
        expect(save, isNot(contains('saveBookmarks(outTitle')));
        expect(save, isNot(contains('saveBookmarks(chosenName')));
        expect(save, isNot(contains('saveBookmarks(src,')));
        // بعد نجاح التصدير وقبل إغلاق الشاشة.
        final exportedAt = save.indexOf('if (exported.isEmpty)');
        final savedAt = save.indexOf('AudioStudioUtils.saveBookmarks(');
        expect(exportedAt, greaterThanOrEqualTo(0));
        expect(savedAt, greaterThan(exportedAt));
        expect(savedAt, lessThan(save.indexOf('nav.pop(true)')));
      },
    );

    test('قصّ الحفظ يعيد تخطيط الفصول، والحفظ كما هو يبقيها', () {
      expect(save, contains('remapBookmarksAfterEdit('));
      final remapAt = save.indexOf('remapBookmarksAfterEdit(');
      final remap = save.substring(remapAt, remapAt + 220);
      expect(remap, contains('bookmarks: _bookmarks'));
      expect(remap, contains("mode: 'keep'"));
      expect(remap, contains('start: _start'));
      expect(remap, contains('end: _end'));
      // التخطيط مشروط بقصّ الحفظ وحده؛ بلا قصّ الفصول كما هي.
      expect(save, contains('willEdit'));
      expect(
        remapBookmarksAfterEdit(
          bookmarks: [2, 12, 24, 40],
          mode: 'keep',
          start: 10,
          end: 25,
        ),
        [2, 14],
      );
    });
  });
}
