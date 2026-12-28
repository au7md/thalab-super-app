import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-03 (P2): «بعدها» في ويدجت الصلاة المربعة كان يُشتق من
/// خانات اليوم وحده مع الالتفاف لأولها، فقبل العشاء يعرض فجر
/// اليوم الماضي (وقت مضى) وبعد العشاء شروق اليوم الماضي،
/// وتمييز العمود القادم في الواسعة بالمفتاح وحده كان يميّز
/// فجر اليوم بعد العشاء رغم أن القادم فجر الغد. التالي
/// والذي بعده من كل الخانات المخزنة، والتمييز باللحظة نفسها.
void main() {
  const kotlinDir = 'android/app/src/main/kotlin/com/au7md/thalab_app';
  final store = File('$kotlinDir/ThalabWidgetStore.kt').readAsStringSync();
  final widget = File('$kotlinDir/ThalabPrayerCombinedWidget.kt')
      .readAsStringSync();

  test('GEN-03: الخانة التالية من كل الخانات لا من اليوم', () {
    final at = store.indexOf('fun slotAfter');
    expect(
      at,
      greaterThanOrEqualTo(0),
      reason: 'لا توجد slotAfter في مخزن الويدجت',
    );
    final body = store.substring(at, at + 220);
    expect(body, contains('slots(context).firstOrNull { it.atMs > afterMs }'));
    expect(body, isNot(contains('todaySlots')));
  });

  test('GEN-03: «بعدها» من slotAfter بلا التفاف لخانات اليوم', () {
    expect(widget, contains('ThalabWidgetStore.slotAfter(context, next.atMs)'));
    expect(
      widget,
      isNot(contains('indexOfFirst { it.first == state.nextKey }')),
    );
    expect(widget, isNot(contains('state.today.firstOrNull()')));
  });

  test('GEN-03: تمييز العمود القادم باللحظة لا بالمفتاح', () {
    expect(widget, contains('slot?.third == state.nextAtMs'));
    expect(widget, isNot(contains('slot?.first == state.nextKey')));
  });
}
