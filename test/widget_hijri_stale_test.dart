import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-02: الهجري في ويدجت الصلاة كان يجمد بعد 14 يومًا بلا
/// فتح التطبيق: لقطة `hijriDays` تنتهي فيسقط العرض على
/// `hijriLabel` المجمد من يوم اللقطة للأبد. الإصلاح حساب
/// هجري أصلي (أم القرى) في Kotlin عند غياب تطابق اليوم،
/// بنفس إزاحة المستخدم ولغته وأرقامه، وسقوط لتاريخ ميلادي
/// طازج قبل API 26 أو عند أي فشل — لا تاريخ مجمد أبدًا.
void main() {
  String read(String path) => File(path).readAsStringSync();
  const kt = 'android/app/src/main/kotlin/com/au7md/thalab_app';

  test('GEN-02: لا سقوط على هجري مجمد من يوم اللقطة', () {
    final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
    // تطابق اليوم من اللقطة يبقى المصدر الأول الدقيق.
    expect(prayer, contains('optJSONArray("hijriDays")'));
    // المجمد محذوف: لا قراءة hijriLabel إطلاقًا.
    expect(prayer, isNot(contains('optString("hijriLabel")')));
    // بلا تطابق: حساب أصلي لليوم الحالي.
    expect(prayer, contains('ThalabWidgetStore.hijriLine(context)'));
  });

  test('GEN-02: الحساب الأصلي أم القرى بإزاحة المستخدم ولغته', () {
    final store = read('$kt/ThalabWidgetStore.kt');
    expect(store, contains('fun hijriLine(context: Context): String'));
    expect(store, contains('HijrahDate.from'));
    // نفس إزاحة التطبيق مقصوصة بنفس الحد.
    expect(store, contains('flutter.hijri_day_offset'));
    expect(store, contains('coerceIn(-2, 2)'));
    // أسماء الشهور بنفس نصوص التطبيق عربيًا وإنجليزيًا.
    expect(store, contains('محرم'));
    expect(store, contains('ذو الحجة'));
    expect(store, contains('Muharram'));
    expect(store, contains('Dhu al-Hijjah'));
    // قبل API 26 أو عند فشل: تاريخ ميلادي طازج لا مجمد.
    expect(store, contains('Build.VERSION_CODES.O'));
    final at = store.indexOf('fun hijriLine');
    expect(at, greaterThanOrEqualTo(0));
    expect(store.substring(at), contains('dateLine(context)'));
  });

  test('GEN-02: اللقطة لا تحمل هجريًا مجمدًا ميتًا', () {
    final snapshot = read('lib/home_widgets/widget_snapshot_service.dart');
    expect(snapshot, contains("'hijriDays': hijriDays"));
    expect(snapshot, isNot(contains("'hijriLabel':")));
  });
}
