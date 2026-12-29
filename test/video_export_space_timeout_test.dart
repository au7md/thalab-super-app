// GAL-14 (P3): تصدير الفيديو كان بلا فحص مساحة وبلا مهلة: قرص ممتلئ
// يعني معالجة طويلة تنتهي برسالة عامة أو ملف جزئي، وTransformer معلّق
// يعني طبقة «جاري المعالجة» للأبد. العقد: تقدير حجم ومهلة متناسبة مع
// مدة المقطع في منطق نقي، فحص StatFs في الـ native قبل بدء التصدير،
// ومهلة Dart تلغي التصدير عند تجاوزها، ورسالتان صريحتان ar/en.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/video_studio_logic.dart';

void main() {
  group('exportTimeout', () {
    test('مهلة الفيديو تكبر مع مدة المقطع وبحد أدنى وأقصى', () {
      final short = VideoStudioLogic.exportTimeout(
        clipSeconds: 5,
        audioOnly: false,
      );
      final long = VideoStudioLogic.exportTimeout(
        clipSeconds: 300,
        audioOnly: false,
      );
      expect(long, greaterThan(short));
      expect(short.inSeconds, greaterThanOrEqualTo(90));
      // مقطع ساعة لا يعني مهلة ساعات: سقف نصف ساعة.
      final huge = VideoStudioLogic.exportTimeout(
        clipSeconds: 3600,
        audioOnly: false,
      );
      expect(huge.inSeconds, lessThanOrEqualTo(1800));
    });

    test('استخراج الصوت أسرع فمهلته أقصر من الفيديو لنفس المدة', () {
      final video = VideoStudioLogic.exportTimeout(
        clipSeconds: 120,
        audioOnly: false,
      );
      final audio = VideoStudioLogic.exportTimeout(
        clipSeconds: 120,
        audioOnly: true,
      );
      expect(audio, lessThan(video));
      expect(audio.inSeconds, greaterThanOrEqualTo(60));
    });

    test('مدة غير صالحة تعود للحد الأدنى لا لمهلة صفر أو لانهاية', () {
      for (final bad in [0.0, -5.0, double.nan, double.infinity]) {
        final t = VideoStudioLogic.exportTimeout(
          clipSeconds: bad,
          audioOnly: false,
        );
        expect(t.inSeconds, inInclusiveRange(60, 1800), reason: '$bad');
      }
    });
  });

  group('requiredExportBytes / hasEnoughSpace', () {
    test('تقدير الفيديو يتناسب مع حصة المقطع من المصدر مع هامش', () {
      const source = 100 * 1024 * 1024; // 100MiB لفيديو 100 ثانية
      final half = VideoStudioLogic.requiredExportBytes(
        sourceBytes: source,
        clipSeconds: 50,
        totalSeconds: 100,
        audioOnly: false,
      );
      final whole = VideoStudioLogic.requiredExportBytes(
        sourceBytes: source,
        clipSeconds: 100,
        totalSeconds: 100,
        audioOnly: false,
      );
      expect(whole, greaterThan(half));
      // النصف على الأقل حصته النسبية (إعادة الترميز قد تكبر لا تصغر).
      expect(half, greaterThanOrEqualTo(source ~/ 2));
    });

    test('حجم مصدر مجهول يُقدَّر من المدة لا بصفر يمرّر أي قرص ممتلئ', () {
      final est = VideoStudioLogic.requiredExportBytes(
        sourceBytes: 0,
        clipSeconds: 60,
        totalSeconds: 60,
        audioOnly: false,
      );
      expect(est, greaterThan(10 * 1024 * 1024));
    });

    test('الصوت وحده تقديره أصغر بكثير من الفيديو لنفس المقطع', () {
      const source = 100 * 1024 * 1024;
      final video = VideoStudioLogic.requiredExportBytes(
        sourceBytes: source,
        clipSeconds: 60,
        totalSeconds: 60,
        audioOnly: false,
      );
      final audio = VideoStudioLogic.requiredExportBytes(
        sourceBytes: source,
        clipSeconds: 60,
        totalSeconds: 60,
        audioOnly: true,
      );
      expect(audio, lessThan(video ~/ 4));
      expect(audio, greaterThan(0));
    });

    test('مساحة مجهولة لا تمنع، ومعروفة ناقصة تمنع، وكافية تمر', () {
      const required = 50 * 1024 * 1024;
      expect(
        VideoStudioLogic.hasEnoughSpace(
          availableBytes: -1,
          requiredBytes: required,
        ),
        isTrue,
      );
      expect(
        VideoStudioLogic.hasEnoughSpace(
          availableBytes: required - 1,
          requiredBytes: required,
        ),
        isFalse,
      );
      expect(
        VideoStudioLogic.hasEnoughSpace(
          availableBytes: required,
          requiredBytes: required,
        ),
        isTrue,
      );
    });
  });

  group('عقد التوصيل', () {
    final kt = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/VideoEditChannel.kt',
    ).readAsStringSync();
    final dart = File('lib/features/media/pro_video_studio.dart')
        .readAsStringSync();

    test('الـ native يفحص StatFs قبل إلغاء/بدء أي تصدير ويرفض بـ no_space', () {
      expect(kt, contains('StatFs'));
      expect(kt, contains('"no_space"'));
      expect(kt, contains('requiredBytes'));
      final check = kt.indexOf('"no_space"');
      final replace = kt.indexOf(
        'cancelActive(',
        kt.indexOf('private fun handleTrim'),
      );
      final start = kt.indexOf('transformer.start');
      expect(check, isNonNegative);
      expect(check, lessThan(replace));
      expect(check, lessThan(start));
      // رسالة الـ native نفسها ar/en لا إنجليزية فقط.
      expect(kt, contains('مساحة'));
      expect(kt, contains('Not enough storage'));
    });

    test('Dart يمرّر التقدير ويفرض المهلة ويلغي عند تجاوزها', () {
      expect(dart, contains("'requiredBytes'"));
      expect(dart, contains('requiredExportBytes'));
      expect(dart, contains('.timeout('));
      expect(dart, contains('exportTimeout'));
      expect(dart, contains('TimeoutException'));
      // عند المهلة يُلغى الـ native فلا يكمل تصدير يتيم في الخلفية.
      final timeoutAt = dart.indexOf('TimeoutException');
      expect(
        dart.indexOf("invokeMethod('cancel')", timeoutAt),
        greaterThan(timeoutAt),
      );
    });

    test('رسالتا المساحة والمهلة موجودتان ar/en ومولّدتان', () {
      final ar = File('lib/l10n/app_ar.arb').readAsStringSync();
      final en = File('lib/l10n/app_en.arb').readAsStringSync();
      final gen = File('lib/l10n/app_localizations.dart').readAsStringSync();
      for (final key in ['videoStudioNoSpace', 'videoStudioExportTimeout']) {
        expect(ar, contains('"$key"'), reason: 'ar $key');
        expect(en, contains('"$key"'), reason: 'en $key');
        expect(gen, contains('get $key'), reason: 'gen $key');
      }
      expect(dart, contains('videoStudioNoSpace'));
      expect(dart, contains('videoStudioExportTimeout'));
      // كود no_space يُترجم لرسالة المساحة لا للفشل العام.
      expect(dart, contains("'no_space'"));
    });
  });
}
