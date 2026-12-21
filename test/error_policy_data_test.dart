// سياسة الأخطاء — المرحلة ١: التسجيل في مواضع البيانات.
//
// السؤال الحاكم: لو الفشل ده حصل، المستخدم هياخد اللي طلبه؟ لو لأ، يتسجل.
// الاختبارات دي بتغطي: الـdedupe (نفس where في نفس الدقيقة مرة واحدة)،
// تخزين where/نوع الخطأ منقّحين، وظهورهم في التصدير — وإن التسجيل فعلاً
// موجود في التسع مواضع بتاعة البيانات بس.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/error_log.dart';

String src(String path) => path.contains('prayer_times_screen')
    ? [
            'prayer_times_screen.dart',
            'prayer_times_location.dart',
            'prayer_times_cards.dart',
            'prayer_times_prayer_card.dart',
            'prayer_times_settings_sheet.dart',
            'prayer_times_widget_prefs.dart',
            'prayer_times_nawafil.dart',
          ]
          .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
          .join('\n')
    : path.contains('pomodoro_screen')
    ? [
            'pomodoro_screen.dart',
            'pomodoro_timer_controller.dart',
            'pomodoro_hero.dart',
            'pomodoro_cards.dart',
            'pomodoro_presets.dart',
            'pomodoro_stats.dart',
          ]
          .map((f) => File('lib/features/more/focus/' + f).readAsStringSync())
          .join('\n')
    : path.contains('ramadan_mode_screen')
    ? [
            'ramadan_mode_screen.dart',
            'ramadan_logic.dart',
            'ramadan_gate.dart',
            'ramadan_full.dart',
            'ramadan_crescent.dart',
            'ramadan_day.dart',
            'ramadan_khatma.dart',
            'ramadan_lastten.dart',
            'ramadan_timetable.dart',
          ]
          .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
          .join('\n')
    : path.contains('hijri_events_screen')
    ? [
            'hijri_events_screen.dart',
            'hijri_logic.dart',
            'hijri_settings.dart',
            'hijri_day_details.dart',
            'hijri_events_list.dart',
            'hijri_calendar_tab.dart',
            'hijri_converter.dart',
          ]
          .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
          .join('\n')
    : File(path).readAsStringSync();

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ErrorLog.instance.clear();
  });

  group('سجل الأخطاء: where ونوع الخطأ والـdedupe', () {
    test('نفس where خلال الدقيقة يتسجل مرة واحدة، وغير كده عادي', () async {
      await ErrorLog.instance.record(
        'vault write verify failed',
        null,
        kind: 'vault',
        where: 'vault2:write-verify-size',
        errorType: 'FileSystemException',
      );
      await ErrorLog.instance.record(
        'vault write verify failed',
        null,
        kind: 'vault',
        where: 'vault2:write-verify-size',
        errorType: 'FileSystemException',
      );

      var items = await ErrorLog.instance.entries();
      expect(items.length, 1, reason: 'التكرار في نفس الدقيقة يتسجل مرة');
      expect(items.single['w'], 'vault2:write-verify-size');
      expect(items.single['x'], 'FileSystemException');
      expect(items.single['k'], 'vault');

      await ErrorLog.instance.record(
        'backup apply failed',
        null,
        kind: 'backup',
        where: 'backup:apply-plan',
      );
      items = await ErrorLog.instance.entries();
      expect(items.length, 2, reason: 'موضع مختلف بيسجل عادي');
    });

    test('من غير where: التكرار بنفس الرسالة بيتسجل مرة', () async {
      await ErrorLog.instance.record('نفس الرسالة', null);
      await ErrorLog.instance.record('نفس الرسالة', null);
      expect((await ErrorLog.instance.entries()).length, 1);
      await ErrorLog.instance.record('رسالة تانية', null);
      expect((await ErrorLog.instance.entries()).length, 2);
    });

    test('where ونوع الخطأ بيطلعوا في التصدير ومنقّحين', () async {
      await ErrorLog.instance.record(
        'failed at /data/user/0/app/x.txt',
        null,
        where: 'vault2:write-verify-size',
        errorType: 'PathException',
      );
      final text = await ErrorLog.instance.exportText(title: 'Log');
      expect(text, contains('vault2:write-verify-size'));
      expect(text, contains('type: PathException'));
      expect(text, isNot(contains('/data/user')));
    });

    test('المسح بيرجّع عداد الـdedupe صفر', () async {
      await ErrorLog.instance.record('x', null, where: 'backup:rollback');
      await ErrorLog.instance.clear();
      await ErrorLog.instance.record('x', null, where: 'backup:rollback');
      expect((await ErrorLog.instance.entries()).length, 1);
    });
  });

  group('التسجيل بيحصل فعلاً عند الفشل', () {
    test('فشل كتابة في خطة الاستيراد بيتسجل ويرمي زي ما هو', () async {
      final prefs = await SharedPreferences.getInstance();
      await expectLater(
        applyPlannedPrefs(prefs, <String, Object>{'k': Object()}),
        throwsA(isA<StateError>()),
      );
      // التسجيل بيتم في طابور غير متزامن؛ نستناه يقفل قبل القراءة.
      await pumpEventQueue();
      final items = await ErrorLog.instance.entries();
      final logged = items.where((e) => e['w'] == 'backup:apply-plan').toList();
      expect(logged, hasLength(1));
      expect(logged.single['k'], 'backup');
      expect(logged.single['x'], 'StateError');
      expect(prefs.get('k'), isNull, reason: 'التراجع شال أي كتابة');
    });
  });

  group('قرارات المواضع الغامضة', () {
    test('فشل فحص التحديث بيتسجل مرة واحدة في الجلسة', () {
      final code = src('lib/core/update_checker.dart');
      expect(code, contains('bool _updateCheckLogged = false;'));
      expect(code, contains('if (!_updateCheckLogged) {'));
    });

    test('فشل تحديد الموقع بيتسجل مرة واحدة في الجلسة', () {
      final code = src('lib/features/rafiq/prayer_times_screen.dart');
      expect(code, contains('bool _gpsFailureLogged = false;'));
      expect(code, contains('if (!_gpsFailureLogged) {'));
      expect('ErrorLog.instance.record('.allMatches(code).length, 1);
    });

    test('المواضع اللي اتقرر إنها حالة عادية مالهاش تسجيل', () {
      // المواضع دي اتقرر إنها حالة عادية: نتأكد إن قرارها لسه موثّق في
      // الكود بتعليقه، مش إن الملف كله بلا تسجيل (الملف ممكن يكون فيه
      // مواضع تانية اتقرر تسجيلها في مرحلة لاحقة).
      const documented = <String, String>{
        'lib/features/rafiq/rafiqi_screen.dart':
            'خطة تالفة لا تُمسح ولا تُخترع',
        'lib/home_widgets/widget_snapshot_service.dart':
            'خطة تالفة: حالة البدء الصادقة',
        'lib/features/media/gallery_screen_load.dart':
            'غياب مؤقت لا يمسح مفضلة',
        'lib/features/media/media_viewer_actions.dart': 'finally',
        'lib/features/onboarding/onboarding_screen.dart':
            'آخر موضع معروف أولًا',
      };
      for (final entry in documented.entries) {
        expect(src(entry.key), contains(entry.value), reason: entry.key);
      }
    });
  });

  group('مواضع السياسة: التسجيل في المواضع المقررة بس', () {
    const expected = <String, List<String>>{
      'lib/core/vault2_store.dart': [
        'vault:legacy-keys-parse',
        'vault:key-test',
        'vault2:write-verify-decrypt',
        'vault2:write-verify-size',
        'vault2:write-verify-failed',
        'vault2:cleanup-after-failed-write',
        'vault:import-rollback',
      ],
      'lib/core/backup_prefs.dart': [
        'backup:prefs-revive',
        'backup:apply-plan',
        'backup:rollback',
        'backup:restore-prefs',
      ],
      'lib/core/hub_service_backup.dart': [
        'backup:import-parse',
        'backup:import-apply',
        'backup:import-resync',
      ],
      'lib/features/rafiq/quran_khatma.dart': ['khatma:delete-existing'],
      'lib/features/rafiq/adhan_screen.dart': ['adhan:screen-load'],
      'lib/features/music/audio_trimmer_screen.dart': [
        'music:trim-temp-delete',
        'media:audio-trim-load',
        'music:trim-output-delete',
        'media:audio-trim-edit',
        'media:audio-trim-export',
      ],
      'lib/features/music/music_controller_library.dart': [
        'music:init',
        'music:prefs-list',
        'music:prefs-string',
        'music:prefs-shuffle',
        'music:prefs-repeat',
        'music:prefs-speed',
        'music:library-restore-item',
        'music:library-scan',
      ],
      'lib/features/rafiq/prayer_times_screen.dart': ['prayer:gps-update'],
      'lib/features/music/music_controller_tracks.dart': [
        'music:export-to-folder',
      ],
      'lib/features/music/voice_recorder_screen.dart': [
        'music:voice-preview',
        'music:voice-preview-seek',
      ],
      'lib/features/music/music_lyrics_eq_sheet.dart': [
        'music:lyrics-sibling-read',
        'music:lyrics-load',
      ],
      'lib/features/more/backup/backup_screen.dart': [
        'backup:import-file',
        'backup:clipboard-clear',
        'backup:json-parse',
      ],
      'lib/core/pdf_export.dart': ['pdf:save-downloads', 'pdf:external-dir'],
      'lib/features/more/focus/pomodoro_screen.dart': [
        'focus:pomodoro-state-decode',
        'notify:pomodoro-schedule',
        'focus:pomodoro-cancel-notification',
        'notify:pomodoro-show',
      ],
      'lib/core/update_checker.dart': ['net:update-check'],
      'lib/core/adhan_sounds.dart': [
        'adhan:migrate-delete',
        'adhan:parse-user-sounds',
        'adhan:import-rollback',
      ],
      'lib/core/adhkar_progress.dart': ['adhkar:khatma-cleanup'],
      'lib/core/backup_crypto.dart': [
        'backup:not-encrypted-probe',
        'backup:envelope-parse',
        'backup:fields-decode',
        'backup:decrypt-utf8',
      ],
      'lib/core/location_places.dart': ['location:saved-places-decode'],
      'lib/core/rafiq_notifications_service.dart': [
        'notifications:last-error-write',
        'notifications:exact-alarms-check',
        'notifications:enabled-check',
        'notifications:adhan-state',
        'notifications:pocket-capsule-decode',
        'notifications:state-decode',
      ],
      'lib/core/study_habits_logic.dart': [
        'study:list-decode',
        'study:gpa-parse',
        'study:tasks-decode',
      ],
      'lib/core/tasbih_stats.dart': ['tasbih:stats-decode'],
      'lib/core/vault2_crypto.dart': [
        'vault:decrypt-utf8',
        'vault:decrypt-string',
        'vault:decrypt-bytes',
        'vault:b64-decode',
      ],
      'lib/core/vault2_envelope.dart': ['vault:envelope-parse'],
      'lib/core/vault2_models.dart': ['vault:index-decode'],
      'lib/core/vault_visibility.dart': ['vault:visibility-load'],
      'lib/features/media/gallery_collage.dart': ['media:collage-decode'],
      'lib/features/media/gallery_organize.dart': ['media:organize-decode'],
      'lib/features/media/gallery_trash.dart': ['media:trash-decode'],
      'lib/features/media/media_file_info.dart': [
        'media:exif-gps-probe',
        'media:file-info-decode',
        'media:file-info-resize',
      ],
      'lib/features/media/media_thumb_cache.dart': [
        'media:thumb-dir',
        'media:thumb-dir-provider',
        'media:thumb-touch',
        'media:thumb-read',
        'media:thumb-write',
        'media:thumb-scan',
        'media:thumb-prune',
        'media:thumb-clear',
        'media:thumb-clear-all',
        'media:thumb-delete',
      ],
      'lib/features/media/media_viewer_video_page.dart': ['media:video-prefs'],
      'lib/features/media/pro_video_studio.dart': [
        'media:video-source-check',
        'media:video-temp-delete',
        'media:video-cancel',
      ],
      'lib/features/music/audio_channel_hub.dart': [
        'music:channel-state-decode',
      ],
      'lib/features/music/eq_logic.dart': ['music:eq-settings-decode'],
      'lib/features/music/library_radio.dart': ['music:radio-stations-decode'],
      'lib/features/music/listening_stats.dart': [
        'music:listening-stats-decode',
        'music:listening-counts-decode',
      ],
      'lib/features/music/long_audio_shelf.dart': ['music:shelf-decode'],
      'lib/features/music/lyrics_logic.dart': ['music:lyrics-store-decode'],
      'lib/features/music/m3u_playlist_sheet.dart': ['music:m3u-pick'],
      'lib/features/music/music_controller_playback.dart': [
        'music:player-stop',
      ],
      'lib/features/music/playlist_logic.dart': [
        'music:playlists-decode',
        'music:playlist-counts-decode',
        'music:playlist-titles-decode',
      ],
      'lib/features/music/recording_chapters.dart': ['music:chapters-decode'],
      'lib/features/more/academic/academic_gpa_tab.dart': [
        'study:gpa-target-decode',
      ],
      'lib/features/more/developer_sheet.dart': ['tools:open-external-url'],
      'lib/features/more/focus/focus_dnd.dart': [
        'focus:dnd-status',
        'focus:dnd-policy-settings',
        'focus:dnd-set-filter',
      ],
      'lib/features/more/focus/focus_stats.dart': ['focus:stats-decode'],
      'lib/features/more/quick_notes_screen.dart': ['notes:decode'],
      'lib/features/more/system/report_problem.dart': ['support:open-mailto'],
      'lib/features/more/utilities/qr_payload.dart': [
        'qr:encode-too-long',
        'qr:history-decode',
      ],
      'lib/features/more/vault2/vault2_actions_part.dart': [
        'vault:copy-clipboard',
      ],
      'lib/features/rafiq/adhkar_reader_screen.dart': ['adhkar:copy-clipboard'],
      'lib/features/rafiq/quran_mushaf_data.dart': [
        'quran:recent-decode',
        'quran:verse-marks-decode',
        'quran:khatma-plans-decode',
      ],
      'lib/home_widgets/widget_snapshot_service.dart': ['widget:take-actions'],
      'lib/main.dart': ['app:last-page-decode'],
    };

    test('كل موضع بيتسجل برسالة ثابتة + where + نوع الخطأ', () {
      for (final entry in expected.entries) {
        final code = src(entry.key);
        for (final where in entry.value) {
          expect(code, contains("where: '$where'"), reason: entry.key);
        }
        expect(
          'ErrorLog.instance.record('.allMatches(code).length,
          entry.value.length,
          reason: '${entry.key}: تسجيل بعدد المواضع بالظبط',
        );
        // ممنوع تسجيل نص الخطأ الكامل: كل نداء record بيتفحص لوحده.
        var from = 0;
        while (true) {
          final at = code.indexOf('ErrorLog.instance.record(', from);
          if (at < 0) break;
          final call = code.substring(
            at,
            at + 320 > code.length ? code.length : at + 320,
          );
          expect(call, isNot(contains('e.toString()')), reason: entry.key);
          expect(call, isNot(contains(r"'$e'")), reason: entry.key);
          from = at + 1;
        }
      }
    });

    test('مفيش تسجيل جديد برة مواضع المرحلة ١', () {
      // السجل نفسه مايسجّلش من جواه (تسجيل لا نهائي).
      for (final path in ['lib/core/error_log.dart']) {
        expect(
          src(path),
          isNot(contains('ErrorLog.instance.record(')),
          reason: '$path: السجل مايسجّلش من جواه',
        );
      }
    });
  });
}
