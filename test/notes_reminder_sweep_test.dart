import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';

void main() {
  test('كنس C-02 يختار تذكيرات الدفتر بحمولة notes فقط', () {
    final pending = [
      const PendingNotificationRequest(20001, 'تذكير', '', 'notes'),
      const PendingNotificationRequest(3902, 'أذان', '', 'prayer'),
      const PendingNotificationRequest(29999, 'تذكير آخر', '', 'notes'),
      const PendingNotificationRequest(1234, 'منبّه', '', 'alarm'),
      const PendingNotificationRequest(20002, 'بلا حمولة', '', null),
    ];
    expect(legacyNotesReminderIds(pending), [20001, 29999]);
    expect(legacyNotesReminderIds(const []), isEmpty);
  });
}
