import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/recording_logic.dart';

/// AUD-22: اسم التسجيل كان بدقة ثانية واحدة، فتسجيلان يبدآن في
/// الثانية نفسها (إيقاف وبدء سريع، أو بقاء خاص بعد فشل تصدير)
/// يتشاركان المسار نفسه فيكتب الثاني فوق الأول. ونجاح التصدير
/// كان كاذبًا: فشل التصدير إلى Music يرجع بالمسار الخاص داخل
/// التطبيق، والواجهة تعلن «تم الحفظ في Music» لمجرد أن المسار
/// غير فارغ. العقد: لاحقة فريدة عند التصادم فقط، وتمييز نتيجة
/// الحفظ (مصدَّر / باقٍ داخل التطبيق / فاشل) في الرسالة.
void main() {
  group('اسم تسجيل فريد', () {
    final now = DateTime(2026, 12, 28, 2, 18, 9);

    test('بلا تصادم يبقى الاسم المألوف كما هو', () {
      expect(
        uniqueRecordingLabel(now, const <String>{}),
        'تسجيل_2026-12-28_02-18-09',
      );
    });

    test('تصادم الثانية نفسها يأخذ لاحقة فريدة متزايدة', () {
      expect(
        uniqueRecordingLabel(now, const <String>{'تسجيل_2026-12-28_02-18-09'}),
        'تسجيل_2026-12-28_02-18-09_2',
      );
      expect(
        uniqueRecordingLabel(now, const <String>{
          'تسجيل_2026-12-28_02-18-09',
          'تسجيل_2026-12-28_02-18-09_2',
        }),
        'تسجيل_2026-12-28_02-18-09_3',
      );
    });
  });

  group('تمييز نتيجة الحفظ', () {
    test('مسار Music نجاح تصدير، والخاص بقاء داخل التطبيق', () {
      expect(
        recordingSaveOutcome(
          '/storage/emulated/0/Music/Thalab Recordings/تسجيل_x.m4a',
        ),
        RecordingSaveOutcome.exportedToMusic,
      );
      expect(
        recordingSaveOutcome(
          '/data/user/0/com.au7md.thalab_app/app_flutter/voice_recordings/تسجيل_x.m4a',
        ),
        RecordingSaveOutcome.keptInApp,
      );
      expect(recordingSaveOutcome(''), RecordingSaveOutcome.failed);
      expect(recordingSaveOutcome('   '), RecordingSaveOutcome.failed);
    });
  });

  group('عقد التوصيل', () {
    final flow = File('lib/features/music/voice_recorder_flow_part.dart')
        .readAsStringSync();
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();

    test('البدء يبني الاسم بالدالة الفريدة ضد الموجود فعلًا', () {
      expect(flow, contains('uniqueRecordingLabel('));
      // التصادم يُفحص ضد ملفات المجلد الخاص وقائمة التسجيلات
      // المعروضة (المصدَّرة منها حذف ملفها الخاص بعد التصدير).
      expect(flow, contains('voice_recordings'));
      expect(flow, contains('_recs'));
    });

    test('رسالة الحفظ تميّز النتيجة ولا تدّعي Music للخاص', () {
      expect(flow, contains('recordingSaveOutcome('));
      expect(flow, contains('recorderSavedInAppOnly'));
      // لا إعلان Music بمجرد مسار غير فارغ.
      expect(
        flow,
        isNot(
          contains(
            'if (saved.isNotEmpty) {\n      _toast(l10n.recorderSavedToMusic);',
          ),
        ),
      );
    });

    test('الأصلي يرجع بالخاص عند فشل التصدير كما يفترض التمييز', () {
      expect(kotlin, contains('return exported.ifEmpty { stopped.path }'));
    });

    test('نص البقاء داخل التطبيق موجود بالعربية والإنجليزية', () {
      final ar = File('lib/l10n/app_ar.arb').readAsStringSync();
      final en = File('lib/l10n/app_en.arb').readAsStringSync();
      expect(ar, contains('"recorderSavedInAppOnly"'));
      expect(en, contains('"recorderSavedInAppOnly"'));
    });
  });
}
