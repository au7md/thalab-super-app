import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-23: مسار منح إذن الشاشة الكاملة (USE_FULL_SCREEN_INTENT).
///
/// أندرويد 14+ لا يمنح الإذن تلقائيًا إلا لتطبيقات المكالمات/
/// المنبهات؛ غيرها يحتاج منح المستخدم من الإعدادات، وبدونه لا
/// تظهر شاشة الأذان/المنبّه تلقائيًا ويبقى تنبيه عالٍ فقط.
/// النيتف يوفّر الحالة (`canUseFullScreenIntent` في diagnostics)
/// وفتح الإعدادات (`openFullScreenSettings`)، فلازم الواجهة
/// تعرضهما في بطاقة حالة مركز الإشعارات جنب exact والبطارية —
/// وإلا فلا طريق للمستخدم للمنح من داخل التطبيق أصلًا.
void main() {
  final status = File(
    'lib/features/rafiq/notifications_hub_status.dart',
  ).readAsStringSync();

  test('بطاقة الحالة تعرض حالة الشاشة الكاملة من diagnostics', () {
    expect(status, contains("diag['canUseFullScreenIntent']"));
    expect(status, contains('notifFullScreenTitle'));
  });

  test('زر المنح يفتح إعدادات الشاشة الكاملة في النظام', () {
    expect(status, contains("'openFullScreenSettings'"));
    expect(status, contains('notifFullScreenButton'));
  });

  test('مفاتيح الترجمة موجودة بالعربي والإنجليزي', () {
    for (final arb in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
      final text = File(arb).readAsStringSync();
      for (final key in [
        'notifFullScreenTitle',
        'notifFullScreenOn',
        'notifFullScreenOff',
        'notifFullScreenButton',
      ]) {
        expect(text, contains('"$key"'), reason: '$key ناقص في $arb');
      }
    }
  });
}
