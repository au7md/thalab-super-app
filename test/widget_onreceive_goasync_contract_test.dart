import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-07 (P3): عمل الويدجت الثقيل (بناء RemoteViews لكل
/// الموضوعة وقراءة prefs/JSON وجدولة المنبهات) كان يجري
/// متزامنًا على الخيط الرئيسي داخل onReceive، فيعرّض البث
/// لمهلة النظام ويجمّد الواجهة إن كانت العملية حية. العقد:
/// goAsync محدود النطاق — مساعد واحد بخيط واحد وطابور محدود،
/// وpending.finish() دائمًا، ولا قفل يقظة ولا عمل خارج
/// مستقبلات الويدجت الثلاثة.
void main() {
  const kt = 'android/app/src/main/kotlin/com/au7md/thalab_app';
  String read(String name) => File('$kt/$name').readAsStringSync();

  final updater = read('ThalabWidgetUpdater.kt');
  final refresh = read('ThalabWidgetRefreshReceiver.kt');
  final widgets = read('ThalabWidgets.kt');

  group('GEN-07 goAsync محدود للويدجت', () {
    test('مساعد واحد: goAsync وخيط واحد وطابور محدود وfinish دائمًا', () {
      expect(updater, contains('object ThalabWidgetAsync'));
      expect(updater, contains('receiver.goAsync()'));
      // خيط واحد مسلسل: لا سباق بصمات/رسم بين بثّين.
      expect(updater, contains('ThreadPoolExecutor('));
      expect(updater, contains('ArrayBlockingQueue'));
      // الإنهاء في finally حتى لو رمى العمل، وعند رفض الطابور
      // الممتلئ يُنهى البث بدل تعليقه حتى مهلة النظام.
      expect(updater, contains('} finally {'));
      expect(updater, contains('pending.finish()'));
      expect(updater, contains('RejectedExecutionException'));
      // محدود: لا قفل يقظة ولا محرك Flutter في هذا المسار.
      expect(updater, isNot(contains('WakeLock')));
      expect(updater, isNot(contains('FlutterEngine')));
    });

    test('مستقبل التحديث: إعادة التفسير والرسم داخل goAsync لا متزامنًا', () {
      expect(refresh, contains('ThalabWidgetAsync.run(this)'));
      expect(refresh, contains('context.applicationContext'));
      final asyncAt = refresh.indexOf('ThalabWidgetAsync.run(this)');
      expect(
        refresh.indexOf('reinterpretSlotsForTimezone'),
        greaterThan(asyncAt),
      );
      expect(refresh.indexOf('updateAll'), greaterThan(asyncAt));
      // goAsync في المساعد وحده، لا نسخ متناثرة.
      expect(refresh, isNot(contains('goAsync()')));
    });

    test('مستقبل الأفعال: المجهول يرجع قبل goAsync والرسم وحده مؤجل', () {
      expect(widgets, contains('ThalabWidgetAsync.run(this)'));
      expect(widgets, isNot(contains('goAsync()')));
      final action = widgets.substring(
        widgets.indexOf('class ThalabWidgetActionReceiver'),
      );
      // فعل مجهول/غائب: رجوع فوري بلا pending معلّق.
      expect(
        action.indexOf('else -> return'),
        lessThan(action.indexOf('ThalabWidgetAsync.run(this)')),
      );
      // فتح التطبيق لفعل الصوتيات خفيف ويبقى متزامنًا كما كان،
      // والمؤجل هو updateAll الثقيل وحده وبسياق التطبيق.
      expect(
        action.indexOf('musicAction('),
        lessThan(action.indexOf('ThalabWidgetAsync.run(this)')),
      );
      expect(action, contains('context.applicationContext'));
      expect(
        action.indexOf('updateAll'),
        greaterThan(action.indexOf('ThalabWidgetAsync.run(this)')),
      );
    });

    test('قاعدة المزوّدات: onReceive يفوّض super داخل goAsync', () {
      final base = updater.substring(
        updater.indexOf('abstract class ThalabWidgetBase'),
        updater.indexOf('object ThalabWidgetUpdater'),
      );
      expect(base, contains('override fun onReceive('));
      expect(base, contains('ThalabWidgetAsync.run(this)'));
      expect(base, contains('super.onReceive('));
      expect(
        base.indexOf('super.onReceive('),
        greaterThan(base.indexOf('ThalabWidgetAsync.run(this)')),
      );
      // بقية دورة الحياة كما هي: الرسم والجدولة والحذف.
      expect(base, contains('override fun onUpdate('));
      expect(base, contains('override fun onAppWidgetOptionsChanged('));
      expect(base, contains('override fun onDeleted('));
      expect(base, contains('override fun onEnabled('));
      expect(base, contains('override fun onDisabled('));
    });
  });
}
