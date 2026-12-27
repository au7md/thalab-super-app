import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-01 (تدقيق 2026-12-27): سباق بدء/إيقاف الخدمة الأمامية.
/// دوال النداء كانت تقرر من حالة ثابتة (`running`/`activeMode`)
/// قبل وصول النية للخدمة: إيقاف فوري بعد بدء يُسقَط لأن
/// `running` لم تُضبط بعد (onCreate لم تجرِ)، فيبقى إشعار
/// شبحي. الإصلاح: النيات مرتبة داخل الخدمة وحدها — النداء
/// يرسل دائمًا، والخدمة تحسم بترتيب الوصول على خيطها الرئيسي.
void main() {
  final src = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/'
    'AudioForegroundService.kt',
  ).readAsStringSync();
  final companion = src.substring(
    src.indexOf('companion object'),
    src.indexOf('override fun onBind'),
  );
  final onStart = src.substring(
    src.indexOf('override fun onStartCommand'),
    src.indexOf('private fun goForeground'),
  );

  test('النداء يرسل دائمًا بلا حارس حالة ثابتة يسقط النية', () {
    expect(companion, isNot(contains('if (!running')));
    expect(companion, isNot(contains('activeMode != mode) return')));
    expect(companion, isNot(contains('activeMode == MODE_REC) return')));
    expect(companion, contains('ContextCompat.startForegroundService'));
    expect(companion, contains('ctx.startService(i)'));
  });

  test('التسجيل يكسب داخل الخدمة مع إعادة إعلان الأمامية', () {
    // startForegroundService يلزم startForeground خلال مهلة
    // حتى لو النية مهملة لصالح التسجيل، فتُعاد أمامه التسجيل.
    expect(onStart, contains('activeMode == MODE_REC'));
    expect(onStart, contains('mode == MODE_PLAY'));
    expect(onStart, contains('goForeground(activeMode)'));
  });

  test('إيقاف أو فصل بلا نمط نشط ينهي الخدمة لا يسرّبها', () {
    expect(onStart, contains('activeMode.isEmpty()'));
    expect(onStart, contains('stopSelf()'));
  });

  test('إيقاف نمط غير النشط لا يقتل النمط الجاري', () {
    expect(onStart, contains('activeMode == mode'));
  });
}
