// عقد محاكاة المعرض المحسنة v2: صوت جهاز، قائمتان، صف ثابت، كروم.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/features/media/system_volume.dart';
import 'package:thalab_app/features/media/video_playback_logic.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('صوت الجهاز', () {
    test('فهرس السحب يبدأ من الحالي ويُحصر عند الكتم والأقصى', () {
      expect(systemVolumeIndexForDrag(fractionalIndex: 10.4, maxIndex: 15), 10);
      expect(systemVolumeIndexForDrag(fractionalIndex: -2, maxIndex: 15), 0);
      expect(systemVolumeIndexForDrag(fractionalIndex: 99, maxIndex: 15), 15);
      expect(const SystemVolumeState(0, 15).isMuted, isTrue);
      expect(const SystemVolumeState(10, 15).fraction, closeTo(2 / 3, 1e-9));
    });

    test('القناة تُرجع الفهرس الفعلي من getState وsetIndex', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemVolume.channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'getState' => {'index': 10, 'maxIndex': 15},
              'setIndex' => {
                'index': (call.arguments as Map)['index'],
                'maxIndex': 15,
              },
              _ => null,
            };
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemVolume.channel, null);
      });

      expect(await SystemVolume.getState(), const SystemVolumeState(10, 15));
      expect(await SystemVolume.setIndex(0), const SystemVolumeState(0, 15));
      expect(calls.map((c) => c.method), ['getState', 'setIndex']);
    });

    test('Kotlin: STREAM_MUSIC وفهرس فعلي وflags=0 وأزرار الجهاز', () {
      final kt = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
      ).readAsStringSync();
      expect(kt, contains('volumeControlStream = AudioManager.STREAM_MUSIC'));
      expect(kt, contains('"getState"'));
      expect(kt, contains('"setIndex"'));
      expect(kt, contains('"maxIndex" to maxVol'));
      expect(kt, contains('AudioManager.STREAM_MUSIC, target, 0'));
      expect(kt, contains('kotlin.math.round'));
    });
  });

  group('تشغيل الفيديو', () {
    test('±10 يتراكم بمجموع ظاهر وهدف واحد', () {
      final seek = CumulativeSeek();
      final t0 = DateTime(2026, 12, 17, 13, 37);
      var r = seek.tap(
        seconds: 10,
        positionMs: 30000,
        durationMs: 120000,
        now: t0,
      );
      expect(r.targetMs, 40000);
      expect(r.totalSeconds, 10);
      r = seek.tap(
        seconds: 10,
        positionMs: 31000,
        durationMs: 120000,
        now: t0.add(const Duration(milliseconds: 300)),
      );
      expect(r.targetMs, 50000);
      expect(r.totalSeconds, 20);
      r = seek.tap(
        seconds: -10,
        positionMs: 45000,
        durationMs: 120000,
        now: t0.add(const Duration(milliseconds: 600)),
      );
      expect(r.targetMs, 40000);
      expect(r.totalSeconds, 10);
      // بعد فاصل طويل يبدأ من الموضع الحالي لا من هدف قديم.
      r = seek.tap(
        seconds: 10,
        positionMs: 80000,
        durationMs: 120000,
        now: t0.add(const Duration(seconds: 5)),
      );
      expect(r.targetMs, 90000);
      expect(r.totalSeconds, 10);
    });

    test('زمن بساعات عند الحاجة', () {
      expect(formatVideoClock(const Duration(seconds: 65)), '01:05');
      expect(
        formatVideoClock(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });
  });

  group('عقد الواجهة v2', () {
    final chrome = File('lib/features/media/media_viewer_chrome.dart')
        .readAsStringSync();
    final screen = File('lib/features/media/media_viewer_screen.dart')
        .readAsStringSync();
    final video = File('lib/features/media/media_viewer_video_page.dart')
        .readAsStringSync();

    test('قائمة متصلة بلا تقسيمات: PDF وشرائح للصور فقط', () {
      // «تحويل إلى PDF» و«عرض الشرائح» داخل شرط الصورة وحدهما،
      // فلا يظهران للفيديو؛ ولا «استخدام كخلفية» ولا «خيارات
      // التشغيل» في القائمة (اختصارها داخل المشغل)، ولا عناوين
      // تقسيم ولا فواصل بين الخيارات.
      final pdfGuard = chrome.indexOf('if (isImage)');
      final pdf = chrome.indexOf("'pdf'", pdfGuard);
      final slideshow = chrome.indexOf("'slideshow'", pdf);
      expect(pdfGuard, greaterThan(-1));
      expect(pdf, greaterThan(pdfGuard));
      expect(slideshow, greaterThan(pdf));
      expect(chrome, isNot(contains("'useAs'")));
      expect(chrome, isNot(contains("'playbackOptions'")));
      expect(chrome, isNot(contains('_menuGroup')));
      expect(chrome, isNot(contains('PopupMenuDivider')));
      expect(chrome, isNot(contains('galleryViewerMenu')));
      expect(chrome, isNot(contains('enabled: isImage')));
      expect(chrome, isNot(contains('reason:')));
      // خيارات التشغيل باقية باختصارها: ترس الإعدادات في الشريط
      // العلوي بجانب الثلاث شرط (طلب أحمد بعد #104) يفتح ورقتها
      // المعنونة خيارات التشغيل من صفحة الفيديو النشطة.
      expect(video, contains('_showPlayerOptions'));
      expect(chrome, contains('Icons.settings_rounded'));
      expect(video, isNot(contains('Icons.settings_rounded')));
      final options = File(
        'lib/features/media/media_viewer_video_options_part.dart',
      ).readAsStringSync();
      expect(options, contains('galleryViewerPlaybackOptions'));
      expect(video, isNot(contains('playbackOptionsRequest')));
    });

    test('الصف السفلي ثابت خارج إخفاء الكروم', () {
      expect(screen, contains('final showBottomBar'));
      expect(screen, contains('ignoring: !showBottomBar'));
      expect(chrome, contains("ValueKey('viewer-fixed-bottom-row')"));
      // ترتيب RTL في الكود يعطي بصريًا: معلومات يسارًا، كبسولة
      // حذف/تحرير/مفضلة وسطًا، مشاركة يمينًا كما في لقطة أحمد.
      final share = chrome.indexOf('Icons.share_outlined');
      final favorite = chrome.indexOf('Icons.favorite_rounded');
      final info = chrome.indexOf('Icons.info_outline_rounded');
      expect(share, lessThan(favorite));
      expect(favorite, lessThan(info));
    });

    test('لا كسب مشغل محفوظ، والصوت من قناة الجهاز', () {
      expect(video, contains('await ctrl.setVolume(1.0)'));
      expect(video, contains('SystemVolume.getState()'));
      expect(video, contains('SystemVolume.setIndex(target)'));
      expect(video, contains("prefs.remove('video_player_volume')"));
      expect(video, isNot(contains("setDouble('video_player_volume'")));
      expect(video, contains('galleryViewerDeviceVolume'));
      expect(video, contains('galleryViewerMuted'));
    });

    test('إخفاء تلقائي وقفل بضغط مطوّل وتعليق قائمة', () {
      expect(screen, contains('Duration(milliseconds: 3500)'));
      expect(screen, contains('onLongPress: () {'));
      expect(chrome, contains('onOpened: () => _setMenuSuspendingVideo(true)'));
      expect(video, contains('ValueListenableBuilder<VideoPlayerValue>'));
    });

    test('لا «إخفاء» في المحرر ولا ترجمته', () {
      final editor = [
        'lib/features/media/photo_editor_screen.dart',
        'lib/features/media/photo_editor_tools.dart',
        'lib/features/media/photo_editor_draw.dart',
        'lib/features/media/photo_editor_logic.dart',
      ].map((p) => File(p).readAsStringSync()).join('\n');
      expect(editor, isNot(contains('PhotoAnnotationKind.cover')));
      expect(editor, isNot(contains('_DrawTool.cover')));
      expect(editor, contains('_DrawTool.eraser'));
      for (final arb in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
        final text = File(arb).readAsStringSync();
        expect(text, isNot(contains('"editorToolCover"')));
        expect(text, isNot(contains('"editorCoverHint"')));
      }
    });
  });
}
