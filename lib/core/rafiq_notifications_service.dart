import 'dart:async';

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
import 'backup_reminder.dart';
import 'fajr_pre_alarm.dart';
import 'muezzin_catalog.dart';
import 'locale_controller.dart';
import 'adhkar_progress.dart';
import 'prayer_calc.dart';
import 'prayer_settings.dart';
import './error_log.dart';
part 'rafiq_notifications_platform.dart';
part 'rafiq_notifications_resync.dart';
part 'rafiq_notifications_schedule.dart';
part 'rafiq_notifications_native.dart';
part 'rafiq_notifications_sync.dart';
part 'rafiq_notifications_extras.dart';
part 'rafiq_notifications_capsule.dart';
part 'rafiq_notifications_restore.dart';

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

/// أول جمعة قادمة لتنبيه سورة الكهف بتوقيت الحائط المحلي.
///
/// البناء بالمكوّنات (يوم + إزاحة) لا بإضافة مدد مطلقة، فيثبت
/// موعد الحائط عبر انتقالات التوقيت الصيفي، ومع التكرار
/// الأسبوعي (dayOfWeekAndTime) يبقى كل جمعة في الوقت نفسه.
/// الافتراضي ٨ صباحًا: بعد الفجر والاستيقاظ المعتاد وقبل
/// انشغال النهار، ويغيّره المستخدم من حبة الوقت في المركز.
@visibleForTesting
DateTime nextFridayKahfOccurrence(DateTime now, int hour, int minute) {
  final h = hour.clamp(0, 23);
  final m = minute.clamp(0, 59);
  final daysAhead = (DateTime.friday - now.weekday + 7) % 7;
  var at = DateTime(now.year, now.month, now.day + daysAhead, h, m);
  if (!at.isAfter(now)) {
    at = DateTime(now.year, now.month, now.day + daysAhead + 7, h, m);
  }
  return at;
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

/// خطة تذكير يومي خاضع لساعات الهدوء على أفق محدود (ADH-09):
/// موعد كل يوم يُحسم بفجر يومه نفسه من [fajrMinutesByDay]
/// (العنصر الأول فجر اليوم)، لا بفجر يوم المزامنة وحده. قبلها
/// كان القرار يُتخذ مرة بفجر اليوم ثم يتكرر التذكير بلا حد عبر
/// matchDateTimeComponents، فيدخل الهدوء حين يتأخر الفجر ويظل
/// يرنّ، أو لا يُجدوَل أصلًا ولا يعود حين يتقدّم الفجر. طول
/// القائمة هو الأفق (14 يومًا كباقي التنبيهات غير الأذانية)،
/// والماضي لا يُجدوَل. البناء بالمكوّنات يحفظ ساعة الحائط عبر
/// انتقالات التوقيت الصيفي.
@visibleForTesting
List<DateTime> dailyReminderPlan({
  required DateTime now,
  required int hour,
  required int minute,
  required bool quietEnabled,
  required int quietStartHour,
  required int quietStartMin,
  required List<int> fajrMinutesByDay,
}) {
  // وقت يومي مستعاد خارج النطاق (ساعة ٢٥ مثلًا) يُحصر بدل أن
  // يتحول لموعد في يوم آخر بصمت.
  final h = hour.clamp(0, 23);
  final m = minute.clamp(0, 59);
  final out = <DateTime>[];
  for (var day = 0; day < fajrMinutesByDay.length; day++) {
    final at = DateTime(now.year, now.month, now.day + day, h, m);
    if (!at.isAfter(now)) continue;
    if (isInQuietHours(
      at,
      enabled: quietEnabled,
      startHour: quietStartHour,
      startMin: quietStartMin,
      fajrMinutes: fajrMinutesByDay[day],
    )) {
      continue;
    }
    out.add(at);
  }
  return out;
}

/// هل نافذة الهدوء (من البدء حتى الفجر) أطول من نصف اليوم؟
/// بدء بعد الفجر صباحًا (٦:٠٠ والفجر ٥:٠٠) يجعلها ٢٣ ساعة —
/// اليوم كله تقريبًا — فتُكتم التنبيهات غير الأذانية كلها. لا قيد
/// صامت يغيّر اختيار المستخدم؛ مركز الإشعارات يحذّره في سطر
/// الهدوء نفسه متى تجاوزت النافذة ١٢ ساعة، والبدء الليلي المعتاد
/// (٢٣:٠٠ مثلًا) لا تحذير عليه. البدء عند الفجر نفسه نافذة فارغة.
bool quietWindowCoversMostOfDay({
  required int startHour,
  required int startMin,
  required int fajrMinutes,
}) {
  final start = startHour * 60 + startMin;
  final window = (fajrMinutes - start) % (24 * 60);
  return window > 12 * 60;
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

  /// مفاتيح أذكار بعد الصلاة لكل فرض على حدة. المفتاحان العامان
  /// القديمان (`notif_after_prayer`/`notif_after_prayer_mins`) لا
  /// يُقرآن إلا للهجرة مرة واحدة إلى هذه المفاتيح.
  static String afterPrayerEnabledKey(String prayerKey) =>
      'prayer_notif_${prayerKey}_adhkar';

  static String afterPrayerMinsKey(String prayerKey) =>
      'prayer_notif_${prayerKey}_adhkar_mins';

  static const List<String> afterPrayerPrayerKeys = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];

  /// قيمة الفرض إن حُفظت، وإلا الاختيار العام القديم إن وُجد،
  /// وإلا مفعّلة افتراضيًا كما كانت قبل فصلها لكل صلاة.
  static bool afterPrayerEnabledFor(
    SharedPreferences prefs,
    String prayerKey,
  ) =>
      prefs.getBool(afterPrayerEnabledKey(prayerKey)) ??
      prefs.getBool('notif_after_prayer') ??
      true;

  /// دقائق الفرض إن حُفظت، وإلا الدقائق العامة القديمة إن
  /// وُجدت، وإلا 30 دقيقة لمن لم يغيّر شيئًا.
  static int afterPrayerMinsFor(SharedPreferences prefs, String prayerKey) =>
      (prefs.getInt(afterPrayerMinsKey(prayerKey)) ??
              prefs.getInt('notif_after_prayer_mins') ??
              afterPrayerDefaultMins)
          .clamp(0, 120);

  /// هجرة الاختيار العام القديم إلى كل صلاة مرة واحدة: تُملأ
  /// المفاتيح الناقصة فقط (اختيار فرض محفوظ لا يُكتب فوقه)،
  /// ثم يُحذف العامان حتى لا يعودا مصدرًا ثانيًا للحقيقة.
  /// بلا أي مفتاح عام لا يُكتب شيء وتبقى الافتراضيات قراءةً فقط.
  static Future<void> migrateAfterPrayerPrefs(SharedPreferences prefs) async {
    final hasLegacy =
        prefs.containsKey('notif_after_prayer') ||
        prefs.containsKey('notif_after_prayer_mins');
    if (!hasLegacy) return;
    for (final key in afterPrayerPrayerKeys) {
      if (!prefs.containsKey(afterPrayerEnabledKey(key))) {
        await prefs.setBool(
          afterPrayerEnabledKey(key),
          afterPrayerEnabledFor(prefs, key),
        );
      }
      if (!prefs.containsKey(afterPrayerMinsKey(key))) {
        await prefs.setInt(
          afterPrayerMinsKey(key),
          afterPrayerMinsFor(prefs, key),
        );
      }
    }
    await prefs.remove('notif_after_prayer');
    await prefs.remove('notif_after_prayer_mins');
  }

  /// معرّف أذكار الاستيقاظ الثابت القديم (قبل أفق ADH-09):
  /// يبقى لوجهة أي إشعار مجدول سابقًا، والجدولة الجديدة على
  /// نطاق dailyReminderIdBase، وcancelAll أول المزامنة يلغي
  /// التكرار القديم بلا حد.
  static const int wakingAdhkarNotificationId = 510;

  /// تذكير النسخ الاحتياطي الشهري: معرّف ثابت ووجهته شاشة
  /// النسخ نفسها. النص عام بلا أي محتوى من بيانات المستخدم.
  static const int backupReminderNotificationId = 511;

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

  /// أفق مواقيت الويدجت: 30 يومًا بنفس أفق الأذان الأصلي
  /// (_nativeDaysAhead)، فلا تبلى الويدجت قبل الأذان. حد
  /// البيات صريح بعده: الويدجت لا تعرض يومًا ماضيًا كأنه
  /// اليوم أبدًا (GEN-01)، بل حالة «لا توجد مواقيت» حتى
  /// يُفتح التطبيق ويُدفع أفق جديد.
  static const int widgetPrayerDays = 30;

  /// يدفع مواقيت الصلاة (30 يومًا) للودجات. مستقل عن إعدادات الإشعارات.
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
      for (int d = 0; d < widgetPrayerDays; d++) {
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
      await RafiqNotificationsService._widgetChannel.invokeMethod(
        'savePrayers',
        {'slots': slots},
      );
    } catch (e) {
      await _logError('widget prayers', e);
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
  /// لو لم يُفتح التطبيق لأسابيع. تنبيهات "قبل/بعد" تبقى على RafiqNotificationsService._daysAhead لتفادي حدّ المنبّهات.
  static const int _nativeDaysAhead = 30;

  /// اللاحقة تُغيَّر عند تعديل إعدادات القنوات، لأن أندرويد يثبّت صوت القناة
  /// وأهميتها عند أول إنشاء ولا يحدّثها لاحقاً.
  static const String _cv = 'v3';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// فشل تجهيز الإشعارات في هذا التشغيل. يُسجَّل ويُعرض في لوحة
  /// الحالة، فلا يبقى الأذان صامتًا بلا سبب معروف للمستخدم.
  bool _initFailed = false;

  /// هل فشل التجهيز؟ تُقرأ من لوحة حالة الإشعارات.
  bool get initFailed => _initFailed;

  /// وجهة ضغطة الإشعار: تُسجّلها الواجهة الرئيسية، وما يصل قبل
  /// جاهزيتها (إقلاع بارد) يُحفظ في [RafiqNotificationsService.pendingPayload] لتستهلكه.
  static void Function(String payload)? onNotificationTap;
  static String? pendingPayload;

  static void _handleTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final handler = onNotificationTap;
    if (handler != null) {
      handler(payload);
    } else {
      RafiqNotificationsService.pendingPayload = payload;
    }
  }

  /// نطاق معرّفات أفق التذكيرات اليومية (ADH-09): 1100–1323،
  /// ست خانات (استيقاظ/صباح/مساء/نوم/ورد/ذكر يومي)
  /// بخطوة 32 يومًا لكل خانة، والأفق الفعلي 14 يومًا. خارج كل
  /// النطاقات القائمة (صلوات 100–499، ثابتة 501–511، مناسبات
  /// 700–999، كبسولات 2700–2899).
  static const int dailyReminderIdBase = 1100;
  static const int dailyReminderSlotStride = 32;
  static const int dailyReminderSlotCount = 6;

  /// معرّف موعد [dayIndex] من أفق التذكير اليومي ذي الخانة
  /// [slot] (ترتيب الخانات في مزامنة التذكيرات اليومية).
  static int dailyReminderId(int slot, int dayIndex) =>
      dailyReminderIdBase + slot * dailyReminderSlotStride + dayIndex;

  /// وجهة كل إشعار من نطاق معرّفه الثابت في الجدولة.
  static String payloadForId(int id) {
    // أفق التذكيرات اليومية: الوجهة بحسب الخانة، كالمعرّفات
    // الثابتة القديمة 501–506 و510 تمامًا.
    if (id >= dailyReminderIdBase &&
        id <
            dailyReminderIdBase +
                dailyReminderSlotCount * dailyReminderSlotStride) {
      return switch ((id - dailyReminderIdBase) ~/ dailyReminderSlotStride) {
        0 => 'adhkar:istiqaz',
        1 => 'adhkar:sabah',
        2 => 'adhkar:masaa',
        3 => 'adhkar:nawm',
        // الورد اليومي وجهته الختمة نفسها، والذكر اليومي
        // يفتح مركز الإشعارات حيث يُضبط (لا شاشة «رفيقي»
        // المحذوفة).
        4 => 'khatma',
        _ => 'notifications',
      };
    }
    return switch (id) {
      501 => 'adhkar:sabah',
      502 => 'adhkar:masaa',
      503 => 'adhkar:nawm',
      504 => 'khatma',
      507 => 'tasbih',
      509 => 'age',
      510 => 'adhkar:istiqaz',
      // سورة الكهف: أول آية منها في المصحف مباشرة.
      fridayKahfNotificationId => fridayKahfPayload,
      >= 700 && < 800 => 'calendar',
      >= 800 && < 900 => 'ramadan',
      >= 900 && < 1000 => 'adhkar:salah',
      >= 100 && < 500 => 'prayer',
      // معرّف قديم/غير معروف: مركز الإشعارات وجهة آمنة
      // باقية، لا شاشة محذوفة.
      _ => 'notifications',
    };
  }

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
      _initFailed = false;
      // كنس تذكيرات الدفتر المحذوف مرة واحدة (C-02)، لا يعطّل
      // الإقلاع ولا الأذان لو فشل.
      await cancelLegacyNotesRemindersOnce();
    } catch (e) {
      _initFailed = true;
      ErrorLog.instance.record(
        'notifications: init failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:init',
        errorType: '${e.runtimeType}',
      );
      debugPrint('RafiqNotificationsService init error: $e');
    }
  }

  /// تذكير يوم الميلاد الاحتفالي: يُجدوَل سنويًا (نفس اليوم
  /// والوقت كل سنة) من تاريخ الميلاد المحفوظ محليًا، بقناة
  /// إشعارات عادية تحترم الصامت وعدم الإزعاج. الإلغاء أو حذف
  /// تاريخ الميلاد يلغي الجدولة فورًا.
  static const int birthdayNotificationId = 509;

  /// تنبيه سورة الكهف الأسبوعي: معرّف ثابت تالٍ للثابتة
  /// القائمة (501–511)، وحمولته آية الكهف الأولى فيفتح
  /// المصحف عليها بمسار verse: القائم في الواجهة الرئيسية.
  static const int fridayKahfNotificationId = 512;
  static const String fridayKahfPayload = 'verse:18:1';

  /// مفاتيح تنبيه الكهف وافتراضياته (مفعّل، الجمعة ٨ صباحًا)
  /// مصدر واحد تقرأه الجدولة والمركز والنسخة الاحتياطية.
  static const String fridayKahfEnabledKey = 'notif_friday_kahf';
  static const String fridayKahfHourKey = 'notif_friday_kahf_hour';
  static const String fridayKahfMinuteKey = 'notif_friday_kahf_min';
  static const int fridayKahfDefaultHour = 14;
  static const int fridayKahfDefaultMinute = 0;

  /// نطاق معرّفات إشعارات الكبسولات: 2700–2899 (بعد المصروفات
  /// 2600–2699، وقبل أي نطاق آخر). المعرّف ثابت لكل كبسولة ما
  /// دامت موجودة، ويُحفظ مع موعده فقط في vault2_capsule_notif_v1
  /// (بلا عنوان ولا محتوى، وخارج النسخة الاحتياطية ببادئته).
  static const int pocketCapsuleIdBase = 2700;
  static const int pocketCapsuleIdCount = 200;
  static const String _pocketCapsuleKey = 'vault2_capsule_notif_v1';
  static Map<String, (int, int)> _decodePocketCapsuleMap(String raw) {
    final out = <String, (int, int)>{};
    for (final line in raw.split('\n')) {
      final parts = line.split('|');
      if (parts.length != 3) continue;
      final id = int.tryParse(parts[1]);
      final at = int.tryParse(parts[2]);
      if (id == null || at == null) continue;
      // خريطة تالفة/معدّلة بمعرّف خارج نطاق الكبسولات كانت
      // تجعل مزامنة الكبسولة تلغي/تستبدل إشعار صلاة أو الكهف.
      if (id < pocketCapsuleIdBase ||
          id >= pocketCapsuleIdBase + pocketCapsuleIdCount) {
        continue;
      }
      out[parts[0]] = (id, at);
    }
    return out;
  }
}
