// طلب أحمد: عند خروجه من التطبيق للشاشة الرئيسية أو أي تطبيق
// آخر — حتى والتطبيق باقٍ في الذاكرة — يقف فيديو المعرض فورًا
// ولا يستمر في الخلفية، ولا يستأنف عند العودة إلا بضغطة تشغيل
// منه. البوابة تُختبر سلوكيًا بانتقالات دورة الحياة، وتوصيلها
// بالمشغلين يُثبَّت بعقد مصدري (المشغل نفسه يحتاج ملفًا وجهازًا).
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/video_playback_logic.dart';

void main() {
  group('بوابة إيقاف فيديو المعرض عند مغادرة التطبيق', () {
    test('في المقدمة التشغيل التلقائي مسموح أصلًا', () {
      final gate = VideoBackgroundPauseGate();
      expect(gate.allowsAutoPlay, isTrue);
      expect(gate.onLifecycle(AppLifecycleState.resumed), isFalse);
      expect(gate.allowsAutoPlay, isTrue);
    });

    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.detached,
    ]) {
      test('$state: إيقاف فوري ولا استئناف عند العودة', () {
        final gate = VideoBackgroundPauseGate();
        // true = على المشغل أن يوقف الآن.
        expect(gate.onLifecycle(state), isTrue);
        expect(gate.isBackgrounded, isTrue);
        expect(gate.allowsAutoPlay, isFalse);
        // العودة للمقدمة لا تأمر بتشغيل ولا تفتح البوابة.
        expect(gate.onLifecycle(AppLifecycleState.resumed), isFalse);
        expect(gate.isBackgrounded, isFalse);
        expect(gate.awaitingUserPlay, isTrue);
        expect(gate.allowsAutoPlay, isFalse);
        // ضغطة التشغيل الصريحة وحدها تفتحها.
        gate.onExplicitUserPlay();
        expect(gate.awaitingUserPlay, isFalse);
        expect(gate.allowsAutoPlay, isTrue);
      });
    }

    test('تسلسل الخروج الواقعي inactive ثم hidden ثم paused يوقف كل مرة', () {
      final gate = VideoBackgroundPauseGate();
      expect(gate.onLifecycle(AppLifecycleState.inactive), isTrue);
      expect(gate.onLifecycle(AppLifecycleState.hidden), isTrue);
      expect(gate.onLifecycle(AppLifecycleState.paused), isTrue);
      expect(gate.onLifecycle(AppLifecycleState.hidden), isTrue);
      expect(gate.onLifecycle(AppLifecycleState.inactive), isTrue);
      expect(gate.onLifecycle(AppLifecycleState.resumed), isFalse);
      expect(gate.allowsAutoPlay, isFalse);
    });

    test('مغادرة قبل اكتمال التهيئة تمنع بدء التشغيل عند جاهزيتها', () {
      final gate = VideoBackgroundPauseGate();
      gate.onLifecycle(AppLifecycleState.paused);
      // اكتملت التهيئة في الخلفية: allowsAutoPlay مغلقة.
      expect(gate.allowsAutoPlay, isFalse);
      gate.onLifecycle(AppLifecycleState.resumed);
      // وحتى بعد العودة لا يبدأ وحده.
      expect(gate.allowsAutoPlay, isFalse);
      gate.onExplicitUserPlay();
      expect(gate.allowsAutoPlay, isTrue);
    });

    test('مغادرة ثانية بعد استئناف المستخدم تعيد الإغلاق', () {
      final gate = VideoBackgroundPauseGate();
      gate.onLifecycle(AppLifecycleState.hidden);
      gate.onLifecycle(AppLifecycleState.resumed);
      gate.onExplicitUserPlay();
      expect(gate.allowsAutoPlay, isTrue);
      expect(gate.onLifecycle(AppLifecycleState.inactive), isTrue);
      gate.onLifecycle(AppLifecycleState.resumed);
      expect(gate.allowsAutoPlay, isFalse);
    });

    test('تصنيف حالات الخلفية يشمل inactive ولا يشمل resumed', () {
      expect(
        VideoBackgroundPauseGate.isBackgroundState(AppLifecycleState.inactive),
        isTrue,
      );
      expect(
        VideoBackgroundPauseGate.isBackgroundState(AppLifecycleState.paused),
        isTrue,
      );
      expect(
        VideoBackgroundPauseGate.isBackgroundState(AppLifecycleState.hidden),
        isTrue,
      );
      expect(
        VideoBackgroundPauseGate.isBackgroundState(AppLifecycleState.detached),
        isTrue,
      );
      expect(
        VideoBackgroundPauseGate.isBackgroundState(AppLifecycleState.resumed),
        isFalse,
      );
    });
  });

  group('توصيل البوابة بمشغلي فيديو المعرض', () {
    String read(String path) => File(path).readAsStringSync();

    String lifecycleBody(String source) {
      final start = source.indexOf('void didChangeAppLifecycleState');
      expect(start, greaterThanOrEqualTo(0));
      // أول إغلاق على مستوى الدالة نفسها (مسافتان) ينهي جسمها.
      final end = source.indexOf('\n  }\n', start);
      return source.substring(start, end < 0 ? source.length : end);
    }

    test('صفحة الفيديو: إيقاف عبر البوابة ولا play عند العودة', () {
      final page = read('lib/features/media/media_viewer_video_page.dart');
      final body = lifecycleBody(page);
      expect(body, contains('_lifecycleGate.onLifecycle(state)'));
      expect(body, contains('_controller?.pause()'));
      expect(body, isNot(contains('.play(')));
      expect(page, isNot(contains('_resumeOnForeground')));
      // كل تشغيل تلقائي (تهيئة/إعادة بناء) مسدود بالبوابة،
      // وضغطة التشغيل الصريحة تفتحها.
      expect(
        '_lifecycleGate.allowsAutoPlay'.allMatches(page).length,
        greaterThanOrEqualTo(2),
      );
      expect(page, contains('_lifecycleGate.onExplicitUserPlay()'));
    });

    test('إغلاق ورقة الخيارات لا يستأنف ما أوقفته الخلفية', () {
      final options = read(
        'lib/features/media/media_viewer_video_options_part.dart',
      );
      expect(options, contains('_lifecycleGate.allowsAutoPlay'));
    });

    test('معاينة استوديو الفيديو: نفس البوابة ولا استئناف تلقائي', () {
      final studio = read('lib/features/media/pro_video_studio.dart');
      final body = lifecycleBody(studio);
      expect(body, contains('_lifecycleGate.onLifecycle(state)'));
      expect(body, contains('_controller.pause()'));
      expect(body, isNot(contains('.play(')));
      expect(studio, isNot(contains('_resumeOnForeground')));
      expect(studio, contains('_lifecycleGate.allowsAutoPlay'));
      final views = read('lib/features/media/pro_video_studio_views.dart');
      expect(
        '_lifecycleGate.onExplicitUserPlay()'.allMatches(views).length,
        greaterThanOrEqualTo(2),
      );
    });
  });
}
