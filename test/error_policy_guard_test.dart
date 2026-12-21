// حارس سياسة الأخطاء: ممنوع `catch (_)` جديد من غير قرار.
//
// كل موضع صامت متبقٍ هو قرار موثّق (حالة متوقعة: JSON مخزّن تالف، قناة
// أصلية مش موجودة، ملف مؤقت، حافظة، فك تشفير بمفتاح غلط…). أي `catch (_)`
// جديد بيكسر العدّ ويفشل الاختبار، فالقرار لازم يكون واعي.
//
// لما تحوّل موضع للتسجيل: قلّل الرقم هنا في نفس الكوميت.
// لما تضيف `catch (_)` جديد بقصد: زوّد الرقم واكتب السبب في وصف الـPR.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عدد `catch (_)` المتوقع لكل ملف — خط الأساس بعد سياسة الأخطاء.
const Map<String, int> _silentCatches = <String, int>{
    'lib/core/adhan_sounds.dart': 2,
    'lib/core/adhkar_progress.dart': 1,
    'lib/core/backup_crypto.dart': 4,
    'lib/core/backup_prefs.dart': 1,
    'lib/core/error_log.dart': 2,
    'lib/core/hub_service_backup.dart': 1,
    'lib/core/image_guard.dart': 1,
    'lib/core/location_places.dart': 1,
    'lib/core/rafiq_notifications_service.dart': 6,
    'lib/core/screen_awake.dart': 1,
    'lib/core/screen_secure.dart': 1,
    'lib/core/study_habits_logic.dart': 3,
    'lib/core/tasbih_stats.dart': 1,
    'lib/core/vault2_crypto.dart': 4,
    'lib/core/vault2_envelope.dart': 1,
    'lib/core/vault2_models.dart': 1,
    'lib/core/vault2_store.dart': 3,
    'lib/core/vault_visibility.dart': 1,
    'lib/features/media/gallery_collage.dart': 1,
    'lib/features/media/gallery_organize.dart': 1,
    'lib/features/media/gallery_screen_load.dart': 1,
    'lib/features/media/gallery_trash.dart': 1,
    'lib/features/media/media_file_info.dart': 3,
    'lib/features/media/media_thumb_cache.dart': 10,
    'lib/features/media/media_viewer_actions.dart': 1,
    'lib/features/media/media_viewer_video_page.dart': 1,
    'lib/features/media/pro_video_studio.dart': 3,
    'lib/features/more/academic/academic_gpa_tab.dart': 1,
    'lib/features/more/backup/backup_screen.dart': 2,
    'lib/features/more/developer_sheet.dart': 1,
    'lib/features/more/focus/focus_dnd.dart': 3,
    'lib/features/more/focus/focus_stats.dart': 1,
    'lib/features/more/focus/pomodoro_screen.dart': 2,
    'lib/features/more/more_hub_screen.dart': 1,
    'lib/features/more/quick_notes_screen.dart': 1,
    'lib/features/more/system/profile_and_settings.dart': 1,
    'lib/features/more/system/report_problem.dart': 1,
    'lib/features/more/utilities/qr_payload.dart': 2,
    'lib/features/more/utilities/quick_tool_bodies_text.dart': 1,
    'lib/features/more/vault2/vault2_actions_part.dart': 2,
    'lib/features/more/vault2/vault2_picker.dart': 2,
    'lib/features/music/audio_channel_hub.dart': 1,
    'lib/features/music/audio_trimmer_screen.dart': 2,
    'lib/features/music/eq_logic.dart': 1,
    'lib/features/music/library_radio.dart': 1,
    'lib/features/music/listening_stats.dart': 2,
    'lib/features/music/long_audio_shelf.dart': 1,
    'lib/features/music/lyrics_logic.dart': 1,
    'lib/features/music/m3u_playlist.dart': 3,
    'lib/features/music/m3u_playlist_sheet.dart': 1,
    'lib/features/music/music_controller_eq.dart': 1,
    'lib/features/music/music_controller_library.dart': 6,
    'lib/features/music/music_controller_playback.dart': 1,
    'lib/features/music/music_lyrics_eq_sheet.dart': 1,
    'lib/features/music/music_sheets.dart': 1,
    'lib/features/music/playlist_logic.dart': 3,
    'lib/features/music/recording_chapters.dart': 1,
    'lib/features/onboarding/onboarding_screen.dart': 1,
    'lib/features/rafiq/adhkar_reader_screen.dart': 1,
    'lib/features/rafiq/quran_mushaf_data.dart': 3,
    'lib/features/rafiq/quran_screen.dart': 1,
    'lib/features/rafiq/rafiqi_screen.dart': 1,
    'lib/home_widgets/widget_snapshot_service.dart': 3,
    'lib/main.dart': 1,
};

void main() {
  test('مفيش catch (_) جديد برة خط الأساس', () {
    final actual = <String, int>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final n = RegExp(r'catch\s*\(\s*_\s*\)')
          .allMatches(entity.readAsStringSync())
          .length;
      if (n > 0) actual[entity.path] = n;
    }

    final added = <String>[];
    final removed = <String>[];
    for (final entry in actual.entries) {
      final expected = _silentCatches[entry.key] ?? 0;
      if (entry.value > expected) {
        added.add('${entry.key}: ${entry.value} بدل $expected');
      } else if (entry.value < expected) {
        removed.add('${entry.key}: ${entry.value} بدل $expected');
      }
    }
    for (final key in _silentCatches.keys) {
      if (!actual.containsKey(key)) removed.add('$key: اختفى');
    }

    expect(added, isEmpty, reason: 'catch (_) جديد من غير قرار:\n${added.join('\n')}');
    expect(removed, isEmpty,
        reason: 'العدد قل — قلّل الرقم هنا في نفس الكوميت:\n${removed.join('\n')}');
  });

  test('الإجمالي مطابق لخط الأساس', () {
    var expected = 0;
    for (final v in _silentCatches.values) {
      expected += v;
    }
    var actual = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      actual += RegExp(r'catch\s*\(\s*_\s*\)')
          .allMatches(entity.readAsStringSync())
          .length;
    }
    expect(actual, expected);
  });
}
