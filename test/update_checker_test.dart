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
    expect(await UpdateChecker.latest(), isNull);
    expect(await UpdateChecker.newerVersion(), isNull);
  });
}
