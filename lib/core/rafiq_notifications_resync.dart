part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// إعادة الجدولة من الموقع المحفوظ، والمنطقة الزمنية، واسم المستخدم.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

/// قاعدة تخمين المنطقة الزمنية من الإزاحة وحدها، عند فشل اسم IANA
/// الحقيقي فقط، وهو المصدر الأول دائمًا.
///
/// القاعدة صريحة: إزاحتا مصر — ‎+2 شتاءً و‎+3 صيفًا بالتوقيت الصيفي —
/// كلتاهما Africa/Cairo. الإزاحة وحدها لا تميّز ‎+3 صيف مصر عن الرياض
/// الثابتة ‎+3 طوال العام، والتخمين القديم للرياض كان يضيع شتاء مصر
/// فتنزاح الجدولة المستقبلية ساعة كاملة بعد انتهاء الصيفي. افتراضي
/// التطبيق نفسه القاهرة (إحداثيات البديل في نفس الملف)، فالتخمين يتبعه.
/// أي إزاحة أخرى — ومنها ‎+3:30 — بلا تخمين (null فيُستعمل UTC).
@visibleForTesting
String? fallbackTimeZoneNameForOffset(Duration offset) =>
    offset == const Duration(hours: 2) || offset == const Duration(hours: 3)
    ? 'Africa/Cairo'
    : null;

extension RafiqNotificationsResync on RafiqNotificationsService {
  /// إعادة الجدولة باستخدام الموقع المحفوظ (يُستعمل بعد منح الإذن).
  Future<void> resyncFromSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    // نفس سلسلة البدائل في الواجهات (saved ثم prayer القديم ثم القاهرة):
    // اختلافها كان يعني أن أي تبديل في مركز الإشعارات يعيد الجدولة
    // للقاهرة بينما الشاشة تعرض موقعًا آخر.
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    await syncAllScheduledNotifications(
      lat: lat,
      lng: lng,
      params: prayerParamsFor(lat, lng),
    );
  }

  /// طلب إعادة جدولة في الخلفية بعد تغيير فعلي من الواجهة: يرجع
  /// فورًا فلا يعلّق حفظًا ولا إغلاق ورقة ولا تنقّلًا، والمزامنة
  /// نفسها مجمّعة (طلبات متكررة سريعة = مزامنة واحدة بأحدث
  /// الإعدادات المحفوظة). النتيجة المجدولة كما هي تمامًا؛ الذي
  /// تغيّر هو التوقيت فقط، بتأجيل قصير يترك حركة الواجهة تنتهي.
  void requestResyncFromSavedLocation() {
    unawaited(_requestResyncFromSavedLocation());
  }

  Future<void> _requestResyncFromSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    requestSyncInBackground(
      lat: lat,
      lng: lng,
      params: prayerParamsFor(lat, lng),
    );
  }

  Future<void> _configureLocalTimeZone() async {
    try {
      // اسم المنطقة الحقيقي (IANA) — يحترم التوقيت الصيفي تلقائياً.
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      debugPrint('Timezone detection failed, falling back by offset: $e');
      _fallbackTimeZoneByOffset();
    }
  }

  void _fallbackTimeZoneByOffset() {
    final name = fallbackTimeZoneNameForOffset(DateTime.now().timeZoneOffset);
    tz.setLocalLocation(name == null ? tz.UTC : tz.getLocation(name));
  }

  Future<String> _getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name')?.trim() ?? '';
    // بلا اسم محفوظ: لا لقب عام («يا صديقي») ولا فراغ معلّق؛
    // وباسم: لاحقة الاسم من ARB بلغة الواجهة وحدها.
    if (name.isEmpty) return '';
    return _l10n.notifNameSuffix(name);
  }

  // ---------------------------------------------------------------------------
  // القنوات (Channels) — الصوت وخصائص الصوت تُحدَّد هنا وليس في كل إشعار
  // ---------------------------------------------------------------------------
}
