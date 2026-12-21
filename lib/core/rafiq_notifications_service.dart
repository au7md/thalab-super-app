import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' hide Priority;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'adhan_sounds.dart';
import 'birthday_reminder.dart';
import 'fajr_pre_alarm.dart';
import 'muezzin_catalog.dart';
import 'locale_controller.dart';
import 'adhkar_progress.dart';
import 'prayer_calc.dart';
import 'prayer_settings.dart';
import './error_log.dart';

/// نصوص الإشعارات بلغة الواجهة المحفوظة (الخدمة بلا BuildContext)؛
/// تُخبز وقت الجدولة، فتغيير اللغة يعيد الجدولة من الإعدادات.
AppLocalizations get _l10n =>
    lookupAppLocalizations(LocaleController.instance.locale.value);

/// أول موعد يومي قادم بتوقيت الحائط المحلي.
///
/// بناء الغد بالمكوّنات (اليوم + 1) لا بإضافة 24 ساعة مطلقة: الإضافة المطلقة
/// تنزاح ساعة كاملة عشية انتقال التوقيت الصيفي، ومع التكرار اليومي يثبت
/// الانزياح حتى إعادة المزامنة التالية.
@visibleForTesting
tz.TZDateTime nextDailyOccurrence(
  tz.Location loc,
  tz.TZDateTime now,
  int hour,
  int minute,
) {
  var first = tz.TZDateTime(loc, now.year, now.month, now.day, hour, minute);
  if (!first.isAfter(now)) {
    first = tz.TZDateTime(loc, now.year, now.month, now.day + 1, hour, minute);
  }
  return first;
}

/// قيمة خاصة تُرسَل للنظام الأصلي عندما يكون الصوت «تنبيه النظام
/// الافتراضي»: نغمة إشعار قصيرة بدل تسجيل أذان كامل.
/// لازم تطابق DEFAULT_SOUND في AdhanSystem.kt.
const String kNativeDefaultSound = '__default__';

/// قيمة حقل `muezzin` في خريطة الجدولة/المعاينة: الافتراضي يبقى
/// افتراضيًا، وأي صوت غير متاح على الجهاز يتحوّل للافتراضي قبل الإرسال.
String nativeMuezzinArg(String selectedId, String resolvedId) =>
    selectedId == AdhanSounds.defaultId || resolvedId == AdhanSounds.defaultId
    ? kNativeDefaultSound
    : resolvedId;

/// ساعات الهدوء: من موعد البدء حتى أذان الفجر. الأذان نفسه مستثنى
/// دائمًا (لا يُفحص هنا أصلًا)؛ الفحص للتنبيهات غير الأذانية فقط.
/// [fajrMinutes] دقائق الفجر من منتصف الليل تقريبًا لليوم المعني.
@visibleForTesting
bool isInQuietHours(
  DateTime t, {
  required bool enabled,
  required int startHour,
  required int startMin,
  required int fajrMinutes,
}) {
  if (!enabled) return false;
  final mins = t.hour * 60 + t.minute;
  final start = startHour * 60 + startMin;
  if (start == fajrMinutes) return false;
  // نافذة تعبر منتصف الليل (الحالة المعتادة: 23:00 حتى الفجر).
  if (start > fajrMinutes) return mins >= start || mins < fajrMinutes;
  return mins >= start && mins < fajrMinutes;
}

/// قناة تنبيهات الصلاة بحسب القوة/الاهتزاز: أندرويد يثبّت أهمية
/// القناة واهتزازها عند أول إنشاء، فكل تركيبة لها قناتها.
@visibleForTesting
String prayerReminderChannelId(String base, int strength, bool vibrate) =>
    '${base}_s${strength.clamp(0, 2)}v${vibrate ? 1 : 0}';

@visibleForTesting
Importance importanceForStrength(int strength) => switch (strength) {
  0 => Importance.defaultImportance,
  2 => Importance.max,
  _ => Importance.high,
};

/// خطة تنبيهات رمضان ليوم واحد: سحور قبل الفجر بنصف ساعة، إفطار
/// عند المغرب، تراويح بعد العشاء بساعة. فارغة خارج رمضان، وكل نوع
/// بمفتاحه الخاص من شاشة رمضان (محاكاة أحمد المعتمدة).
@visibleForTesting
List<(String, DateTime)> ramadanReminderPlan({
  required int hijriMonth,
  required DateTime fajr,
  required DateTime maghrib,
  required DateTime isha,
  required DateTime now,
  bool suhoor = true,
  bool iftar = true,
  bool taraweeh = true,
}) {
  if (hijriMonth != 9) return const [];
  final all = <(String, DateTime)>[
    if (suhoor) ('suhoor', fajr.subtract(const Duration(minutes: 30))),
    if (iftar) ('iftar', maghrib),
    if (taraweeh) ('taraweeh', isha.add(const Duration(hours: 1))),
  ];
  return all.where((e) => e.$2.isAfter(now)).toList();
}

/// خطة تنبيهي بوابة رمضان قبل الشهر: قبلها بأسبوع (٨ صباحًا قبل
/// ١ رمضان بسبعة أيام) وليلة الرؤية (٨ مساءً قبل أول يوم، أي مساء
/// ٢٩ شعبان حسابيًا). تُحسب بإزاحة رؤية الهلال نفسها التي تفتح
/// الوضع الكامل، فلا يسبق التنبيه الشاشة ولا يتأخر عنها.
/// فارغة داخل رمضان، والماضي لا يُجدوَل.
@visibleForTesting
List<(String, DateTime)> ramadanGateReminderPlan({
  required DateTime now,
  required int hijriOffset,
  bool weekBefore = true,
  bool sightingNight = true,
}) {
  final todayH = HijriCalendar.fromDate(
    DateTime(now.year, now.month, now.day + hijriOffset),
  );
  if (todayH.hMonth == 9) return const [];
  final targetYear = todayH.hMonth > 9 ? todayH.hYear + 1 : todayH.hYear;
  final g = HijriCalendar().hijriToGregorian(targetYear, 9, 1);
  final start = DateTime(g.year, g.month, g.day - hijriOffset);
  final all = <(String, DateTime)>[
    if (weekBefore)
      ('week', DateTime(start.year, start.month, start.day - 7, 8)),
    if (sightingNight)
      ('sighting', DateTime(start.year, start.month, start.day - 1, 20)),
  ];
  return all.where((e) => e.$2.isAfter(now)).toList();
}

/// خطة تذكير صدقة العشر الأواخر: ٩ مساءً كل ليلة من ٢١ رمضان
/// لآخر الشهر، داخل نافذة الجدولة فقط.
@visibleForTesting
List<DateTime> ramadanSadaqaReminderPlan({
  required DateTime now,
  required int hijriOffset,
  bool enabled = true,
  int daysAhead = 14,
}) {
  if (!enabled) return const [];
  final out = <DateTime>[];
  for (var i = 0; i < daysAhead; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final h = HijriCalendar.fromDate(
      DateTime(date.year, date.month, date.day + hijriOffset),
    );
    if (h.hMonth != 9 || h.hDay < 21) continue;
    final at = DateTime(date.year, date.month, date.day, 21);
    if (at.isAfter(now)) out.add(at);
  }
  return out;
}

/// هدف السبحة اليومي (100): إشعار مرة واحدة يوم بلوغه فقط.
@visibleForTesting
bool shouldNotifyTasbihGoal({
  required bool enabled,
  required int todayCount,
  int goal = 100,
  required String? notifiedDayKey,
  required String todayKey,
}) => enabled && todayCount >= goal && notifiedDayKey != todayKey;

/// تذكير مناسبة هجرية واحد كما سيُجدوَل فعلًا.
class HijriReminder {
  final String label;
  final DateTime notifyAt;

  /// true عندما يصل التذكير قبل المناسبة بيوم («تبدأ غدًا»).
  final bool startsTomorrow;

  const HijriReminder(this.label, this.notifyAt, this.startsTomorrow);
}

/// خطة تذكيرات المناسبات الهجرية خلال 60 يومًا، نقية وقابلة للاختبار.
///
/// تشمل الأيام البيض (13–15) شهريًا — كانت الواجهة تَعِد بها من غير
/// أي جدولة. يُذكَّر بها قبلها بيوم (صباح 12) لأن التذكير صباح 13
/// متأخر لمن ينوي الصيام، وتُستثنى من ذي الحجة لأن 13 منه من أيام
/// التشريق. النصوص أسماء مناسبات فقط، بلا أي ادعاء فضل غير موثّق.
/// [hijriOffset] هو فرق الهلال الذي ضبطه المستخدم، ويُطرح من تاريخ
/// التذكير بنفس منطق الشاشة.
@visibleForTesting
List<HijriReminder> hijriReminderPlan(
  DateTime now,
  int hijriOffset, [
  AppLocalizations? l10n,
]) {
  final t = l10n ?? _l10n;
  final todayH = HijriCalendar.fromDate(
    DateTime(now.year, now.month, now.day + hijriOffset),
  );

  // (شهر، يوم، الاسم، عدد أيام التذكير المسبق)
  // مثال: تاسوعاء في 9 محرم، يُذكَّر قبلها بيوم لأن نصّ الإشعار يقول "غداً".
  final events = <(int, int, String, int)>[
    (1, 1, t.hijriEventNewYearTitle, 0),
    (1, 9, t.notifHijriTasuaaAshura, 1),
    (1, 10, t.notifHijriAshuraDay, 0),
    (8, 15, t.hijriEventMidShabanTitle, 0),
    (9, 1, t.hijriEventRamadanStartTitle, 0),
    (9, 21, t.notifHijriLastTenStart, 0),
    (10, 1, t.hijriEventEidAlFitrTitle, 0),
    (12, 8, t.notifHijriTarwiyah, 0),
    (12, 9, t.notifHijriArafahFull, 0),
    (12, 10, t.hijriEventEidAlAdhaTitle, 0),
  ];

  final plan = <HijriReminder>[];
  void add(int year, int month, int day, String label, int daysBefore) {
    final gDate = HijriCalendar().hijriToGregorian(year, month, day);
    final notifyAt = DateTime(
      gDate.year,
      gDate.month,
      gDate.day - hijriOffset - daysBefore,
      8,
    );
    if (notifyAt.isAfter(now) && notifyAt.difference(now).inDays <= 60) {
      plan.add(HijriReminder(label, notifyAt, daysBefore > 0));
    }
  }

  for (final ev in events) {
    var targetYear = todayH.hYear;
    if (ev.$1 < todayH.hMonth ||
        (ev.$1 == todayH.hMonth && ev.$2 < todayH.hDay)) {
      targetYear++;
    }
    add(targetYear, ev.$1, ev.$2, ev.$3, ev.$4);
  }

  // الأيام البيض للشهر الحالي والشهرين التاليين (نافذة 60 يومًا
  // لا تتسع لأكثر من ثلاث مرات).
  for (var i = 0; i < 3; i++) {
    var month = todayH.hMonth + i;
    var year = todayH.hYear;
    if (month > 12) {
      month -= 12;
      year++;
    }
    if (month == 12) continue; // 13 ذي الحجة من أيام التشريق
    add(year, month, 13, t.notifHijriWhiteDaysFull, 1);
  }

  plan.sort((a, b) => a.notifyAt.compareTo(b.notifyAt));
  return plan;
}

/// خيار صوت أذان: الافتراضي، أو صوت مستورد باسمه الصريح.
class MuezzinOption {
  final String id;

  /// اسم/وصف صريحان لأصوات المستخدم المستوردة (لا كتالوج لها).
  final String? nameOverride;
  final String? noteOverride;

  const MuezzinOption(this.id, {this.nameOverride, this.noteOverride});

  String nameFor(AppLocalizations l10n) =>
      nameOverride ??
      (id == AdhanSounds.defaultId
          ? l10n.notifMuezzinDefaultName
          : AdhanSounds.nameOf(id, l10n));

  String descriptionFor(AppLocalizations l10n) {
    if (noteOverride != null) return noteOverride!;
    if (id == AdhanSounds.defaultId) return l10n.notifMuezzinDefaultNote;
    // لا سطر «مدمج • يعمل أوفلاين» تحت كل مؤذن: ازدحام بلا معلومة
    // جديدة، والبلد وحده يكفي تحت الاسم.
    return '';
  }
}

class RafiqNotificationsService {
  RafiqNotificationsService._();

  /// افتراضي أذكار بعد الصلاة: بعد 30 دقيقة من الأذان لمن لم
  /// يغيّرها (لا مفتاح `notif_after_prayer_mins` محفوظ). من ضبط
  /// قيمة بنفسه تبقى قيمته؛ الافتراضي يُقرأ عند غياب المفتاح
  /// فقط ولا يُكتب فوق اختيار قائم.
  static const int afterPrayerDefaultMins = 30;

  /// افتراضي «تنبيه قبل الصلاة»: قبل 15 دقيقة لمن لم يختر
  /// أبدًا (لا مفتاح `prayer_notif_<فرض>_before` محفوظ)،
  /// بقرار أحمد (2026-12-20). مصدر واحد تقرأه الجدولة
  /// ومركز الإشعارات وملخص مواقيت الصلاة حتى لا تختلف
  /// الواجهة عن المجدول. من ضبط قيمة بنفسه — ولو صفرًا
  /// (إيقاف صريح) — تبقى قيمته؛ الافتراضي عند غياب المفتاح
  /// فقط ولا يُكتب فوق اختيار قائم. استثناء الفجر باقٍ:
  /// بلا «تنبيه قبل» أصلًا (قرار سابق)، ومنبّه قبل الفجر
  /// المنفصل (FajrPreAlarmSettings) هو تنبيه ما قبل الفجر.
  static const int beforePrayerDefaultMins = 15;
  static final RafiqNotificationsService instance =
      RafiqNotificationsService._();

  /// القناة مع نظام الأذان الأصلي (AdhanSystem.kt).
  static const MethodChannel _adhanChannel = MethodChannel(
    'com.au7md.thalab_app/adhan',
  );
  static const int _nativeIdBase = 20000;

  /// قناة الودجات (ThalabWidgetChannel.kt).
  static const MethodChannel _widgetChannel = MethodChannel(
    'com.au7md.thalab_app/widgets',
  );

  /// يدفع مواقيت الصلاة (7 أيام) للودجات. مستقل عن إعدادات الإشعارات.
  Future<void> pushWidgetPrayers(
    double lat,
    double lng,
    CalculationParameters params,
  ) async {
    try {
      final coords = Coordinates(lat, lng);
      final today = DateTime.now();
      final base = DateTime(today.year, today.month, today.day);
      final slots = <Map<String, Object>>[];
      String two(int n) => n.toString().padLeft(2, '0');
      for (int d = 0; d < 7; d++) {
        final date = DateTime(base.year, base.month, base.day + d);
        final pt = PrayerTimes(coords, DateComponents.from(date), params);
        final day = '${date.year}-${two(date.month)}-${two(date.day)}';
        final list = <(String, String, DateTime)>[
          ('fajr', _l10n.prayerFajr, pt.fajr),
          ('sunrise', _l10n.prayerSunrise, pt.sunrise),
          ('dhuhr', _l10n.prayerDhuhr, pt.dhuhr),
          ('asr', _l10n.prayerAsr, pt.asr),
          ('maghrib', _l10n.prayerMaghrib, pt.maghrib),
          ('isha', _l10n.prayerIsha, pt.isha),
        ];
        for (final p in list) {
          slots.add({
            'key': p.$1,
            'name': p.$2,
            'at': p.$3.millisecondsSinceEpoch,
            'day': day,
          });
        }
      }
      await _widgetChannel.invokeMethod('savePrayers', {'slots': slots});
    } catch (e) {
      debugPrint('widget push prayers: $e');
    }
  }

  /// هل سُجّل خطأ أثناء المزامنة الجارية؟ نجاح مزامنة كاملة بلا
  /// خطأ يمسح «آخر خطأ» القديم حتى لا يعرض التشخيص عطلًا زال.
  bool _syncHadError = false;

  /// يسجّل آخر خطأ في الجدولة (كان يُبتلع بصمت في نسخة release).
  Future<void> _logError(String where, Object e) async {
    _syncHadError = true;
    debugPrint('Notifications [$where]: $e');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'notif_last_error',
        '[${DateTime.now().toIso8601String()}] $where: $e',
      );
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: writing last error failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:last-error-write',
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// مزامنة كاملة بلا خطأ جديد: «آخر خطأ» القديم زال سببه فلا
  /// يبقى معروضًا في التشخيص كأنه عطل قائم.
  Future<void> _clearStaleError(SharedPreferences prefs) async {
    if (_syncHadError) return;
    if (prefs.containsKey('notif_last_error')) {
      await prefs.remove('notif_last_error');
    }
  }

  Future<String> lastError() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('notif_last_error') ?? '';
  }

  /// عدد الأيام التي تُجدوَل مسبقاً لمواقيت الصلاة.
  static const int _daysAhead = 14;

  /// الأذان نفسه (منبّهات خفيفة عبر النظام الأصلي) يُجدوَل لمدة أطول حتى لا يتوقف
  /// لو لم يُفتح التطبيق لأسابيع. تنبيهات "قبل/بعد" تبقى على _daysAhead لتفادي حدّ المنبّهات.
  static const int _nativeDaysAhead = 30;

  /// اللاحقة تُغيَّر عند تعديل إعدادات القنوات، لأن أندرويد يثبّت صوت القناة
  /// وأهميتها عند أول إنشاء ولا يحدّثها لاحقاً.
  static const String _cv = 'v3';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// وجهة ضغطة الإشعار: تُسجّلها الواجهة الرئيسية، وما يصل قبل
  /// جاهزيتها (إقلاع بارد) يُحفظ في [pendingPayload] لتستهلكه.
  static void Function(String payload)? onNotificationTap;
  static String? pendingPayload;

  static void _handleTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final handler = onNotificationTap;
    if (handler != null) {
      handler(payload);
    } else {
      pendingPayload = payload;
    }
  }

  /// وجهة كل إشعار من نطاق معرّفه الثابت في الجدولة.
  static String payloadForId(int id) => switch (id) {
    501 => 'adhkar:sabah',
    502 => 'adhkar:masaa',
    503 => 'adhkar:nawm',
    // الورد اليومي وجهته الختمة نفسها.
    504 => 'khatma',
    505 => 'rafiqi',
    506 => 'rafiqi',
    507 => 'tasbih',
    508 => 'sadaqah',
    509 => 'age',
    >= 700 && < 800 => 'calendar',
    >= 800 && < 900 => 'ramadan',
    >= 900 && < 1000 => 'adhkar:salah',
    >= 100 && < 500 => 'prayer',
    _ => 'rafiqi',
  };

  /// حالة تجميع المزامنة: مزامنة واحدة جارية كحد أقصى، وأي طلبات
  /// أثناءها تتحول لعلم «متّسخ» واحد يعيد التشغيل مرة واحدة
  /// بأحدث وسائط، بدل طابور مزامنات كاملة متتالية (كل واحدة
  /// إلغاء + مئات الجدولات) تتنافس مع الواجهة عند كل حفظ/خروج.
  bool _syncRunning = false;
  bool _syncDirty = false;
  ({double lat, double lng, CalculationParameters params})? _pendingSync;
  Completer<void>? _syncDone;
  bool _backgroundSyncScheduled = false;

  /// نتيجة فحص المنبّه الدقيق لمزامنة جارية، تُقرأ مرة في أولها.
  bool? _exactAlarmsThisSync;

  /// خيارات صوت الأذان الإضافية: تنبيه النظام خيار صريح (لم يعد
  /// افتراضي أي فرض؛ الافتراضي مؤذن الفرض)؛ المؤذنون المدمجون
  /// يُعرضون في منتقي الواجهة بفصل تام (الفجر: مؤذناه فقط،
  /// وباقي الصلوات: العامون فقط)، والمستوردون وتنبيه النظام
  /// خياران إضافيان في كل منتقي.
  static const List<MuezzinOption> muezzinOptions = [
    MuezzinOption(AdhanSounds.defaultId),
  ];

  // ---------------------------------------------------------------------------
  // التهيئة والأذونات
  // ---------------------------------------------------------------------------

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
      await _configureLocalTimeZone();

      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        ),
      );
      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) =>
            _handleTap(response.payload),
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _handleTap(launch!.notificationResponse?.payload);
      }

      // إذن الإشعارات فقط (أندرويد 13+). إذن الأذان الدقيق يُطلب من الواجهة
      // عند الحاجة، وليس عند كل تشغيل للتطبيق.
      _initialized = true;
    } catch (e) {
      debugPrint('RafiqNotificationsService init error: $e');
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// هل يسمح النظام بالتنبيهات الدقيقة؟ إذا لا، ستُجدوَل الأذانات بتوقيت تقريبي
  /// وقد تتأخر دقائق — يجب إبلاغ المستخدم بذلك.
  Future<bool> canScheduleExactAlarms() async {
    try {
      return (await _android?.canScheduleExactNotifications()) ?? false;
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: exact alarm check failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:exact-alarms-check',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }

  /// يفتح شاشة إعداد "المنبهات والتذكيرات" في النظام.
  Future<void> requestExactAlarmPermission() async {
    await _android?.requestExactAlarmsPermission();
  }

  /// يُستدعى من الواجهة بعد أول إطار (وليس من main) لأن طلب الإذن يحتاج Activity.
  /// يعيد true إذا كان الإشعار مسموحاً، ويعيد جدولة كل شيء عند المنح.
  Future<bool> requestPermissionsFromUi() async {
    await init();
    final granted = (await _android?.requestNotificationsPermission()) ?? false;
    if (granted) requestResyncFromSavedLocation();
    return granted;
  }

  /// هل الإشعارات مسموحة فعلاً على مستوى النظام؟
  Future<bool> notificationsEnabled() async {
    try {
      return (await _android?.areNotificationsEnabled()) ?? false;
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: notifications-enabled check failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:enabled-check',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }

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
    final offset = DateTime.now().timeZoneOffset;
    if (offset.inHours == 2) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    } else if (offset.inHours == 3) {
      tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    } else {
      tz.setLocalLocation(tz.UTC);
    }
  }

  Future<String> _getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name')?.trim() ?? '';
    return name.isEmpty ? _l10n.notifDefaultName : name;
  }

  // ---------------------------------------------------------------------------
  // القنوات (Channels) — الصوت وخصائص الصوت تُحدَّد هنا وليس في كل إشعار
  // ---------------------------------------------------------------------------

  Future<void> _ensureChannel({
    required String id,
    required String name,
    String? description,
    String? rawSound,
    bool alarmUsage = false,
    Importance importance = Importance.max,
    bool enableVibration = true,
  }) async {
    final channel = AndroidNotificationChannel(
      id,
      name,
      description: description,
      importance: importance,
      playSound: true,
      sound: rawSound == null
          ? null
          : RawResourceAndroidNotificationSound(rawSound),
      audioAttributesUsage: alarmUsage
          ? AudioAttributesUsage.alarm
          : AudioAttributesUsage.notification,
      enableVibration: enableVibration,
    );
    await _android?.createNotificationChannel(channel);
  }

  // ---------------------------------------------------------------------------
  // الجدولة الأساسية
  // ---------------------------------------------------------------------------

  /// يجدول إشعاراً واحداً (لمرة واحدة) أو متكرراً يومياً إذا مُرِّر [repeat].
  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required String channelId,
    required String channelName,
    String? channelDescription,
    String? rawSound,
    bool isAdhan = false,
    DateTimeComponents? repeat,
    Importance importance = Importance.max,
    bool enableVibration = true,
    String? payloadOverride,
  }) async {
    if (!_initialized) return;
    if (repeat == null && !when.isAfter(tz.TZDateTime.now(tz.local))) return;

    try {
      await _ensureChannel(
        id: channelId,
        name: channelName,
        description: channelDescription,
        rawSound: rawSound,
        alarmUsage: isAdhan,
        importance: importance,
        enableVibration: enableVibration,
      );

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: importance,
          priority: importance == Importance.max
              ? Priority.max
              : Priority.defaultPriority,
          playSound: true,
          sound: rawSound == null
              ? null
              : RawResourceAndroidNotificationSound(rawSound),
          audioAttributesUsage: isAdhan
              ? AudioAttributesUsage.alarm
              : AudioAttributesUsage.notification,
          enableVibration: enableVibration,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      );

      // داخل مزامنة كاملة تُقرأ الصلاحية مرة واحدة في أولها
      // (_exactAlarmsThisSync) بدل رحلة قناة منصّة لكل إشعار من
      // مئات الإشعارات؛ خارجها تُقرأ مباشرة كما كانت.
      final exact = _exactAlarmsThisSync ?? await canScheduleExactAlarms();
      final mode = exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        when,
        details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: repeat,
        payload: payloadOverride ?? payloadForId(id),
      );
    } catch (e) {
      await _logError('schedule id=$id', e);
    }
  }

  /// تذكير يوم الميلاد الاحتفالي: يُجدوَل سنويًا (نفس اليوم
  /// والوقت كل سنة) من تاريخ الميلاد المحفوظ محليًا، بقناة
  /// إشعارات عادية تحترم الصامت وعدم الإزعاج. الإلغاء أو حذف
  /// تاريخ الميلاد يلغي الجدولة فورًا.
  static const int birthdayNotificationId = 509;

  Future<void> syncBirthdayReminder() async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(BirthdayReminder.birthKey);
    if (!(prefs.getBool('notif_master_enabled') ?? true) ||
        !BirthdayReminder.enabled(prefs) ||
        ms == null) {
      await _plugin.cancel(birthdayNotificationId);
      return;
    }
    final birth = DateTime.fromMillisecondsSinceEpoch(ms);
    if (birth.isAfter(DateTime.now()) || birth.year < 1900) {
      await _plugin.cancel(birthdayNotificationId);
      return;
    }
    final next = BirthdayReminder.nextOccurrence(
      birth: birth,
      hour: BirthdayReminder.hour(prefs),
      minute: BirthdayReminder.minute(prefs),
      now: DateTime.now(),
    );
    final name = await _getUserName();
    await _schedule(
      id: birthdayNotificationId,
      title: _l10n.notifBirthdayTitle(name),
      body: _l10n.notifBirthdayBody(BirthdayReminder.turningAge(birth, next)),
      when: _toTz(next),
      channelId: 'thalab_birthday_$_cv',
      channelName: _l10n.notifChannelBirthdayName,
      repeat: DateTimeComponents.dateAndTime,
      importance: Importance.high,
    );
  }

  tz.TZDateTime _toTz(DateTime d) => tz.TZDateTime.from(d, tz.local);

  // ---------------------------------------------------------------------------
  // الاختبارات
  // ---------------------------------------------------------------------------

  Future<void> sendTestScheduledAdhan({
    int delaySeconds = 5,
    String? muezzinId,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final userName = await _getUserName();
    var selected =
        muezzinId ??
        prefs.getString('prayer_muezzin_dhuhr') ??
        AdhanSounds.defaultMuezzinFor('dhuhr');
    // تجربة الظهر لا تشغّل مؤذن فجر محفوظًا من اختيار قديم.
    if (!MuezzinCatalog.allowedFor(selected, 'dhuhr')) {
      selected = AdhanSounds.defaultMuezzinFor('dhuhr');
    }
    await UserAdhanSounds.load(force: true);
    final muezzin = await AdhanSounds.resolvedId(selected);
    final follow = prefs.getBool('adhan_follow_ringer') ?? true;
    try {
      await _adhanChannel.invokeMethod('scheduleTest', {
        'delaySeconds': delaySeconds,
        'title': _l10n.notifTestAdhanTitle,
        'body': _l10n.notifTestAdhanBody(userName),
        'muezzin': nativeMuezzinArg(selected, muezzin),
        'followRinger': follow,
        // التجربة تفتح شاشة الأذان نفسها (بسماء الظهر) حتى
        // تُحكم الشاشة والقفل على الهاتف قبل أي أذان حقيقي.
        'prayerKey': 'dhuhr',
        'prayerName': _l10n.prayerDhuhr,
        'muezzinName': muezzin == AdhanSounds.defaultId
            ? _l10n.notifMuezzinDefaultName
            : AdhanSounds.nameOf(selected),
      });
    } catch (e) {
      await _logError('scheduleTest', e);
    }
  }

  // ---------------------------------------------------------------------------
  // نظام الأذان الأصلي + التشخيص
  // ---------------------------------------------------------------------------

  Future<void> _nativeCancelAll() async {
    try {
      await _adhanChannel.invokeMethod('cancelAll');
    } catch (e) {
      await _logError('native cancelAll', e);
    }
  }

  Future<void> _nativeSchedule(List<Map<String, Object>> entries) async {
    try {
      await _adhanChannel.invokeMethod('schedule', {'entries': entries});
    } catch (e) {
      await _logError('native schedule', e);
    }
  }

  /// يستدعي أمراً أصلياً ويعيد نجاحه (فتح إعدادات، تشغيل، إيقاف...).
  Future<bool> nativeAction(String method, [Map<String, Object?>? args]) async {
    try {
      final r = await _adhanChannel.invokeMethod<bool>(method, args);
      return r ?? false;
    } catch (e) {
      await _logError('native $method', e);
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // شاشة الأذان: حالة/كتم/إيقاف/تذكير لاحق عبر القناة نفسها
  // ---------------------------------------------------------------------------

  /// لقطة الأذان الجاري من الخدمة الأصلية (active/prayerKey/
  /// startedMs/durationMs/userMuted/waitingSilent/focusMuted/
  /// ringer...). خريطة فارغة عند غياب القناة (اختبار/منصة أخرى)
  /// فتعتمد الشاشة عدّادها المحلي بلا انكسار.
  Future<Map<String, dynamic>> adhanState() async {
    try {
      final r = await _adhanChannel.invokeMapMethod<String, dynamic>('state');
      return r ?? const {};
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: adhan channel state failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:adhan-state',
        errorType: '${e.runtimeType}',
      );
      return const {};
    }
  }

  /// كتم/إلغاء كتم الأذان الجاري؛ null = لا أذان جارٍ الآن.
  Future<bool?> toggleAdhanMute() async {
    try {
      return await _adhanChannel.invokeMethod<bool>('toggleMute');
    } catch (e) {
      await _logError('toggleMute', e);
      return null;
    }
  }

  /// إيقاف الأذان الجاري فورًا (نفس مسار زر إيقاف الإشعار).
  Future<bool> stopAdhan() => nativeAction('stop');

  /// إعادة تشغيل أذان صلاة الآن من شاشتها بعد إيقاف/انتهاء:
  /// نفس المؤذن المختار/الافتراضي واحترام الصامت المحفوظين.
  Future<bool> replayAdhan(String prayerKey) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    var selected =
        prefs.getString('prayer_muezzin_$prayerKey') ??
        AdhanSounds.defaultMuezzinFor(prayerKey);
    // إعادة التشغيل بنفس فصل المجموعتين: عام محفوظ للفجر أو
    // مؤذن فجر لغيره يرجع لافتراضي فرضه لا يُشغَّل كما هو.
    if (!MuezzinCatalog.allowedFor(selected, prayerKey)) {
      selected = AdhanSounds.defaultMuezzinFor(prayerKey);
    }
    await UserAdhanSounds.load(force: true);
    final resolved = await AdhanSounds.resolvedId(selected);
    final name = PrayerSettings.labelFor(_l10n, prayerKey);
    return nativeAction('playNow', {
      'title': _l10n.notifAdhanTitle(
        name,
        prayerKey == 'fajr' ? _l10n.notifFajrNote : '',
      ),
      'body': _l10n.notifAdhanBody(
        await _getUserName(),
        resolved == AdhanSounds.defaultId
            ? _l10n.notifMuezzinDefaultName
            : AdhanSounds.nameOf(selected),
      ),
      'muezzin': nativeMuezzinArg(selected, resolved),
      'followRinger': prefs.getBool('adhan_follow_ringer') ?? true,
      'prayerKey': prayerKey,
      'prayerName': name,
      'muezzinName': resolved == AdhanSounds.defaultId
          ? _l10n.notifMuezzinDefaultName
          : AdhanSounds.nameOf(selected),
    });
  }

  /// «ذكّرني لاحقًا» من شاشة الأذان: إشعار بعد 10 دقائق يفتح
  /// المواقيت. معرّف ثابت 3902 (خارج نطاقات المزامنة فلا تمسحه
  /// إعادة جدولة لاحقة إلا cancelAll الكلي الذي يعيد بناء كل شيء؛
  /// ضغطة ثانية تستبدل التذكير نفسه لا تكدّس تذكيرات).
  /// يحترم الصامت/عدم الإزعاج كأي إشعار عادي.
  Future<bool> scheduleAdhanLaterReminder(String prayerKey) async {
    await init();
    if (!_initialized) return false;
    final name = PrayerSettings.labelFor(_l10n, prayerKey);
    final at = DateTime.now().add(const Duration(minutes: 10));
    // يُحفظ الموعد حتى تستعيده المزامنة الكاملة بعد cancelAll
    // (تغيير إعداد خلال الدقائق العشر كان يمسح التذكير بصمت).
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('adhan_later_at_ms', at.millisecondsSinceEpoch);
    await prefs.setString('adhan_later_prayer', prayerKey);
    await _schedule(
      id: 3902,
      title: _l10n.adhanLaterTitle,
      body: _l10n.adhanLaterBody(name),
      when: _toTz(at),
      channelId: 'rafiq_prayers_$_cv',
      channelName: _l10n.notifChannelPrayersName,
      importance: Importance.high,
      enableVibration: false,
      payloadOverride: 'prayer',
    );
    return true;
  }

  /// أصوات «قبل الفجر» الموجودة فعلًا في موارد raw لهذا البناء
  /// (أسماء `fajr_pre_*`)، تُقرأ ديناميكيًا من النظام الأصلي:
  /// ملف يرفعه مالك التطبيق في الريبو يظهر وحده في البناء
  /// التالي بلا تعديل كود، وغياب أي ملف = قائمة فارغة صادقة.
  Future<List<String>> listFajrPreSounds() async {
    try {
      final raw = await _adhanChannel.invokeListMethod<String>(
        'listFajrPreSounds',
      );
      final out =
          (raw ?? const <String>[])
              .where(FajrPreAlarmSettings.isValidSoundName)
              .toSet()
              .toList()
            ..sort(FajrPreAlarmSettings.compareForDisplay);
      return out;
    } catch (e) {
      await _logError('listFajrPreSounds', e);
      return const [];
    }
  }

  Future<Map<String, dynamic>> diagnostics() async {
    final userSounds = await UserAdhanSounds.load(force: true);
    final ids = <String>{...userSounds.map((u) => u.id)};

    Map<String, dynamic> native = {};
    String nativeError = '';
    try {
      final r = await _adhanChannel.invokeMapMethod<String, dynamic>(
        'diagnostics',
        {'muezzinIds': ids.toList()},
      );
      native = r ?? {};
    } catch (e) {
      nativeError = '$e';
    }

    int pending = -1;
    try {
      pending = await pendingCount();
    } catch (e) {
      await _logError('pendingCount', e);
    }

    return {
      ...native,
      'nativeError': nativeError,
      'pluginNotificationsEnabled': await notificationsEnabled(),
      'pluginExactAllowed': await canScheduleExactAlarms(),
      'pluginPending': pending,
      'lastError': await lastError(),
    };
  }

  // ---------------------------------------------------------------------------
  // المزامنة الكاملة — مجمّعة: جارية واحدة + إعادة تشغيل واحدة كحد أقصى
  // ---------------------------------------------------------------------------

  /// مزامنة فورية قابلة للانتظار (زر إعادة الجدولة اليدوي، منح
  /// إذن، استعادة نسخة): تلغي أي طلب خلفي مؤجل وتشغّل الآن،
  /// وإن كانت مزامنة جارية تنتظر إعادة التشغيل التي تغطي هذا
  /// الطلب. الطلبات المتكررة لا تتراكم: أحدث وسائط تفوز.
  Future<void> syncAllScheduledNotifications({
    required double lat,
    required double lng,
    required CalculationParameters params,
  }) {
    _pendingSync = (lat: lat, lng: lng, params: params);
    _syncDirty = true;
    return _startSyncDrain();
  }

  /// طلب مزامنة خلفية بعد تغيير فعلي: يرجع فورًا، ويبدأ بعد
  /// إطار الواجهة الحالي حتى يظهر الحفظ/الإغلاق/التنقل أولًا،
  /// وتندمج الطلبات المتقاربة في مزامنة واحدة (وأثناء جارية،
  /// في إعادة تشغيل واحدة بأحدث الإعدادات).
  void requestSyncInBackground({
    required double lat,
    required double lng,
    required CalculationParameters params,
  }) {
    _pendingSync = (lat: lat, lng: lng, params: params);
    _syncDirty = true;
    if (_syncRunning) return; // إعادة تشغيل واحدة بعد الجارية تكفي
    if (_backgroundSyncScheduled) return;
    _backgroundSyncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _backgroundSyncScheduled = false;
      unawaited(_startSyncDrain());
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  Future<void> _startSyncDrain() {
    if (_syncRunning) return _syncDone!.future;
    _syncRunning = true;
    final done = Completer<void>();
    _syncDone = done;
    unawaited(_drainSync(done));
    return done.future;
  }

  Future<void> _drainSync(Completer<void> done) async {
    try {
      while (_syncDirty) {
        _syncDirty = false;
        final args = _pendingSync!;
        try {
          await _doSync(args.lat, args.lng, args.params);
        } catch (e) {
          debugPrint('Sync error: $e');
        }
      }
    } finally {
      _syncRunning = false;
      if (!done.isCompleted) done.complete();
    }
  }

  Future<void> _doSync(
    double lat,
    double lng,
    CalculationParameters params,
  ) async {
    _syncHadError = false;
    await init();
    _exactAlarmsThisSync = await canScheduleExactAlarms();
    try {
      await _doSyncBody(lat, lng, params);
    } finally {
      _exactAlarmsThisSync = null;
    }
  }

  Future<void> _doSyncBody(
    double lat,
    double lng,
    CalculationParameters params,
  ) async {
    if (!_initialized) return;
    // المنطقة الزمنية تُقرأ من جديد عند كل مزامنة: init() يضبطها مرة
    // واحدة، فالسفر أو تغيير توقيت الجهاز والتطبيق حيّ كان يترك
    // التذكيرات اليومية على منطقة قديمة حتى إعادة التشغيل.
    await _configureLocalTimeZone();

    // نلغي ما سبق ثم نُعيد الجدولة كاملة بالإعدادات الحالية.
    // الودجات تُحدَّث دائمًا، حتى لو الإشعارات مقفولة.
    await pushWidgetPrayers(lat, lng, params);

    await _plugin.cancelAll();
    await _nativeCancelAll();
    // cancelAll مسح أيضًا إشعارات ليست من هذه المزامنة: كبسولات
    // الجيب وتنبيه انتهاء التركيز. تُعاد جدولتهما فورًا من
    // حالتهما المحفوظة، قبل أي خروج مبكر (إشعارات مقفولة مثلًا)
    // حتى لا يضيعا بصمت حتى فتح الجيب/شاشة التركيز.
    await _restoreForeignNotificationsAfterCancelAll();

    // هجرة اختيارات التسجيلات المزالة لتنبيه النظام الافتراضي قبل
    // قراءة أي اختيار، حتى لا تُجدوَل صلاة بصوت لم يعد موجودًا.
    await AdhanSounds.migrateRemovedSelections();
    await AdhanSounds.deleteLegacyFiles();
    final prefs = await SharedPreferences.getInstance();
    // مفاتيح مؤرخة أقدم من ٦٠ يومًا لا تتراكم بلا حد.
    await DatedPrefsPrune.prune(prefs);
    if (!(prefs.getBool('notif_master_enabled') ?? true)) {
      await _clearStaleError(prefs);
      return;
    }

    // أصوات المستخدم المستوردة: تحميل بياناتها قبل الجدولة حتى
    // يُحسم الاختيار لملفه الحقيقي ويظهر اسمه في نص الإشعار؛
    // اختيار بلا ملف على هذا الجهاز يرجع للافتراضي (resolvedId).
    await UserAdhanSounds.load(force: true);

    final userName = await _getUserName();
    final coords = Coordinates(lat, lng);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // إعدادات رفيق الجديدة (كانت تُحفظ ولا تُستهلك):
    final fajrSpecial = prefs.getBool('notif_fajr_special') ?? false;
    final afterPrayer = prefs.getBool('notif_after_prayer') ?? true;
    final afterPrayerMins =
        (prefs.getInt('notif_after_prayer_mins') ?? afterPrayerDefaultMins)
            .clamp(0, 120);
    final ramadanNotif = prefs.getBool('notif_ramadan') ?? true;
    final hijriOffsetAll = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final quietEnabled = prefs.getBool('notif_quiet_hours') ?? false;
    final quietH = (prefs.getInt('notif_quiet_hour') ?? 23).clamp(0, 23);
    final quietM = (prefs.getInt('notif_quiet_min') ?? 0).clamp(0, 59);
    final todayPt = PrayerTimes(coords, DateComponents.from(today), params);
    final fajrMinutes = todayPt.fajr.hour * 60 + todayPt.fajr.minute;
    bool inQuiet(DateTime t) => isInQuietHours(
      t,
      enabled: quietEnabled,
      startHour: quietH,
      startMin: quietM,
      fajrMinutes: fajrMinutes,
    );
    var ramadanId = 800;
    var afterPrayerId = 900;

    // ---- مواقيت الصلاة لعدة أيام ----
    int idCounter = 100;
    final nativeEntries = <Map<String, Object>>[];
    int nativeId = _nativeIdBase;
    final followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
    final fajrPre = FajrPreAlarmSettings.load(prefs);
    for (int dayOffset = 0; dayOffset < _nativeDaysAhead; dayOffset++) {
      final date = DateTime(today.year, today.month, today.day + dayOffset);
      final pt = PrayerTimes(coords, DateComponents.from(date), params);

      final prayers = <(String, String, DateTime)>[
        ('fajr', _l10n.prayerFajr, pt.fajr),
        ('dhuhr', _l10n.prayerDhuhr, pt.dhuhr),
        ('asr', _l10n.prayerAsr, pt.asr),
        ('maghrib', _l10n.prayerMaghrib, pt.maghrib),
        ('isha', _l10n.prayerIsha, pt.isha),
      ];

      for (final p in prayers) {
        final key = p.$1;
        final name = p.$2;
        final adhanAt = _toTz(p.$3);

        final adhanEnabled = prefs.getBool('prayer_notif_${key}_adhan') ?? true;
        // نفس القيم الافتراضية المعروضة في شاشة الإشعارات حتى لا
        // يظهر في الواجهة تنبيه لا يُجدول فعلياً: «قبل» افتراضيه
        // 15 دقيقة لمن لم يختر (beforePrayerDefaultMins)،
        // والمحفوظ — ولو صفرًا — محترم. الفجر وحده بلا تنبيه
        // قبل الأذان نهائيًا (قرار سابق؛ منبّه قبل الفجر المنفصل
        // يكفيه) مهما كانت القيمة المحفوظة/المستعادة.
        // قيم مستعادة/مستوردة قد تكون خارج النطاق: تُحصر قبل الجدولة.
        final beforeMins = key == 'fajr'
            ? 0
            : (prefs.getInt('prayer_notif_${key}_before') ??
                      beforePrayerDefaultMins)
                  .clamp(0, 120);
        final afterMins =
            (prefs.getInt('prayer_notif_${key}_after') ??
                    (key == 'fajr' ? 20 : 15))
                .clamp(0, 120);

        // الافتراضي مؤذن الفرض نفسه لمن لم يختر (فجر إسلام
        // صبحي، ظهر/عصر/عشاء العفاسي، مغرب القطامي)؛ اختيار
        // المستخدم المحفوظ — ولو تنبيه النظام صراحة — محترم
        // ما دام جائزًا لفرضه.
        final defaultMuezzin = AdhanSounds.defaultMuezzinFor(key);
        var muezzinId =
            prefs.getString('prayer_muezzin_$key') ?? defaultMuezzin;
        // فصل تام في الجدولة أيضًا: مؤذن عام لا يُجدوَل للفجر
        // ومؤذن فجر لا يُجدوَل لغيره مهما كان مصدر الاختيار
        // (منتقي قديم/استعادة نسخة)؛ يرجع لافتراضي فرضه.
        if (!MuezzinCatalog.allowedFor(muezzinId, key)) {
          muezzinId = defaultMuezzin;
        }
        // لو الصوت المختار مش متاح على الجهاز، الأذان بيتشغّل بتنبيه
        // النظام الافتراضي — والاسم في نص الإشعار بيتبع اللي هيتشغّل فعلاً.
        final playId = await AdhanSounds.resolvedId(muezzinId);
        // الاسم يتبع ما سيُشغَّل فعلًا: كتالوج بلا ملف مربوط يعني
        // تنبيه النظام، وكتالوج مربوط يعني اسم المؤذن لا اسم الملف.
        final muezzinName = playId == AdhanSounds.defaultId
            ? _l10n.notifMuezzinDefaultName
            : AdhanSounds.nameOf(muezzinId);
        // لا «قوة تنبيه» في التصميم المعتمد v3: أهمية ثابتة عالية
        // لتنبيهات قبل/بعد، واهتزاز فقط مع تنبيه الفجر الخاص.
        const strength = 1;
        const vibrate = false;
        final reminderChannel = prayerReminderChannelId(
          'rafiq_prayers_$_cv',
          strength,
          vibrate,
        );

        final beforeAt = adhanAt.subtract(Duration(minutes: beforeMins));
        if (adhanEnabled &&
            beforeMins > 0 &&
            dayOffset < _daysAhead &&
            !inQuiet(beforeAt)) {
          await _schedule(
            id: idCounter++,
            title: _l10n.notifBeforePrayerTitle(name, userName),
            body: _l10n.notifBeforePrayerBody(beforeMins, name),
            when: _toTz(beforeAt),
            channelId: reminderChannel,
            channelName: _l10n.notifChannelPrayersName,
            importance: importanceForStrength(strength),
            enableVibration: vibrate || strength == 2,
          );
        }

        if (adhanEnabled) {
          final fajrNote = key == 'fajr' ? _l10n.notifFajrNote : '';
          if (adhanAt.isAfter(tz.TZDateTime.now(tz.local))) {
            const effStrength = strength;
            final effVibrate = key == 'fajr' && fajrSpecial;
            nativeEntries.add({
              'id': nativeId++,
              'prayerKey': key,
              'whenMs': adhanAt.millisecondsSinceEpoch,
              'title': _l10n.notifAdhanTitle(name, fajrNote),
              'body': _l10n.notifAdhanBody(userName, muezzinName),
              'muezzin': nativeMuezzinArg(muezzinId, playId),
              'followRinger': followRinger,
              'strength': effStrength,
              'vibrate': effVibrate,
              // شاشة الأذان تعرض ما جُدول فعلًا لا اختيارًا لاحقًا.
              'prayerName': name,
              'muezzinName': muezzinName,
            });
            // تنبيه فجر خاص: تكرار بعد ٥ دقائق مع اهتزاز.
            if (key == 'fajr' && fajrSpecial) {
              nativeEntries.add({
                'id': nativeId++,
                'prayerKey': key,
                'whenMs': adhanAt
                    .add(const Duration(minutes: 5))
                    .millisecondsSinceEpoch,
                'title': _l10n.notifFajrRepeatTitle,
                'body': _l10n.notifAdhanBody(userName, muezzinName),
                'muezzin': nativeMuezzinArg(muezzinId, playId),
                'followRinger': followRinger,
                'strength': strength,
                'vibrate': true,
                'prayerName': name,
                'muezzinName': muezzinName,
              });
            }
          }
        }

        final afterAt = adhanAt.add(Duration(minutes: afterMins));
        if (adhanEnabled &&
            afterMins > 0 &&
            dayOffset < _daysAhead &&
            !inQuiet(afterAt)) {
          await _schedule(
            id: idCounter++,
            title: _l10n.notifIqamaTitle(name),
            body: _l10n.notifIqamaBody(userName),
            when: _toTz(afterAt),
            channelId: reminderChannel,
            channelName: _l10n.notifChannelPrayersName,
            importance: importanceForStrength(strength),
            enableVibration: vibrate || strength == 2,
          );
        }

        // أذكار بعد الصلاة: بعد كل صلاة بالدقائق المضبوطة.
        final adhkarAt = adhanAt.add(Duration(minutes: afterPrayerMins));
        if (adhanEnabled &&
            afterPrayer &&
            dayOffset < _daysAhead &&
            !inQuiet(adhkarAt)) {
          await _schedule(
            id: afterPrayerId++,
            title: _l10n.notifAfterPrayerTitle(name),
            body: _l10n.notifAfterPrayerBody(userName),
            when: _toTz(adhkarAt),
            channelId: 'rafiq_azkar_$_cv',
            channelName: _l10n.notifChannelAzkarName,
          );
        }
      }

      // منبّه قبل الفجر: مستقل عن تفعيل أذان الفجر نفسه وعن
      // ساعات الهدوء (هو قبل الفجر بطبيعته كالسحور)، ولا
      // يُجدوَل إلا مفعَّلًا وبصوت مختار — قبل وصول أي ملف
      // fajr_pre_* لا صوت يُختار فلا منبّه وهمي.
      for (final at in fajrPreAlarmPlan(
        fajrTimes: [pt.fajr],
        settings: fajrPre,
        now: now,
      )) {
        nativeEntries.add({
          'id': nativeId++,
          'prayerKey': 'fajr_pre',
          'whenMs': at.millisecondsSinceEpoch,
          'title': _l10n.notifFajrPreAlarmTitle,
          'body': _l10n.notifFajrPreAlarmBody(
            userName,
            '${fajrPre.minutesBefore}',
          ),
          'muezzin': fajrPre.sound,
          'followRinger': fajrPre.respectSilent,
          'strength': 1,
          'vibrate': fajrPre.vibrate,
          'repeatCount': fajrPre.repeatCount,
          'volumePct': fajrPre.volumePct,
          'stopLabel': _l10n.notifFajrPreStop,
        });
      }

      // رمضان: سحور/إفطار/تراويح لأيام رمضان داخل نافذة الجدولة.
      if (ramadanNotif && dayOffset < _daysAhead) {
        final hijri = HijriCalendar.fromDate(
          DateTime(date.year, date.month, date.day + hijriOffsetAll),
        );
        for (final r in ramadanReminderPlan(
          hijriMonth: hijri.hMonth,
          fajr: pt.fajr,
          maghrib: pt.maghrib,
          isha: pt.isha,
          now: now,
          suhoor: prefs.getBool('ramadan_alert_suhoor') ?? true,
          iftar: prefs.getBool('ramadan_alert_iftar') ?? true,
          taraweeh: prefs.getBool('ramadan_alert_taraweeh') ?? true,
        )) {
          // السحور مستثنى من الهدوء كالأذان (تنبيه صيام لا يحتمل الحذف).
          if (r.$1 != 'suhoor' && inQuiet(r.$2)) continue;
          final (title, body) = switch (r.$1) {
            'suhoor' => (
              _l10n.notifRamadanSuhoorTitle(userName),
              _l10n.notifRamadanSuhoorBody,
            ),
            'iftar' => (
              _l10n.notifRamadanIftarTitle(userName),
              _l10n.notifRamadanIftarBody,
            ),
            _ => (
              _l10n.notifRamadanTaraweehTitle(userName),
              _l10n.notifRamadanTaraweehBody,
            ),
          };
          await _schedule(
            id: ramadanId++,
            title: title,
            body: body,
            when: _toTz(r.$2),
            channelId: 'rafiq_events_$_cv',
            channelName: _l10n.notifChannelEventsName,
          );
        }
      }
    }

    // الأذان يُجدوَل عبر النظام الأصلي (يحترم وضع الصامت)
    await _nativeSchedule(nativeEntries);

    // ---- التذكيرات اليومية (تتكرر كل يوم عبر matchDateTimeComponents) ----
    // موعد يومي داخل ساعات الهدوء لا يُجدوَل أصلًا.
    bool dailyQuiet(int h, int m) =>
        inQuiet(DateTime(today.year, today.month, today.day, h, m));
    if ((prefs.getBool('notif_azkar_morning') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_morning_hour') ?? 6,
          prefs.getInt('notif_morning_min') ?? 0,
        )) {
      await scheduleDailyAzkar(
        id: 501,
        title: _l10n.notifMorningTitle(userName),
        body: _l10n.notifMorningBody,
        hour: prefs.getInt('notif_morning_hour') ?? 6,
        minute: prefs.getInt('notif_morning_min') ?? 0,
      );
    }
    if ((prefs.getBool('notif_azkar_evening') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_evening_hour') ?? 16,
          prefs.getInt('notif_evening_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: 502,
        title: _l10n.notifEveningTitle(userName),
        body: _l10n.notifEveningBody,
        hour: prefs.getInt('notif_evening_hour') ?? 16,
        minute: prefs.getInt('notif_evening_min') ?? 30,
      );
    }
    if ((prefs.getBool('notif_azkar_sleep') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_sleep_hour') ?? 22,
          prefs.getInt('notif_sleep_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: 503,
        title: _l10n.notifSleepTitle(userName),
        body: _l10n.notifSleepBody,
        hour: prefs.getInt('notif_sleep_hour') ?? 22,
        minute: prefs.getInt('notif_sleep_min') ?? 30,
      );
    }
    if ((prefs.getBool('notif_quran_wird') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_wird_hour') ?? 20,
          prefs.getInt('notif_wird_min') ?? 0,
        )) {
      await scheduleDailyAzkar(
        id: 504,
        title: _l10n.notifWirdTitle(userName),
        body: _l10n.notifWirdBody,
        hour: prefs.getInt('notif_wird_hour') ?? 20,
        minute: prefs.getInt('notif_wird_min') ?? 0,
      );
    }

    if ((prefs.getBool('notif_daily_dhikr') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_daily_dhikr_hour') ?? 9,
          prefs.getInt('notif_daily_dhikr_min') ?? 0,
        )) {
      await scheduleDailyAzkar(
        id: 505,
        title: _l10n.notifDailyDhikrTitle(userName),
        body: _l10n.notifDailyDhikrBody,
        hour: prefs.getInt('notif_daily_dhikr_hour') ?? 9,
        minute: prefs.getInt('notif_daily_dhikr_min') ?? 0,
      );
    }
    if ((prefs.getBool('notif_rafiqi_daily') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_rafiqi_hour') ?? 7,
          prefs.getInt('notif_rafiqi_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: 506,
        title: _l10n.notifRafiqiTitle(userName),
        body: _l10n.notifRafiqiBody,
        hour: prefs.getInt('notif_rafiqi_hour') ?? 7,
        minute: prefs.getInt('notif_rafiqi_min') ?? 30,
      );
    }

    // ---- المناسبات الهجرية (تشمل الأيام البيض شهريًا) ----
    if (prefs.getBool('notif_hijri_events') ?? true) {
      final hijriOffset = prefs.getInt('hijri_day_offset') ?? 0;
      var eventId = 700;
      for (final reminder in hijriReminderPlan(now, hijriOffset)) {
        if (inQuiet(reminder.notifyAt)) continue;
        final timing = reminder.startsTomorrow
            ? _l10n.notifHijriTimingTomorrow
            : _l10n.notifHijriTimingToday;
        await _schedule(
          id: eventId++,
          title: _l10n.notifHijriOccasionTitle(reminder.label),
          body: _l10n.notifHijriBody(userName, timing),
          when: _toTz(reminder.notifyAt),
          channelId: 'rafiq_events_$_cv',
          channelName: _l10n.notifChannelEventsName,
        );
      }
    }

    // بوابة رمضان: تنبيه قبلها بأسبوع وليلة الرؤية (مفاتيح شاشة
    // الانتظار نفسها)، وصدقة العشر الأواخر ٩ مساءً.
    if (ramadanNotif) {
      var gateId = 850;
      for (final r in ramadanGateReminderPlan(
        now: now,
        hijriOffset: hijriOffsetAll,
        weekBefore: prefs.getBool('ramadan_alert_week') ?? true,
        sightingNight: prefs.getBool('ramadan_alert_sighting') ?? true,
      )) {
        if (inQuiet(r.$2)) continue;
        await _schedule(
          id: gateId++,
          title: r.$1 == 'week'
              ? _l10n.notifRamadanWeekTitle
              : _l10n.notifRamadanSightingTitle,
          body: r.$1 == 'week'
              ? _l10n.notifRamadanWeekBody
              : _l10n.notifRamadanSightingBody,
          when: _toTz(r.$2),
          channelId: 'rafiq_events_$_cv',
          channelName: _l10n.notifChannelEventsName,
        );
      }
      var sadaqaId = 860;
      for (final at in ramadanSadaqaReminderPlan(
        now: now,
        hijriOffset: hijriOffsetAll,
        enabled: prefs.getBool('ramadan_sadaqa_reminder') ?? true,
        daysAhead: _daysAhead,
      )) {
        if (inQuiet(at)) continue;
        await _schedule(
          id: sadaqaId++,
          title: _l10n.notifRamadanSadaqaTitle,
          body: _l10n.notifRamadanSadaqaBody,
          when: _toTz(at),
          channelId: 'rafiq_events_$_cv',
          channelName: _l10n.notifChannelEventsName,
        );
      }
    }

    // تذكير «صدقة جارية» اليومي (افتراضي ٨ صباحًا، بوقت المستخدم) في نهاية
    // المزامنة الكاملة: بدأت بـ cancelAll فلا يمسحه مسح الكل،
    // وهو التذكير الوحيد للركن (معرّف 508، مفاتيح more_sadaqah_*).
    await _scheduleSadaqahReminder(prefs);
    // تذكير الميلاد بعد cancelAll كذلك حتى لا يمسحه مسح الكل.
    await syncBirthdayReminder();

    await _clearStaleError(prefs);
  }

  // ---------------------------------------------------------------------------
  // تذكير يومي متكرر — الإصلاح الأهم: matchDateTimeComponents يجعله يتكرر
  // ---------------------------------------------------------------------------

  Future<void> scheduleDailyAzkar({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (!_initialized) return;
    final now = tz.TZDateTime.now(tz.local);
    // وقت يومي مستعاد خارج النطاق (ساعة ٢٥ مثلًا) يُحصر بدل
    // أن يتحول لموعد في يوم آخر بصمت.
    final first = nextDailyOccurrence(
      tz.local,
      now,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );

    await _schedule(
      id: id,
      title: title,
      body: body,
      when: first,
      channelId: 'rafiq_azkar_$_cv',
      channelName: _l10n.notifChannelAzkarName,
      channelDescription: _l10n.notifChannelAzkarDesc,
      repeat: DateTimeComponents.time,
    );
  }

  // ---------------------------------------------------------------------------
  // تذكير «صدقة جارية» اليومي (معرّف ثابت 508)
  // ---------------------------------------------------------------------------

  static const int sadaqahReminderId = 508;

  /// مزامنة فورية لتذكير الصدقة بعد تبديله أو تغيير وقته من
  /// شاشته، بلا انتظار المزامنة الكاملة. يحترم مفتاح الإشعارات
  /// الرئيسي كما باقي التذكيرات اليومية؛ ساعات الهدوء لا تُلغيه
  /// لأنه وقت اختاره المستخدم صراحة لهذا التذكير وحده.
  Future<void> syncSadaqahReminder() async {
    await init();
    if (!_initialized) return;
    await _configureLocalTimeZone();
    final prefs = await SharedPreferences.getInstance();
    await _plugin.cancel(sadaqahReminderId);
    if (!(prefs.getBool('notif_master_enabled') ?? true)) return;
    await _scheduleSadaqahReminder(prefs);
  }

  Future<void> _scheduleSadaqahReminder(SharedPreferences prefs) async {
    // الافتراضي مفعّل ٨ صباحًا لمن لم يغيّره: غياب المفتاح يعني
    // «لم يُلمس»، ووجوده false إطفاء صريح يُحترم ولا يُجدول.
    if (!(prefs.getBool('more_sadaqah_reminder_enabled') ?? true)) return;
    final hour = (prefs.getInt('more_sadaqah_reminder_hour') ?? 8).clamp(0, 23);
    final minute = (prefs.getInt('more_sadaqah_reminder_minute') ?? 0).clamp(
      0,
      59,
    );
    final first = nextDailyOccurrence(
      tz.local,
      tz.TZDateTime.now(tz.local),
      hour,
      minute,
    );
    await _schedule(
      id: sadaqahReminderId,
      title: _l10n.moreSadaqahTitle,
      body: _l10n.moreSadaqahNotifBody,
      when: first,
      channelId: 'thalab_sadaqah_$_cv',
      channelName: _l10n.moreSadaqahChannelName,
      repeat: DateTimeComponents.time,
      importance: Importance.high,
    );
  }

  // ---------------------------------------------------------------------------
  // أدوات مساعدة
  // ---------------------------------------------------------------------------

  /// إشعار بلوغ هدف السبحة اليومي (100) — حدثي لا مجدول، مرة
  /// واحدة في اليوم، ويحترم مفتاح «هدف السبحة» في الإشعارات.
  Future<void> showTasbihGoalReached(int todayCount) async {
    await init();
    if (!_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}';
    if (!shouldNotifyTasbihGoal(
      enabled:
          (prefs.getBool('notif_master_enabled') ?? true) &&
          (prefs.getBool('notif_tasbih_goal') ?? true),
      todayCount: todayCount,
      notifiedDayKey: prefs.getString('notif_tasbih_goal_day'),
      todayKey: todayKey,
    )) {
      return;
    }
    await prefs.setString('notif_tasbih_goal_day', todayKey);
    final userName = await _getUserName();
    await _ensureChannel(
      id: 'rafiq_azkar_$_cv',
      name: _l10n.notifChannelAzkarName,
      description: _l10n.notifChannelAzkarDesc,
    );
    await _plugin.show(
      507,
      _l10n.notifTasbihGoalTitle(userName),
      _l10n.notifTasbihGoalBody('100'),
      NotificationDetails(
        android: AndroidNotificationDetails(
          'rafiq_azkar_$_cv',
          _l10n.notifChannelAzkarName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: 'tasbih',
    );
  }

  // ---------------------------------------------------------------------------
  // كبسولات «جيب الثعلب السري» (إضافة فقط — شريحة الجيب 2026-12-17)
  // ---------------------------------------------------------------------------

  /// نطاق معرّفات إشعارات الكبسولات: 2700–2899 (بعد المصروفات
  /// 2600–2699، وقبل أي نطاق آخر). المعرّف ثابت لكل كبسولة ما
  /// دامت موجودة، ويُحفظ مع موعده فقط في vault2_capsule_notif_v1
  /// (بلا عنوان ولا محتوى، وخارج النسخة الاحتياطية ببادئته).
  static const int pocketCapsuleIdBase = 2700;
  static const int pocketCapsuleIdCount = 200;
  static const String _pocketCapsuleKey = 'vault2_capsule_notif_v1';

  /// مزامنة إشعارات الكبسولات القادمة: [reminders] خريطة
  /// معرّف كبسولة ← موعد فتحها. تُلغى المجدولة التي لم تعد في
  /// القائمة، وتُجدوَل القادمة (الماضي لا يُجدوَل). النص عام
  /// مقصودًا: لا عنوان كبسولة ولا محتواها في الإشعار أبدًا.
  ///
  /// مزامنة الإشعارات الكاملة (_doSyncBody) تبدأ بـ cancelAll
  /// فتمسح هذه أيضًا؛ لذلك تعيدها المزامنة نفسها فورًا بعد
  /// المسح بـ [forceReschedule] (الخريطة المحفوظة تقول «مجدولة»
  /// وهي لم تعد كذلك، فبدون الفرض يتخطاها منطق «الثابت يبقى»).
  Future<void> syncPocketCapsuleReminders(
    Map<String, DateTime> reminders, {
    required String title,
    required String body,
    bool forceReschedule = false,
  }) async {
    await init();
    if (!_initialized) return;
    await _configureLocalTimeZone();
    final prefs = await SharedPreferences.getInstance();
    // قراءة المجدول سابقًا (معرّف كبسولة ← [notifId, openAtMs]).
    final previous = <String, (int, int)>{};
    final raw = prefs.getString(_pocketCapsuleKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = _decodePocketCapsuleMap(raw);
        previous.addAll(decoded);
      } catch (e) {
        ErrorLog.instance.record(
          'notifications: pocket capsule JSON unreadable',
          StackTrace.current,
          kind: 'notifications',
          where: 'notifications:pocket-capsule-decode',
          errorType: '${e.runtimeType}',
        );
        // خريطة تالفة: نبدأ من صفر بدل التعطل.
      }
    }
    final masterOn = prefs.getBool('notif_master_enabled') ?? true;
    final now = DateTime.now();
    final next = <String, (int, int)>{};
    final usedIds = <int>{};
    if (masterOn) {
      for (final e in reminders.entries) {
        if (!e.value.isAfter(now)) continue;
        var id = previous[e.key]?.$1 ?? -1;
        if (id < 0 || usedIds.contains(id)) {
          // معرّف مستقر من بصمة معرّف الكبسولة، مع تفادي التصادم.
          id =
              pocketCapsuleIdBase +
              (e.key.hashCode.abs() % pocketCapsuleIdCount);
          var guard = 0;
          while (usedIds.contains(id) && guard < pocketCapsuleIdCount) {
            id =
                pocketCapsuleIdBase +
                ((id - pocketCapsuleIdBase + 1) % pocketCapsuleIdCount);
            guard++;
          }
          if (usedIds.contains(id)) continue; // النطاق ممتلئ: بلا إشعار
        }
        usedIds.add(id);
        next[e.key] = (id, e.value.millisecondsSinceEpoch);
      }
    }
    // إلغاء ما لم يعد مطلوبًا أو تغيّر موعده/معرّفه.
    for (final e in previous.entries) {
      final n = next[e.key];
      if (n == null || n.$1 != e.value.$1 || n.$2 != e.value.$2) {
        await _plugin.cancel(e.value.$1);
      }
    }
    // جدولة الجديد/المتغير فقط؛ الثابت كما هو يبقى مجدولًا —
    // إلا بعد cancelAll فالثابت نفسه لم يعد مجدولًا فعليًا.
    for (final e in next.entries) {
      final prev = previous[e.key];
      if (!forceReschedule &&
          prev != null &&
          prev.$1 == e.value.$1 &&
          prev.$2 == e.value.$2) {
        continue;
      }
      await _ensureChannel(
        id: 'thalab_pocket_$_cv',
        name: title,
        importance: Importance.high,
      );
      final exact = await canScheduleExactAlarms();
      try {
        await _plugin.zonedSchedule(
          e.value.$1,
          title,
          body,
          tz.TZDateTime.from(
            DateTime.fromMillisecondsSinceEpoch(e.value.$2),
            tz.local,
          ),
          NotificationDetails(
            android: AndroidNotificationDetails(
              'thalab_pocket_$_cv',
              title,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
            ),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          // وجهة الضغطة: الجيب (تحتاج ربطًا في main — مُبلَّغ).
          payload: 'pocket_capsule',
        );
      } catch (err) {
        await _logError('pocket capsule id=${e.value.$1}', err);
      }
    }
    if (next.isEmpty) {
      await prefs.remove(_pocketCapsuleKey);
    } else {
      await prefs.setString(
        _pocketCapsuleKey,
        next.entries
            .map((e) => '${e.key}|${e.value.$1}|${e.value.$2}')
            .join('\n'),
      );
    }
  }

  static Map<String, (int, int)> _decodePocketCapsuleMap(String raw) {
    final out = <String, (int, int)>{};
    for (final line in raw.split('\n')) {
      final parts = line.split('|');
      if (parts.length != 3) continue;
      final id = int.tryParse(parts[1]);
      final at = int.tryParse(parts[2]);
      if (id == null || at == null) continue;
      out[parts[0]] = (id, at);
    }
    return out;
  }

  /// إعادة جدولة ما مسحه cancelAll وليس من جدولات هذه الخدمة:
  /// كبسولات الجيب (من خريطتها المحفوظة، بلا فتح الجيب وبلا أي
  /// محتوى) وتنبيه انتهاء مرحلة التركيز الجارية (من حالة
  /// المؤقت المحفوظة). فشل أيٍّ منهما لا يكسر المزامنة.
  Future<void> _restoreForeignNotificationsAfterCancelAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // الكبسولات تحترم المفتاح الرئيسي كما في جدولتها الأصلية؛
      // عند إقفاله تبقى الخريطة محفوظة لتعود عند إعادة فتحه
      // (استدعاء المزامنة وهو مقفول كان سيمسح الخريطة نفسها).
      if (prefs.getBool('notif_master_enabled') ?? true) {
        final raw = prefs.getString(_pocketCapsuleKey);
        if (raw != null && raw.isNotEmpty) {
          final stored = _decodePocketCapsuleMap(raw);
          if (stored.isNotEmpty) {
            await syncPocketCapsuleReminders(
              {
                for (final e in stored.entries)
                  e.key: DateTime.fromMillisecondsSinceEpoch(e.value.$2),
              },
              title: _l10n.vaultKindCapsule,
              body: _l10n.vaultCapsuleOpen,
              forceReschedule: true,
            );
          }
        }
      }
      await _restoreFocusEndNotification(prefs);
      await _restoreAdhanLaterReminder(prefs);
    } catch (e) {
      await _logError('restore foreign notifications', e);
    }
  }

  /// تنبيه التركيز (معرّف 3900، حمولة 'pomodoro' — نفس عقد
  /// FocusTimerController): يُعاد فقط إن كانت مرحلة تعمل فعلًا
  /// وموعدها لم يمر. لا يخضع للمفتاح الرئيسي لأن جدولته
  /// الأصلية لا تخضع له (جلسة بدأها المستخدم صراحة).
  Future<void> _restoreFocusEndNotification(SharedPreferences prefs) async {
    final raw = prefs.getString('focus_timer_state_v1');
    if (raw == null || raw.isEmpty) return;
    Map<String, dynamic> state;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = Map<String, dynamic>.from(decoded);
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: stored notification state unreadable',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:state-decode',
        errorType: '${e.runtimeType}',
      );
      return;
    }
    final deadlineMs = (state['deadlineMs'] as num?)?.toInt() ?? 0;
    if (state['running'] != true ||
        deadlineMs <= DateTime.now().millisecondsSinceEpoch) {
      return;
    }
    final isWork = state['isWork'] != false;
    final finishSound = state['finishSound'] != false;
    final finishVibration = state['finishVibration'] != false;
    final exact = _exactAlarmsThisSync ?? await canScheduleExactAlarms();
    try {
      await _plugin.zonedSchedule(
        3900,
        isWork ? _l10n.focusWorkDoneTitle : _l10n.focusBreakDoneTitle,
        isWork ? _l10n.focusWorkDoneBody : _l10n.focusBreakDoneBody,
        tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, deadlineMs),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'focus_timer',
            _l10n.focusNotifChannelName,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.reminder,
            enableVibration: finishVibration,
            vibrationPattern: finishVibration
                ? Int64List.fromList([0, 400, 200, 400])
                : null,
            playSound: finishSound,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: finishSound,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'pomodoro',
      );
    } catch (e) {
      await _logError('restore focus end notification', e);
    }
  }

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
      channelId: 'rafiq_prayers_$_cv',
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
