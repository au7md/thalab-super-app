import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقود إصلاح الأسطح: إخفاء الخزنة بلا وميض/كشف مبكر،
/// وخلايا ويدجت الصلاة ممتلئة حتى بلا بيانات بعد.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('إخفاء الخزنة يُحمَّل قبل أول إطار ويُنتظر عند الضغط المطوّل', () {
    final main = read('lib/main.dart');
    // GEN-17: التحميلات والحمولة بالتوازي عبر runPreFirstFrame،
    // وإخفاء الخزنة واحد منها قبل أول إطار كما كان.
    expect(main, contains('runPreFirstFrame('));
    expect(main, contains("'Vault visibility': VaultVisibility.load,"));
    expect(main, contains('Future<void> _showQuickActions(int tab) async'));
    expect(main, contains('if (tab == 3) await VaultVisibility.load();'));
    // الحكم بعد الانتظار، لا قبله.
    expect(
      main.indexOf('await VaultVisibility.load()'),
      lessThan(main.indexOf('tab == 3 && VaultVisibility.hidden.value')),
    );
  });

  test('تحميل الإخفاء منضم وفشل التخزين لا يرمي', () {
    final visibility = read('lib/core/vault_visibility.dart');
    expect(visibility, contains('static Future<bool>? _loading;'));
    expect(visibility, contains('return _loading ??='));
    // فشل التخزين مايرميش: بيتسجّل في سجل الأخطاء ويرجع القيمة الحالية.
    expect(visibility, contains('} catch (e) {'));
    expect(visibility, contains("where: 'vault:visibility-load'"));
    expect(visibility, contains('return hidden.value;'));
  });

  test('ويدجت الصلاة بلا خلايا غير مرئية مجوّفة عند غياب البيانات', () {
    final widget = read(
      'android/app/src/main/kotlin/com/au7md/thalab_app/'
      'ThalabPrayerCombinedWidget.kt',
    );
    expect(widget, isNot(contains('View.INVISIBLE')));
    expect(widget, contains('slot?.second ?: "—"'));
    expect(widget, contains('if (slot == null) "—"'));
    // خلايا الكحلي العملي ممتلئة حتى بلا بيانات، وسطحها
    // يتبع قاعدة التخصيص (كحلي/فاتح/داكن) بدل الزجاج القديم.
    expect(widget, contains('cellResource(custom, active)'));
    expect(widget, isNot(contains('widget_glass')));
    expect(widget, isNot(contains('widget_v2_cell')));
    expect(widget, isNot(contains('cellBg')));
    expect(widget, isNot(contains('ticket')));
  });
}
