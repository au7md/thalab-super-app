// GAL-13: إلغاء أثناء حفظ الفيديو لا يمنعه — بعد آخر فحص لـ
// _cancelRequested كان saveVideo يُنتظر وزر الإلغاء ما زال يعمل،
// فيضغطه المستخدم ويُحفظ الفيديو رغمًا عنه برسالة «تم الحفظ».
// العقد: فحص أخير قبل بدء الحفظ مباشرة، ثم مرحلة حفظ (_saving)
// تُعطّل زر الإلغاء وتُغلق _cancelExport حتى ينتهي الحفظ فعلًا.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final studio = File('lib/features/media/pro_video_studio.dart')
      .readAsStringSync();
  final views = File('lib/features/media/pro_video_studio_views.dart')
      .readAsStringSync();

  String bodyOf(String source, String start, String end) {
    final from = source.indexOf(start);
    expect(from, isNonNegative, reason: 'missing $start');
    final to = source.indexOf(end, from);
    expect(to, greaterThan(from), reason: 'missing $end after $start');
    return source.substring(from, to);
  }

  test('مرحلة الحفظ معلنة وتُصفّر مع بدء كل تصدير', () {
    expect(studio, contains('bool _saving = false;'));
    final begin = bodyOf(studio, 'void _beginExport', 'void _showSnack');
    expect(begin, contains('_saving = false;'));
    expect(begin, contains('_cancelRequested = false;'));
  });

  test('فحص أخير قبل الحفظ ثم _saving قبل saveVideo بلا انتظار بينهما', () {
    final export = bodyOf(
      studio,
      'Future<void> _exportVideo()',
      'Future<void> _exportAudio()',
    );
    final check = export.lastIndexOf('if (_cancelRequested)');
    final saving = export.indexOf('_saving = true');
    final save = export.indexOf('PhotoManager.editor.saveVideo');
    expect(check, isNonNegative);
    expect(saving, greaterThan(check));
    expect(save, greaterThan(saving));
    // بين الفحص الأخير ودخول مرحلة الحفظ لا await يفتح نافذة إلغاء.
    expect(export.substring(check, saving), isNot(contains('await')));
  });

  test('زر الإلغاء معطّل أثناء الحفظ و_cancelExport مغلق في المرحلة نفسها', () {
    expect(
      views,
      contains(
        'onPressed: (_cancelRequested || _saving) ? null : _cancelExport',
      ),
    );
    final cancel = bodyOf(
      studio,
      'Future<void> _cancelExport()',
      'Future<bool> _confirmDiscard()',
    );
    expect(cancel, contains('if (_cancelRequested || _saving) return;'));
  });

  test('انتهاء الحفظ أو فشله يعيد _saving لوضعه مع _exporting', () {
    final export = bodyOf(
      studio,
      'Future<void> _exportVideo()',
      'Future<void> _exportAudio()',
    );
    final finallyBlock = export.substring(export.indexOf('} finally {'));
    expect(finallyBlock, contains('_saving = false;'));
    expect(finallyBlock, contains('_exporting = false;'));
  });
}
