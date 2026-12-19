// توطين أوراق الموسيقى والاستوديو (U8أ): العربية حرفيًا كما كانت.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('العربية كما كانت', () {
    expect(ar.musicPlayNext, 'تشغيل بعد الحالي');
    expect(ar.musicDeleteTracksTitle(3), 'حذف 3 مقاطع؟');
    expect(
      ar.musicDeleteTrackBody('أغنية'),
      'سيُحذف "أغنية" من جهازك نهائياً.',
    );
    expect(ar.musicSleepTimer, 'مؤقّت النوم');
    expect(ar.musicMinutesCount(30), '30 دقيقة');
    expect(ar.musicQueueTitle(5), 'قائمة التشغيل الحالية (5)');
    expect(ar.musicAudioTitleCount(12), 'الصوتيات (12)');
    expect(ar.musicSelectedCount(2), 'تم تحديد 2');
    expect(ar.musicSearchHint, 'ابحث بالاسم أو المجلد أو المؤدي...');
    expect(ar.musicEmptyFavoritesTitle, 'لا توجد مقاطع مفضلة بعد');
    expect(
      ar.musicPlaylistSemanticsFull('قائمة تشغيل س', '3 مقاطع'),
      'قائمة تشغيل س، 3 مقاطع',
    );
  });

  test('الإنجليزية بلا عربية', () {
    for (final text in [
      en.musicPlayNext,
      en.musicAddToQueueEnd,
      en.musicDeleteTracksTitle(3),
      en.musicRenameNote,
      en.musicSleepTimerNote,
      en.musicRelaxNote,
      en.musicQueueHint,
      en.musicNothingPlaying,
      en.musicSortName,
      en.musicPermissionSub,
      en.musicEmptyRecordingsSub,
      en.musicEmptyFoldersSub,
      en.musicSearchInFolder('Downloads'),
    ]) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
    }
  });
}
