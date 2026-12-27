part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// استعادة إشعارات «ذكّرني لاحقًا»، وعدّاد المعلّق.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsRestore on RafiqNotificationsService {
  /// تذكير «ذكّرني لاحقًا» (3902): يُعاد إن موعده لم يمر،
  /// ويُنظَّف مفتاحاه إن مرّ فلا يتراكما ولا يُبعث تذكير قديم.
  Future<void> _restoreAdhanLaterReminder(SharedPreferences prefs) async {
    final atMs = prefs.getInt('adhan_later_at_ms') ?? 0;
    if (atMs <= DateTime.now().millisecondsSinceEpoch) {
      if (atMs != 0) {
        await prefs.remove('adhan_later_at_ms');
        await prefs.remove('adhan_later_prayer');
      }
      return;
    }
    final key = prefs.getString('adhan_later_prayer') ?? '';
    if (!AdhanSounds.prayerKeys.contains(key)) return;
    await _schedule(
      id: 3902,
      title: _l10n.adhanLaterTitle,
      body: _l10n.adhanLaterBody(PrayerSettings.labelFor(_l10n, key)),
      when: _toTz(DateTime.fromMillisecondsSinceEpoch(atMs)),
      channelId: 'rafiq_prayers_${RafiqNotificationsService._cv}',
      channelName: _l10n.notifChannelPrayersName,
      importance: Importance.high,
      enableVibration: false,
      payloadOverride: 'prayer',
    );
  }

  Future<int> pendingCount() async {
    final list = await _plugin.pendingNotificationRequests();
    return list.length;
  }
}

/// معرّفات تذكيرات دفتر الملاحظات المحذوف من قائمة المعلّق:
/// حمولتها الوحيدة كانت 'notes' (quick_notes_screen قبل حذفه
/// 2026-12-26). دالة نقية للاختبار.
List<int> legacyNotesReminderIds(List<PendingNotificationRequest> pending) => [
  for (final request in pending)
    if (request.payload == 'notes') request.id,
];

extension RafiqLegacyNotesSweep on RafiqNotificationsService {
  /// كنس مرة واحدة (C-02): دفتر الملاحظات اتحذف نهائيًا، لكن
  /// تذكيراته المجدولة على الجهاز كانت هترنّ بحمولة ميتة. أول
  /// إقلاع بعد الحذف يلغيها كلها ويعلّم مفتاحًا فلا يتكرر الكنس.
  /// بيانات الدفتر نفسها لا تُمسّ (قرار أحمد: بلا تصدير وبلا مسح قسري).
  Future<void> cancelLegacyNotesRemindersOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('notes_reminders_cancelled_v1') ?? false) return;
      final pending = await _plugin.pendingNotificationRequests();
      for (final id in legacyNotesReminderIds(pending)) {
        await _plugin.cancel(id);
      }
      await prefs.setBool('notes_reminders_cancelled_v1', true);
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:reminder-sweep');
    }
  }
}
