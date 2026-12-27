import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-04: حذف الصوت بالمسار الخام كان يسبق موافقة النظام —
/// `deleteDeviceAudios` يمسح كل `paths` بـ `File.delete()` قبل
/// `createDeleteRequest`، فرفض المستخدم نافذة النظام لا ينقذ
/// الملف إن كان مساره قابلًا للكتابة، ولا يُبلَّغ عنه محذوفًا.
/// العقد: لا حذف خام إلا لمملوك نجح حذفه من MediaStore، أو بعد
/// موافقة النظام، أو قبل أندرويد 10 حيث لا موافقة نظام أصلًا
/// وتأكيد التطبيق الداخلي هو الموافقة.
void main() {
  final kt = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  String segment(String from, String to) {
    final start = kt.indexOf(from);
    if (start < 0) throw StateError('غير موجود: $from');
    final end = kt.indexOf(to, start);
    if (end <= start) throw StateError('غير موجود بعد $from: $to');
    return kt.substring(start, end);
  }

  final deleteFn = segment(
    'private fun deleteDeviceAudios',
    'private fun requestNextRecoverableDelete',
  );

  test('لا حلقة حذف خام على كل المسارات قبل موافقة النظام', () {
    expect(
      deleteFn.contains('for (path in paths)'),
      isFalse,
      reason: 'حذف خام غير مشروط يجعل رفض موافقة النظام بلا معنى',
    );
    // المسار مقترن بمعرّفه بالفهرس، لا قائمة مستقلة تُمسح كلها.
    expect(deleteFn, contains('paths.getOrNull(index)'));
  });

  test('الحذف الخام تنظيف فقط بعد نجاح MediaStore للمملوك', () {
    final owned = deleteFn.indexOf('rows > 0');
    final cleanup = deleteFn.indexOf('deleteRawLeftover(path)');
    expect(owned, greaterThanOrEqualTo(0));
    expect(
      cleanup,
      greaterThan(owned),
      reason: 'تنظيف المسار الخام يجب أن يتبع نجاح حذف المملوك',
    );
    // الباقي يذهب لموافقة النظام بمساره، لا للحذف الخام.
    expect(deleteFn, contains('remaining.add(Triple(id, uri, path))'));
    expect(deleteFn, contains('MediaStore.createDeleteRequest'));
  });

  test('بعد الرفض لا حذف: التنظيف الخام داخل RESULT_OK فقط', () {
    final result = segment(
      'if (requestCode == REQ_DELETE_AUDIOS)',
      'Vault2Picker.handleResult',
    );
    final cleanups = 'deleteRawLeftover('.allMatches(result).length;
    expect(cleanups, 2, reason: 'تنظيف لفرع أندرويد 10 وفرع 11+ فقط');
    var from = 0;
    for (var i = 0; i < cleanups; i++) {
      final at = result.indexOf('deleteRawLeftover(', from);
      final okBefore = result.lastIndexOf('RESULT_OK', at);
      expect(
        okBefore,
        greaterThanOrEqualTo(0),
        reason: 'تنظيف خام بلا موافقة نظام قبله في نفس الفرع',
      );
      from = at + 1;
    }
  });

  test('قبل أندرويد 10 وحده بديل خام، ويُحسب فقط إن زال الملف فعلًا', () {
    expect(deleteFn, contains('Build.VERSION.SDK_INT < Build.VERSION_CODES.Q'));
    final legacy = deleteFn.substring(
      deleteFn.indexOf('Build.VERSION.SDK_INT < Build.VERSION_CODES.Q'),
    );
    expect(legacy, contains('deleteRawLeftover(item.third)'));
    expect(
      legacy,
      contains('!File(item.third).exists()'),
      reason: 'لا يُبلَّغ محذوفًا من لم يزل ملفه',
    );
  });

  test('المتصلان يرسلان ids وpaths متوازيين بنفس الترتيب', () {
    final music = File('lib/features/music/music_controller_tracks.dart')
        .readAsStringSync();
    expect(music, contains("'ids': deviceIds"));
    expect(music, contains("'paths': devicePaths"));
    final recorder = File('lib/features/music/voice_recorder_flow_part.dart')
        .readAsStringSync();
    expect(recorder, contains("'ids': <String>[r.id]"));
    expect(recorder, contains("'paths': <String>[r.path]"));
  });
}
