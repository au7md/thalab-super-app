import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-05: نبضة الويدجت لا تعيد بناء كل المزوّدات والدرجات كل
/// دقيقة. بصمة محتوى ظاهر لكل ويدجت موضوعة، ونبضة الدقيقة
/// لويدجت الصلاة وحدها، والثابتة عند حدود قسم الأذكار فقط، مع
/// بقاء عدّاد الصلاة والصلاة القادمة كما هما.
void main() {
  String read(String path) => File(path).readAsStringSync();
  const kt = 'android/app/src/main/kotlin/com/au7md/thalab_app';

  test('البصمة تتخطى غير المتغير والقسر يبقى للتحديث الصريح', () {
    final updater = read('$kt/ThalabWidgetUpdater.kt');
    // مرور النبضة يتخطى من لم تتغير بصمته، والصريح قسري.
    expect(
      updater,
      contains('fun updateAll(context: Context, force: Boolean)'),
    );
    expect(updater, contains('updateAll(context, force = true)'));
    expect(
      updater,
      contains('prefs.getString("fp_\$id", null) == fingerprint'),
    );
    // بصمة فارغة عند أي فشل: لا ختم ولا تخطٍّ، إعادة بناء آمنة.
    expect(updater, contains('fingerprint.isNotEmpty()'));
    // بطاقة السقوط لا تُختم فتعيد النبضة التالية المحاولة.
    expect(updater, contains('safeBuildResult'));
    expect(
      updater,
      contains('recordFingerprint(context, id, fingerprint, false)'),
    );
    // حذف الويدجت يمسح بصمتها.
    expect(updater, contains('override fun onDeleted'));
    expect(updater, contains('clearFingerprints(context, appWidgetIds)'));
  });

  test('مادة البصمة هي مدخلات الرسم الظاهر نفسها', () {
    final updater = read('$kt/ThalabWidgetUpdater.kt');
    final store = read('$kt/ThalabWidgetStore.kt');
    // نفس ملف المتجر ومفاتيحه حرفيًا، بلا نسخة ثانية من البيانات.
    for (final key in ['"thalab_widgets"', '"slots_json"', '"snapshot_json"']) {
      expect(updater, contains(key), reason: key);
      expect(store, contains(key), reason: key);
    }
    // لغة التطبيق والمنطقة واليوم وإزاحة الهجري والاتجاه والمقاس.
    expect(updater, contains('ThalabLocale.isEnglish(context)'));
    expect(updater, contains('TimeZone.getDefault().id'));
    expect(updater, contains('ThalabWidgetStore.dayKey(0)'));
    expect(updater, contains('"flutter.hijri_day_offset"'));
    expect(updater, contains('configuration.orientation'));
    expect(updater, contains('OPTION_APPWIDGET_MIN_WIDTH'));
    expect(updater, contains('OPTION_APPWIDGET_MAX_HEIGHT'));
  });

  test('الدقيقة للصلاة وحدها بمن يرسمها فعلًا', () {
    final updater = read('$kt/ThalabWidgetUpdater.kt');
    final tombstones = read('$kt/ThalabWidgetTombstones.kt');
    // المعتمدة وثلاثة tombstones تفوّضها: هي وحدها دقيقة الحساسية.
    for (final cls in [
      'ThalabPrayerNightWidgetReceiver',
      'ThalabPrayerWidgetReceiver',
      'ThalabPrayerDayWidgetReceiver',
      'ThalabHijriWidgetReceiver',
    ]) {
      expect(updater, contains('$cls::class.java'), reason: cls);
    }
    expect(
      'ThalabPrayerNightWidgetReceiver().build'.allMatches(tombstones).length,
      3,
    );
    // دقيقة العدّاد + لحظة القادمة: منبّه وقت الصلاة داخل
    // الدقيقة نفسها لا يُتخطى بالبصمة.
    expect(
      updater,
      contains('"m\${base.nowMs / 60000L}|next\${base.nextAtMs}"'),
    );
    expect(updater, contains('ThalabWidgetStore.nextSlot(context, now)'));
    // المنبّه الدقيق عند القادمة باقٍ ومقصور على ويدجت صلاة موضوعة.
    expect(updater, contains('if (!hasPrayer) {'));
    // وإزالة آخر ويدجت صلاة تلغي منبّهها الدقيق.
    expect(
      'am.cancel(refreshPending(context, REQ_REFRESH))'
          .allMatches(updater)
          .length,
      greaterThanOrEqualTo(2),
    );
    expect(updater, contains('setExactAndAllowWhileIdle'));
  });

  test('الثابتة بلا نبضة دقيقة: حدود قسم الأذكار فقط', () {
    final updater = read('$kt/ThalabWidgetUpdater.kt');
    final widgets = read('$kt/ThalabWidgets.kt');
    // حدود القسم في البصمة هي حدود وجهة الأذكار نفسها.
    for (final range in ['hour in 4..6', 'hour in 7..14', 'hour in 15..19']) {
      expect(updater, contains(range), reason: range);
      expect(widgets, contains(range), reason: range);
    }
    expect(updater, contains('"a\${base.adhkar}"'));
    expect(updater, contains('intArrayOf(4, 7, 15, 20)'));
    expect(updater, contains('nextAdhkarBoundaryMs'));
    // الدقيقة تعود فقط لصلاة موضوعة أو بناء ساقط ينتظر محاولة.
    expect(updater, contains('if (hasPrayer || needsRetry)'));
  });

  test('مستقبل النبضة: المنبّه بالبصمة وباقي الأحداث قسرية', () {
    final receiver = read('$kt/ThalabWidgetRefreshReceiver.kt');
    expect(
      receiver,
      contains('intent.action == ThalabWidgetUpdater.ACTION_REFRESH'),
    );
    // GEN-07: العمل المؤجل بسياق التطبيق لا سياق البث.
    expect(receiver, contains('updateAll(appContext, force = !pulse)'));
    // إعادة تفسير المنطقة قبل الرسم باقية (ADH-02).
    expect(receiver, contains('reinterpretSlotsForTimezone(appContext)'));
  });

  test('درجة الشريط تُبنى مرة واحدة لمقاسيها', () {
    final theme = read('$kt/ThalabWidgetTheme.kt');
    expect('bind(Variant.STRIP)'.allMatches(theme).length, 1);
    expect(theme, contains('SizeF(110f, 70f) to strip'));
    expect(theme, contains('SizeF(250f, 70f) to strip'));
    // الدرجتان الأخريان باقيتان كما هما للانشر عند التحجيم.
    expect(theme, contains('bind(Variant.SQUARE)'));
    expect(theme, contains('bind(Variant.WIDE)'));
  });

  test('عدّاد الصلاة الظاهر لم يتغير: Chronometer ونص الدقيقة', () {
    final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
    final updater = read('$kt/ThalabWidgetUpdater.kt');
    expect(prayer, contains('custom.countdownSeconds'));
    expect(
      prayer,
      contains('"%d:%02d".format(totalMinutes / 60, totalMinutes % 60)'),
    );
    expect(updater, contains('setChronometerCountDown(viewId, true)'));
    expect(prayer, contains('relativeText(context, state.nextAtMs)'));
    expect(prayer, contains('state.progress'));
  });
}
