import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/playback_speed.dart';
import 'package:thalab_app/features/music/long_audio_shelf.dart';

/// AUD-26 (P3): إشعار التلاوة آية بآية كان يعرض تقدّم ملف الآية
/// الواحدة بلا إفصاح فيُقرأ تقدّمًا للسورة، وسرعة الصوتيات مسقوفة
/// 2.5 في الحصر بينما أعلى خيار معروض 2.0 — قيمة مستعادة 2.5
/// تظهر بلا خيار يقابلها. الإصلاح: إفصاح ar/en في عنوان الإشعار
/// الفرعي بوضع آية بآية، وسقف سرعة واحد 2.0 في كل الحصر.
void main() {
  group('سقف سرعة موحّد', () {
    test('الحصر عند أعلى خيار معروض لا فوقه', () {
      expect(audioSpeedMax, 2.0);
      expect(clampAudioSpeed(2.5), 2.0);
      expect(clampAudioSpeed(99), 2.0);
      expect(clampAudioSpeed(0.1), audioSpeedMin);
      expect(clampAudioSpeed(double.nan), 1.0);
      expect(clampAudioSpeed(double.infinity), 1.0);
      // أعلى سرعة رف معروضة هي السقف نفسه.
      expect(longShelfSpeeds.last, audioSpeedMax);
    });

    test('سرعة رف مستعادة فوق السقف تُحصر للسقف', () {
      final items = decodeLongShelf(
        '[{"k":"x","t":"درس","d":3600,"p":0,"v":2.5,"b":[]}]',
      );
      expect(items.single.speed, 2.0);
    });

    test('لا حصر 2.5 ولا 3.0 لسرعة الصوتيات في المصدر', () {
      final music = <String>[
        'lib/features/music/long_audio_shelf.dart',
        'lib/features/music/music_controller_library.dart',
        'lib/features/music/music_controller_playback.dart',
      ].map((p) => File(p).readAsStringSync()).join('\n');
      expect(music, isNot(contains('clamp(0.5, 2.5)')));
      expect(music, contains('clampAudioSpeed'));

      final backup = File('lib/core/backup_prefs.dart').readAsStringSync();
      // audio_speed تُحصر بالسقف الموحّد؛ video_player_speed وحدها
      // تبقى على مداها (قسم المعرض، خارج هذه الوحدة).
      expect(backup, contains("key == 'audio_speed'"));
      expect(
        backup,
        isNot(contains("'audio_speed' || key == 'video_player_speed'")),
      );

      final kotlin = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
      ).readAsStringSync();
      expect(kotlin, contains('speed.coerceIn(0.5f, 2.0f)'));
      expect(kotlin, isNot(contains('speed.coerceIn(0.25f, 3.0f)')));
    });
  });

  group('إفصاح آية بآية في الإشعار', () {
    test('نص الإفصاح موجود عربيًا وإنجليزيًا', () {
      final ar = File('lib/l10n/app_ar.arb').readAsStringSync();
      final en = File('lib/l10n/app_en.arb').readAsStringSync();
      expect(ar, contains('"recitationsNotificationAyahProgress"'));
      expect(en, contains('"recitationsNotificationAyahProgress"'));
      expect(ar, contains('التقدّم للآية الحالية'));
      expect(en, contains('progress is for the current verse'));
    });

    test('المتحكم يفصح في وضع آية بآية فقط', () {
      final controller = File('lib/features/rafiq/recitations_controller.dart')
          .readAsStringSync();
      expect(controller, contains('recitationsNotificationAyahProgress'));
      expect(
        controller,
        contains('settings.ayahMode || !item.reciter.hasFullSurahFile'),
      );
    });
  });
}
