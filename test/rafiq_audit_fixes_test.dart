import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';

void main() {
  test('وجهة ضغطة الإشعار من نطاق معرّفه', () {
    expect(RafiqNotificationsService.payloadForId(120), 'prayer');
    expect(RafiqNotificationsService.payloadForId(501), 'adhkar:sabah');
    expect(RafiqNotificationsService.payloadForId(504), 'mushaf');
    expect(RafiqNotificationsService.payloadForId(507), 'tasbih');
    expect(RafiqNotificationsService.payloadForId(705), 'calendar');
    expect(RafiqNotificationsService.payloadForId(810), 'ramadan');
    expect(RafiqNotificationsService.payloadForId(905), 'adhkar:salah');
  });

  test('إعادة تعيين قسم أذكار تنقص العدّ الموحّد لمجموع الأقسام', () async {
    SharedPreferences.setMockInitialValues({
      'adhkar_progress_date': '2026-12-16',
      'adhkar_completed_today': 9,
      'adhkar_v2_sabah_2026-12-16': 5,
      'adhkar_v2_masaa_2026-12-16': 4,
    });
    final prefs = await SharedPreferences.getInstance();
    final total = await AdhkarProgress.recordCategoryDone(
      prefs,
      categoryKey: 'sabah',
      doneCount: 0,
      now: DateTime(2026, 12, 16, 9),
    );
    expect(total, 4);
    expect(prefs.getInt('adhkar_completed_today'), 4);
  });
}
