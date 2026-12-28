// GAL-11: تهيئة فيديو بصيغة غير مدعومة كانت بلا مهلة، فالدوّار
// يدور للأبد بلا رسالة. التهيئة الآن بمهلة صريحة ونتيجة مصنّفة
// (جاهز/فشل/انتهت المهلة)، وخطأ متأخر بعد المهلة لا يهرب غير معالَج،
// ورسالة الصيغة موجودة عربيًا وإنجليزيًا.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/video_playback_logic.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('GAL-11 مهلة تهيئة الفيديو', () {
    test('المهلة الافتراضية محدودة ومعقولة لملف محلي', () {
      expect(kVideoInitTimeout, const Duration(seconds: 15));
    });

    test('تهيئة تكتمل في وقتها تُعيد ready بلا خطأ', () async {
      final result = await initializeVideoWithTimeout(() async {});
      expect(result.outcome, VideoInitOutcome.ready);
      expect(result.error, isNull);
    });

    test('تهيئة ترمي (صيغة غير مدعومة) تُعيد failed مع الخطأ', () async {
      final boom = StateError('unsupported format');
      final result = await initializeVideoWithTimeout(() async => throw boom);
      expect(result.outcome, VideoInitOutcome.failed);
      expect(result.error, same(boom));
    });

    test('تهيئة لا تكتمل أبدًا تنتهي بالمهلة لا بالدوّار للأبد', () async {
      final result = await initializeVideoWithTimeout(
        () => Future<void>.delayed(const Duration(days: 1)),
        timeout: const Duration(milliseconds: 30),
      );
      expect(result.outcome, VideoInitOutcome.timedOut);
      expect(result.error, isNull);
    });

    test('نجاح متأخر بعد المهلة لا يغيّر النتيجة', () async {
      var completed = false;
      final result = await initializeVideoWithTimeout(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        completed = true;
      }, timeout: const Duration(milliseconds: 20));
      expect(result.outcome, VideoInitOutcome.timedOut);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(completed, isTrue);
    });

    test('خطأ متأخر بعد المهلة يُبتلع ولا يهرب غير معالَج', () async {
      final result = await initializeVideoWithTimeout(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        throw StateError('late codec error');
      }, timeout: const Duration(milliseconds: 10));
      expect(result.outcome, VideoInitOutcome.timedOut);
      // لو هرب الخطأ المتأخر غير معالَج لفشل هذا الاختبار نفسه.
      await Future<void>.delayed(const Duration(milliseconds: 90));
    });
  });

  group('GAL-11 رسالة الصيغة', () {
    test('عربي وإنجليزي بلا خلط', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(
        ar.galleryViewerVideoUnsupportedFormat,
        'تعذّر تشغيل هذا الفيديو — قد تكون صيغته غير مدعومة على هذا الجهاز',
      );
      expect(
        en.galleryViewerVideoUnsupportedFormat,
        "This video couldn't be played — its format may not be supported "
        'on this device',
      );
      expect(
        RegExp(r'[\u0600-\u06FF]')
            .hasMatch(en.galleryViewerVideoUnsupportedFormat),
        isFalse,
      );
    });
  });
}
