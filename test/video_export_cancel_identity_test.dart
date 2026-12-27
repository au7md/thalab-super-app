// GAL-12: إلغاء تصدير فيديو يسبق حدثه — حدث Transformer الملغي المتأخر
// (onError/onCompleted) كان يمسّ التصدير الجديد: يصفّر حالته ويحذف ناتجه
// ويُنهي نتيجته المنتظرة. العقد: كل حدث محروس بهوية Transformer نفسه،
// والإلغاء يفصل الهوية قبل cancel() فلا يصل الحدث المتأخر لأي حالة حية.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final kt = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/VideoEditChannel.kt',
  ).readAsStringSync();

  String bodyOf(String start, String end) {
    final from = kt.indexOf(start);
    expect(from, isNonNegative, reason: 'missing $start');
    final to = kt.indexOf(end, from);
    expect(to, greaterThan(from), reason: 'missing $end after $start');
    return kt.substring(from, to);
  }

  test('onCompleted محروس بهوية Transformer قبل لمس الحالة أو النتيجة', () {
    final body = bodyOf('override fun onCompleted', 'override fun onError');
    final guard = body.indexOf('if (active !== transformer) return');
    expect(guard, isNonNegative);
    expect(guard, lessThan(body.indexOf('active = null')));
    expect(guard, lessThan(body.indexOf('pending')));
  });

  test('onError محروس بالهوية ولا يحذف ناتج غيره', () {
    final body = bodyOf('override fun onError', '.build()');
    final guard = body.indexOf('if (active !== transformer) return');
    expect(guard, isNonNegative);
    expect(guard, lessThan(body.indexOf('active = null')));
    expect(guard, lessThan(body.indexOf('delete()')));
    // الحذف لناتج هذا التصدير نفسه لا لما يشير إليه activeOutput الآن.
    expect(body, isNot(contains('activeOutput?.let')));
    expect(body, contains('File(output).delete()'));
  });

  test('الإلغاء يفصل الهوية والحالة قبل cancel() ويُنهي نتيجته هو فقط', () {
    final body = bodyOf('private fun cancelActive', 'private fun handleTrim');
    final detach = body.indexOf('active = null');
    final cancel = body.indexOf('.cancel()');
    expect(detach, isNonNegative);
    expect(cancel, greaterThan(detach));
    expect(body.indexOf('pending = null'), lessThan(cancel));
    // نتيجة الملغي تُحفظ محليًا قبل الفصل فلا تُنهى نتيجة تصدير أحدث.
    expect(body, contains('val result = pending'));
    expect(body, contains('result?.error("cancelled"'));
    expect(body, isNot(contains('pending?.error')));
  });

  test('المستمع يرى Transformer نفسه (lateinit) والتقدم محروس أصلًا', () {
    expect(kt, contains('lateinit var transformer: Transformer'));
    expect(kt, contains('if (active !== t) return'));
  });
}
