// بند أحمد 2027-01-01 22:28: تحكم فيديو المعرض كمحاكاة v3 —
// شريط واسع بزرّي ±10 أصغر على طرفيه، وتحت الشريط تدوير وسرعة
// وترس إعدادات أيقونات فقط تعمل فعليًا، وتكبير بإصبعين وهو يعمل
// كأنه صورة بلا كسر سحب الصفحات/الصوت ولا إظهار/إخفاء التحكم
// بإيماءة الإصبعين. المنطق النقي يُختبر سلوكيًا، والتوصيل
// بالواجهة بعقد مصدري (المشغل نفسه يحتاج ملفًا وجهازًا).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/video_playback_logic.dart';

void main() {
  group('سرعات التشغيل', () {
    test('قائمة واحدة لزر السرعة وورقة الإعدادات', () {
      expect(kVideoPlaybackSpeeds, [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]);
    });

    test('نص الزر: الصحيح بلا كسر والكسري كما هو', () {
      expect(formatPlaybackSpeed(1.0), '1x');
      expect(formatPlaybackSpeed(2.0), '2x');
      expect(formatPlaybackSpeed(0.5), '0.5x');
      expect(formatPlaybackSpeed(0.75), '0.75x');
      expect(formatPlaybackSpeed(1.25), '1.25x');
      expect(formatPlaybackSpeed(1.5), '1.5x');
    });
  });

  group('النقرة المزدوجة والتكبير', () {
    test('غير مكبّر: الطرفان بحث ±10 والوسط تكبير', () {
      expect(
        videoDoubleTapAction(zoomed: false, dxFraction: 0.1),
        VideoDoubleTapAction.seekBack,
      );
      expect(
        videoDoubleTapAction(zoomed: false, dxFraction: 0.9),
        VideoDoubleTapAction.seekForward,
      );
      expect(
        videoDoubleTapAction(zoomed: false, dxFraction: 0.5),
        VideoDoubleTapAction.zoomIn,
      );
    });

    test('مكبّر: أي موضع يعيد الحجم الطبيعي', () {
      for (final dx in [0.05, 0.5, 0.95]) {
        expect(
          videoDoubleTapAction(zoomed: true, dxFraction: dx),
          VideoDoubleTapAction.resetZoom,
        );
      }
    });

    test('عتبة اعتبار الصفحة مكبّرة كالصور', () {
      expect(isVideoZoomedScale(1.0), isFalse);
      expect(isVideoZoomedScale(1.02), isFalse);
      expect(isVideoZoomedScale(1.03), isTrue);
      expect(isVideoZoomedScale(4.0), isTrue);
    });

    test('بحث ±10 لا يتجاوز طرفي الفيديو', () {
      final seek = CumulativeSeek();
      final now = DateTime(2027);
      expect(
        seek
            .tap(seconds: -10, positionMs: 4000, durationMs: 60000, now: now)
            .targetMs,
        0,
      );
      seek.reset();
      expect(
        seek
            .tap(seconds: 10, positionMs: 56000, durationMs: 60000, now: now)
            .targetMs,
        60000,
      );
    });
  });

  group('عقد واجهة التحكم v3', () {
    String read(String path) => File(path).readAsStringSync();
    final page = read('lib/features/media/media_viewer_video_page.dart');
    final options = read(
      'lib/features/media/media_viewer_video_options_part.dart',
    );
    final screen = read('lib/features/media/media_viewer_screen.dart');
    final controls = page.substring(
      page.indexOf('Widget _buildVideoControls'),
      page.indexOf('@override\n  Widget build'),
    );

    test('رجوع 10 شمال الشريط وتقدم 10 يمينه باتجاه ثابت', () {
      expect(controls, contains('textDirection: TextDirection.ltr'));
      final back = controls.indexOf('Icons.replay_10_rounded');
      final slider = controls.indexOf('child: Slider(');
      final forward = controls.indexOf('Icons.forward_10_rounded');
      expect(back, greaterThanOrEqualTo(0));
      expect(slider, greaterThan(back));
      expect(forward, greaterThan(slider));
      // أصغر من المحاكاة (48/27) حتى يكبر الشريط: لمس 44 ودائرة 38.
      expect('touchWidth: 44'.allMatches(controls).length, 2);
      expect('visualSize: 38'.allMatches(controls).length, 2);
      expect(controls, contains('trackHeight: 5'));
    });

    test('تحت الشريط: تدوير وسرعة وترس أيقونات فقط بلا أسماء', () {
      final rotate = controls.indexOf('Icons.screen_rotation_rounded');
      final speed = controls.indexOf('formatPlaybackSpeed(_playbackSpeed)');
      final gear = controls.indexOf('Icons.settings_rounded');
      expect(rotate, greaterThanOrEqualTo(0));
      expect(speed, greaterThan(rotate));
      expect(gear, greaterThan(speed));
      // النص الوحيد في التحكم كله هو قيمة السرعة نفسها (1x).
      expect('child: Text('.allMatches(controls).length, 1);
      // أهداف لمس الصف السفلي 48 كاملة (الافتراضي في الدائرة).
      expect(page, contains('double touchWidth = 48'));
      expect(page, contains('height: 48'));
      // كلها تعمل فعليًا لا زخرفة.
      expect(controls, contains('onPressed: _toggleOrientation'));
      expect(controls, contains('onPressed: _showSpeedSheet'));
      expect(controls, contains('onPressed: _showPlayerOptions'));
    });

    test('ورقة السرعة تطبّق وتحفظ بلا إيقاف الفيديو', () {
      final sheet = options.substring(
        options.indexOf('Future<void> _showSpeedSheet'),
        options.indexOf('Future<void> _showPlayerOptions'),
      );
      expect(sheet, contains('kVideoPlaybackSpeeds'));
      expect(sheet, contains('_controller?.setPlaybackSpeed(sp)'));
      expect(sheet, contains('_persistSettings()'));
      expect(sheet, isNot(contains('pause()')));
    });

    test('ورقة الإعدادات فاتح/ليلي لا ليلية ثابتة', () {
      expect(options, contains('ThalabPalette.background(context)'));
      expect(options, contains('ThalabPalette.text(ctx)'));
      expect(options, isNot(contains('ThalabPalette.night')));
      expect(options, isNot(contains('Colors.white')));
    });

    test('تكبير بإصبعين وتحريك المكبّر وإعادة الحجم', () {
      expect(page, contains('InteractiveViewer('));
      expect(page, contains('minScale: 1.0'));
      expect(page, contains('maxScale: 4.0'));
      expect(page, contains('panEnabled: _videoZoomed && !widget.isLocked'));
      expect(page, contains('scaleEnabled: !widget.isLocked'));
      expect(page, contains('onInteractionUpdate'));
      expect(page, contains('onInteractionEnd'));
      expect(page, contains('Icons.zoom_out_map_rounded'));
      expect(page, contains('galleryViewerResetZoom'));
      expect(options, contains('galleryViewerResetZoom'));
    });

    test('إيماءة الإصبعين لا تبدّل التحكم ولا تسرقها الصفحة', () {
      // حارس اللمسة في النقرة والمؤقت المعلّق معًا.
      expect(
        '_tapSuppressedByPinch'.allMatches(page).length,
        greaterThanOrEqualTo(3),
      );
      expect(page, contains('_pendingTapTimer?.cancel()'));
      // قفل تمرير الصفحات من الإصبع الثاني وفكّه عند الرفع.
      expect(page, contains('widget.onZoomChanged(true)'));
      expect(page, contains('widget.onZoomChanged(false)'));
      expect(screen, contains('(_isScreenLocked || _pageZoomed)'));
      expect(screen, contains('onZoomChanged: _onPageZoomChanged'));
      // وهو مكبّر لا مُعرّف سحب صوت ينازع التحريك.
      expect(page, contains('onVerticalDragStart: _videoZoomed ? null'));
    });

    test('التحكم يختفي تلقائيًا أثناء التشغيل ويظهر بلمسة', () {
      expect(screen, contains('Duration(milliseconds: 3500)'));
      expect(screen, contains('_scheduleChromeHide'));
      expect(page, contains('if (widget.chromeVisible && !widget.isLocked)'));
      expect(page, contains('child: _buildVideoControls(val, maxMs, posMs)'));
    });

    test('نص إعادة الحجم عربي وإنجليزي', () {
      expect(read('lib/l10n/app_ar.arb'), contains('galleryViewerResetZoom'));
      expect(read('lib/l10n/app_en.arb'), contains('galleryViewerResetZoom'));
    });
  });
}
