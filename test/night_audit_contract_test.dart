import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

/// عقود إصلاحات المراجعة الليلية الساكنة (خارج الويدجت/الأذان/الخزنة):
/// فحص مصدر لأن السلوك (خروج أثناء تشفير، هدف لمس، سجل release)
/// يحتاج منصة/شاشة حقيقية؛ العقد يثبّت نقطة الإصلاح نفسها.
void main() {
  String read(String path) => File(path).readAsStringSync();

  group('النسخ الاحتياطي', () {
    final backup = read('lib/features/more/backup/backup_screen.dart');

    test('التصدير والاستعادة محروسا الدخول المزدوج', () {
      expect(
        backup,
        contains(
          'Future<void> _export({required bool share}) async {\n'
          '    if (_busy) return;',
        ),
      );
      expect(
        backup,
        contains(
          'Future<void> _restore([String? rawOverride]) async {\n'
          '    if (_busy) return;',
        ),
      );
    });

    test('لا مسح متحكم ولا setState بعد await بلا mounted', () {
      expect(backup, contains('if (_encrypt && mounted) {'));
      expect(backup, contains('if (ok != true || !mounted) return;'));
    });

    test('نص الاستعادة يُفك مرة واحدة لا ثلاثًا', () {
      expect('jsonDecodeSafe(raw)'.allMatches(backup).length, 1);
      expect(backup, contains('final sum = _summary(decoded);'));
    });

    test('خطأ استيراد الملف لا يعرض الاستثناء الخام', () {
      expect(backup, isNot(contains("_toast('\$e')")));
      expect(backup, contains('backupRestoreFailed'));
    });
  });

  group('لا debugPrint في release', () {
    for (final path in [
      'lib/features/rafiq/quran_screen.dart',
      'lib/features/music/voice_recorder_screen.dart',
    ]) {
      test(path, () {
        final src = read(path);
        for (final line in src.split('\n')) {
          if (line.contains('debugPrint(')) {
            // إما محروس في السطر نفسه أو داخل كتلة kDebugMode قبله.
            expect(
              line.contains('if (kDebugMode)') ||
                  src.contains('if (kDebugMode) {\n        debugPrint(') ||
                  src.contains('if (kDebugMode) {\n          debugPrint('),
              isTrue,
              reason: line,
            );
          }
        }
        expect(src, contains("show kDebugMode"));
      });
    }
  });

  group('لمس ودلالات', () {
    test('زر رجوع قارئ الأذكار هدفه 48 وشكله 34', () {
      final reader = read('lib/features/rafiq/adhkar_reader_screen.dart');
      final header = reader.substring(
        reader.indexOf('المساحة المحجوزة 48'),
        reader.indexOf('adhkar_position_pill'),
      );
      expect(header, contains('width: 48'));
      expect(header, contains('width: 34'));
      expect(header, contains('Stack('));
      // الحاوية البصرية لم تعد تضغط الزر داخلها.
      expect(header, isNot(contains('child: const BackButton')));
    });

    test('قائمة التسجيل لها تسمية لقارئ الشاشة', () {
      final recorder = libSource(
        'lib/features/music/voice_recorder_screen.dart',
      );
      expect(recorder, contains('tooltip: l10n.musicMoreOptions'));
    });

    test('مفتاح الاهتزاز في الإعدادات محروس بـmounted', () {
      final settings = read(
        'lib/features/more/system/app_settings_screen.dart',
      );
      expect(settings, contains('if (mounted) setState(() => _haptic = v);'));
    });
  });
}
