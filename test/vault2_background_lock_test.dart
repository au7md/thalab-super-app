import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

/// M-05 (تدقيق ليلي P2): قفل الخلفية كان مشروطًا بـ
/// `_unlocked || _changing`، فحالة التحقق من الرمز الحالي
/// (`_verifyingCurrent` بلا فتح ولا تغيير) تبقى بعد الذهاب
/// للخلفية والعودة — والمخزن نفسه ما زال مفتوحًا في الذاكرة
/// لأن الدخول للتحقق من داخل الخزنة المفتوحة — والإدخال
/// الجزئي/أول إدخال عند الإعداد يبقيان كذلك. القفل لازم
/// يشمل أي حالة غير مقفولة، وتحقق جارٍ أثناء القفل لا يطبّق
/// نتيجته بعد العودة.
void main() {
  final screen = libSource('lib/features/more/vault2/vault2_screen.dart');
  final lockPart = libSource('lib/features/more/vault2/vault2_lock_part.dart');

  String lockNowBody() {
    final start = screen.indexOf('void _lockNow()');
    expect(start, greaterThanOrEqualTo(0), reason: '_lockNow موجودة');
    final end = screen.indexOf('\n  }', start);
    return screen.substring(start, end);
  }

  test('قفل الخلفية يشمل التحقق الحالي وأي حالة غير مقفولة', () {
    final body = lockNowBody();
    // لا حارس يستثني التحقق الحالي أو الإدخال الجزئي.
    expect(body, isNot(contains('(_unlocked || _changing)')));
    expect(body, contains('_unlocked = false'));
    expect(body, contains('_changing = false'));
    expect(body, contains('_verifyingCurrent = false'));
    expect(body, contains('_drawerOpen = false'));
    // سر جزئي أو أول إدخال لا يبقى بعد الخلفية.
    expect(body, contains('_entered = \'\''));
    expect(body, contains('_first = null'));
    expect(body, contains('_clearSearch()'));
    // المخزن نفسه يُقفل دائمًا: مفتاحه في الذاكرة أثناء التحقق.
    expect(body, contains('_store.lock()'));
  });

  test('أول إعداد بلا خزنة يبقى على اختيار الطريقة بعد الخلفية', () {
    // لا خزنة بعد فلا شيء يُقفل، لكن الإدخال يُمسح (أعلاه)؛
    // اختيار الطريقة يبقى فقط بلا رمز وبلا فهرس يتيم، وأي
    // تغيير/تحقق فوق خزنة قائمة يرجع لشاشة القفل.
    expect(
      lockNowBody(),
      contains('_choosingMethod = !_hasPin && !_orphanIndex;'),
    );
  });

  test('الخلفية تقفل وحراس نوافذ النظام باقية كما هي', () {
    final start = screen.indexOf('void didChangeAppLifecycleState');
    final end = screen.indexOf('\n  }', start);
    final body = screen.substring(start, end);
    expect(body, contains('AppLifecycleState.paused'));
    expect(body, contains('AppLifecycleState.inactive'));
    expect(body, contains('if (_authBusy || _pauseLock) return;'));
    expect(body, contains('_lockNow();'));
  });

  test('تحقق جارٍ أثناء القفل لا يطبّق نتيجته بعد العودة', () {
    // جيل قفل يزيد مع كل قفل، والمسارات المنتظرة تلتقطه قبل
    // الانتظار وتتحقق بعده فلا تفتح/تغيّر في الخلفية.
    expect(lockNowBody(), contains('_lockEpoch++'));
    expect(
      'final epoch = _lockEpoch;'.allMatches(lockPart).length,
      greaterThanOrEqualTo(2),
    );
    expect(
      'epoch != _lockEpoch'.allMatches(lockPart).length,
      greaterThanOrEqualTo(2),
    );
  });
}
