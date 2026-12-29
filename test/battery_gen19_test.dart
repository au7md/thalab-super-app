// GEN-19 (P3) بطارية: غير الظاهر المثبت يقف، والوظيفي لا يُمسّ.
//
// المثبت قبل الإصلاح: بوصلة القبلة تظل مشتركة في الخلفية (حساس
// وsetState واهتزاز محاذاة بلا شاشة)، العرض الشرائحي يقدّم الصور
// كل 3 ثوانٍ في الخلفية مع علم يقظة، علم يقظة المصحف بلا مراقب
// دورة حياة أصلًا، نبضتا المسجل (50/90ms) تناديان القناة في
// الخلفية، وعدّاد حظر الخزنة يعيد البناء كل ثانية في الخلفية.
// السليم لا يُمسّ: مؤقتات الواجهة الستة على PausableTicker،
// مؤقت نوم الموسيقى ومراقب أذان التلاوة وظيفيان في الخلفية،
// وWakeLock الأصلي (أذان/منبه/تجديد) بمهلة وتحرير في التنظيف.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String path) => File(path).readAsStringSync();

/// جسم دالة من أول ظهور لاسمها حتى بداية الدالة التالية على نفس
/// مستوى الإزاحة (سطرين فارغين ثم إزاحة مسافتين) — تقريب كافٍ
/// لعقود التوصيل في هذا المستودع.
String _body(String src, String signature) {
  final start = src.indexOf(signature);
  expect(start, greaterThanOrEqualTo(0), reason: 'لا توجد $signature');
  final rest = src.substring(start + signature.length);
  final end = rest.indexOf('\n  }\n');
  return end < 0 ? rest : rest.substring(0, end);
}

void main() {
  test('بوصلة القبلة: إيقاف الاشتراك في الخلفية واستئنافه عند العودة', () {
    final qibla = _src('lib/features/rafiq/qibla_screen.dart');
    final lifecycle = _body(qibla, 'void didChangeAppLifecycleState');
    expect(lifecycle, contains('_compassSub?.pause()'));
    expect(lifecycle, contains('_compassSub?.resume()'));
    // حدث حساس وشاشة مغطاة بورقة: لا بناء ولا اهتزاز خلف الورقة.
    final onEvent = _body(qibla, 'void _onCompassEvent');
    expect(onEvent, contains('isCurrent'));
  });

  test('العرض الشرائحي: المؤقت واليقظة يقفان في الخلفية ويستأنفان', () {
    final screen = _src('lib/features/media/media_viewer_screen.dart');
    final actions = _src('lib/features/media/media_viewer_actions.dart');
    expect(screen, contains('didChangeAppLifecycleState'));
    final lifecycle = _body(screen, 'void didChangeAppLifecycleState');
    expect(lifecycle, contains('_suspendSlideshow()'));
    expect(lifecycle, contains('_resumeSlideshow()'));
    expect(actions, contains('void _suspendSlideshow()'));
    expect(actions, contains('void _resumeSlideshow()'));
    // نبضة والعارض مغطى بورقة/شاشة: لا تقديم خلفها.
    expect(actions, contains('isCurrent'));
  });

  test('يقظة المصحف: إطفاء في الخلفية وإعادة عند العودة إن مفعّلة', () {
    final reader = _src('lib/features/rafiq/quran_reader.dart');
    expect(reader, contains('WidgetsBindingObserver'));
    final lifecycle = _body(reader, 'void didChangeAppLifecycleState');
    expect(lifecycle, contains('ScreenAwake.apply(false)'));
    expect(lifecycle, contains('ScreenAwake.apply(true)'));
    expect(lifecycle, contains('_keepAwake'));
    expect(lifecycle, contains('isCurrent'));
  });

  test('نبضتا المسجل: إيقاف في الخلفية (الاستئناف قائم أصلًا)', () {
    final screen = _src('lib/features/music/voice_recorder_screen.dart');
    final lifecycle = _body(screen, 'void didChangeAppLifecycleState');
    expect(lifecycle, contains('_stopLiveTickers()'));
    expect(lifecycle, contains('AppLifecycleState.paused'));
    expect(lifecycle, contains('_startLiveTickers()'));
  });

  test('عدّاد حظر الخزنة: إيقاف في الخلفية واستئناف بالموعد نفسه', () {
    final screen = _src('lib/features/more/vault2/vault2_screen.dart');
    final lifecycle = _body(screen, 'void didChangeAppLifecycleState');
    expect(lifecycle, contains('_ticker?.cancel()'));
    expect(lifecycle, contains('_startTicker()'));
    expect(lifecycle, contains('AppLifecycleState.resumed'));
  });

  test('حرّاس السليم: الوظيفي في الخلفية وWakeLock بمهلة لا يُمسّان', () {
    // مؤقت نوم الموسيقى ومراقب أذان التلاوة وظيفيان: يبقيان دوريين.
    expect(
      _src('lib/features/music/music_controller_sleep.dart'),
      contains('Timer.periodic(const Duration(seconds: 1)'),
    );
    expect(
      _src('lib/features/rafiq/recitations_controller.dart'),
      contains('Timer.periodic('),
    );
    // مؤقتات الواجهة الستة موقوفة الخلفية أصلًا عبر PausableTicker.
    for (final path in [
      'lib/features/rafiq/rafiq_tab.dart',
      'lib/features/rafiq/prayer_times_screen.dart',
      'lib/features/rafiq/rafiqi_screen.dart',
      'lib/features/rafiq/ramadan_mode_screen.dart',
      'lib/features/rafiq/notifications_hub_screen.dart',
      'lib/features/rafiq/adhan_screen.dart',
    ]) {
      expect(_src(path), contains('PausableTicker'), reason: path);
    }
    // كل WakeLock أصلي بمهلة acquire(timeout) لا مفتوح.
    for (final path in [
      'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
      'android/app/src/main/kotlin/com/au7md/thalab_app/AlarmSystem.kt',
    ]) {
      final kt = _src(path);
      expect(kt, isNot(contains('acquire()')), reason: path);
      expect(kt, contains('isHeld'), reason: path);
    }
  });
}
