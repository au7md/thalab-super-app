import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/update_checker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('فحص التحديث مفعّل افتراضيًا ويقدر المستخدم يوقفه', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await UpdateChecker.isEnabled(), isTrue);

    await UpdateChecker.setEnabled(false);
    expect(await UpdateChecker.isEnabled(), isFalse);

    await UpdateChecker.setEnabled(true);
    expect(await UpdateChecker.isEnabled(), isTrue);
  });

  test('الإيقاف يلغي الفحص التلقائي من غير أي شبكة', () async {
    SharedPreferences.setMockInitialValues({
      'update_check_enabled_v1': false,
      // حتى لو فيه نسخة أحدث محفوظة، الإيقاف معناه لا تنبيه.
      'update_latest_v1': '99.0.0',
      'update_last_check_v1': '${DateTime.now().millisecondsSinceEpoch}',
    });
    expect(await UpdateChecker.newerVersion(), isNull);
  });

  test('ساعة راجعة: آخر فحص في المستقبل لا يجمّد الكاش', () async {
    // الساعة رجعت بعد آخر فحص (أو آخر فحص اتسجل بساعة متقدمة):
    // الفرق السالب منتهٍ، لا كاش صالح حتى تلحق الساعة بعد سنة وشهر.
    final future = DateTime.now().add(const Duration(days: 365));
    SharedPreferences.setMockInitialValues({
      'update_latest_v1': '99.0.0',
      'update_last_check_v1': '${future.millisecondsSinceEpoch}',
    });
    // يُعاد الفحص فعلًا (شبكة الاختبار تفشل) بدل تصديق الكاش المجمّد.
    final result = await UpdateChecker.check();
    expect(result.state, UpdateCheckState.error);
    expect(result.version, isNull);
    final prefs = await SharedPreferences.getInstance();
    final last = int.parse(prefs.getString('update_last_check_v1')!);
    expect(last, lessThanOrEqualTo(DateTime.now().millisecondsSinceEpoch));
    expect(prefs.getString('update_latest_v1'), '');
  });

  test('كاش طازج في وقته يظل صالحًا بلا شبكة', () async {
    SharedPreferences.setMockInitialValues({
      'update_latest_v1': '99.0.0',
      'update_last_check_v1': '${DateTime.now().millisecondsSinceEpoch}',
    });
    final result = await UpdateChecker.check();
    expect(result.state, UpdateCheckState.available);
    expect(result.version, '99.0.0');
  });
}
