// توطين المسجل ونماذج/متحكم الموسيقى (U8ب).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('العربية كما كانت وصيغ الجمع سليمة', () {
    expect(ar.recorderStudioTitle, 'استوديو التسجيل');
    expect(ar.recorderMyRecordings(4), 'تسجيلاتي (4)');
    expect(ar.recorderQualitySaver, 'موفّرة');
    expect(ar.musicResumeFrom('02:05'), 'نكمل من 02:05');
    expect(tracksCountLocalized(ar, 0), 'فارغة');
    expect(tracksCountLocalized(ar, 1), 'مقطع واحد');
    expect(tracksCountLocalized(ar, 2), 'مقطعان');
    expect(tracksCountLocalized(ar, 5), '5 مقاطع');
    expect(tracksCountLocalized(ar, 20), '20 مقطعاً');
    expect(fmtTotalLocalized(ar, 3 * 3600 + 20 * 60), '3 س 20 د');
    expect(fmtTotalLocalized(ar, 45 * 60), '45 د');
  });

  test('الإنجليزية بلا عربية', () {
    expect(tracksCountLocalized(en, 0), 'Empty');
    expect(tracksCountLocalized(en, 1), '1 track');
    expect(tracksCountLocalized(en, 5), '5 tracks');
    expect(fmtTotalLocalized(en, 3 * 3600 + 20 * 60), '3h 20m');
    for (final text in [
      en.recorderMicPermission,
      en.recorderCancelBody,
      en.recorderBackgroundNote,
      en.recorderEmpty,
      en.musicSleepTimerActivated('Focus session', 25),
      en.musicRecordingsSubtitle,
    ]) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
    }
  });
}
