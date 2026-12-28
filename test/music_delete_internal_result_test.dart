import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-13: نتيجة حذف الملف الداخلي (isFileOnly) كانت تُهمل —
/// `if (await f.exists()) await f.delete(); deletedIds.add(t.id);`
/// يحسب المقطع محذوفًا حتى لو كان الملف غائبًا أصلًا (مسار على
/// تخزين غير مركّب يبدو غائبًا)، فيُطهَّر من المفضلة والقوائم
/// والعناوين والكلمات ويُبلَّغ المستخدم بنجاح حذف لم يحدث،
/// ولو عاد الملف عاد مجردًا من تنظيمه.
/// العقد: لا يُحسب محذوفًا إلا ملف كان موجودًا وحُذف وتأكد
/// زواله، وإرجاع حذف الجهاز لا يُقبل منه إلا ما طُلب فعلًا.
void main() {
  final src = File('lib/features/music/music_controller_tracks.dart')
      .readAsStringSync();

  final start = src.indexOf('Future<int> deleteTracks');
  final end = src.indexOf('Future<int> exportToMusicFolder');
  final deleteFn = src.substring(start, end);

  test('غياب الملف الداخلي وحده لا يُحسب حذفًا ناجحًا', () {
    expect(
      deleteFn.contains('if (await f.exists()) await f.delete();'),
      isFalse,
      reason: 'حساب الغائب محذوفًا يطهر تنظيم ملف قد يعود',
    );
    final existsAt = deleteFn.indexOf('if (await f.exists())');
    final deleteAt = deleteFn.indexOf('await f.delete();');
    final verifyAt = deleteFn.indexOf(
      'if (!await f.exists()) deletedIds.add(t.id);',
    );
    expect(existsAt, greaterThanOrEqualTo(0));
    expect(deleteAt, greaterThan(existsAt));
    expect(
      verifyAt,
      greaterThan(deleteAt),
      reason: 'لا يُضاف للمحذوفين إلا بعد تأكد زوال الملف فعلًا',
    );
  });

  test('إرجاع حذف الجهاز لا يُقبل منه إلا معرّف طُلب في هذه الدفعة', () {
    expect(
      deleteFn,
      contains('.where(deviceIds.contains)'),
      reason: 'معرّف لم يُطلب لا يجوز أن يدخل تطهير التنظيم',
    );
  });

  test('تطهير التنظيم يعمل على المحذوف فعلًا وحده', () {
    expect(deleteFn, contains('_purgeFromQueue(deletedIds)'));
    expect(deleteFn, contains('favorites.removeAll(deletedIds)'));
    expect(deleteFn, contains('if (deletedIds.isEmpty) return 0;'));
  });
}
