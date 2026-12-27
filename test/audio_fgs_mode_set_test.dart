import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-02 (تدقيق 2026-12-27): نمط وحيد للخدمة الأمامية —
/// إيقاف التسجيل يقتل حماية موسيقى جارية والعكس، لأن
/// `activeMode` قيمة واحدة. الإصلاح: مجموعة أنماط نشطة
/// ونوع خدمة مركب (تشغيل|ميكروفون كما في المانيفست)،
/// وإيقاف/فصل نمط يبقي الآخر أماميًا بإشعاره ونوعه.
void main() {
  final src = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/'
    'AudioForegroundService.kt',
  ).readAsStringSync();
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  test('مجموعة أنماط نشطة لا نمط وحيد', () {
    expect(src, contains('activeModes'));
    expect(src, isNot(contains('var activeMode:')));
    expect(src, contains('activeModes + mode'));
    expect(src, contains('activeModes - mode'));
  });

  test('نوع مركب عند اجتماع التشغيل والتسجيل', () {
    expect(manifest, contains('mediaPlayback|microphone'));
    expect(src, contains('TYPE_MEDIA_PLAYBACK or TYPE_MICROPHONE'));
  });

  test('إيقاف نمط يبقي الآخر أماميًا والفراغ وحده يوقف', () {
    expect(src, contains('activeModes.isEmpty()'));
    // بعد إزالة نمط وبقاء آخر تُعاد الأمامية للباقي.
    expect(src, contains('goForeground()'));
  });

  test('إشعار التسجيل يتصدر العرض عند اجتماعهما', () {
    expect(src, contains('MODE_REC in activeModes'));
  });
}
