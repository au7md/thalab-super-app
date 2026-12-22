import 'package:hijri/hijri_calendar.dart';

/// منطق نقي لويدجت الشاشة الرئيسية الست: اختيار آية اليوم، ذكر
/// الوقت، أقرب مناسبة هجرية، خطوة رفيقي الجاية، ووجهات اللمس.
/// بلا واجهة وبلا تخزين حتى يُختبر وحده؛ الخدمة في
/// widget_snapshot_service.dart تجمع البيانات الحقيقية وتدفعها
/// للجانب الأصلي، والرسم كله RemoteViews في Kotlin.

/// آية اليوم: قائمة قصيرة مختارة بعناية، والنص نفسه يأتي وقت
/// التشغيل من بيانات المصحف داخل التطبيق (حزمة quran) لا من هنا؛
/// هنا المرجع فقط (سورة:آية) فالمصدر موثّق دائمًا بجانب النص.
const List<(int, int)> widgetVerseRefs = [
  (94, 6),
  (13, 28),
  (2, 152),
  (14, 7),
  (40, 60),
  (55, 13),
  (3, 139),
  (2, 186),
  (65, 3),
  (12, 87),
  (29, 69),
  (2, 153),
  (3, 160),
  (94, 5),
  (94, 7),
  (2, 201),
  (21, 87),
  (39, 53),
  (9, 51),
  (2, 286),
  (94, 8),
  (1, 5),
  (3, 173),
  (8, 46),
];

/// مرجع آية يوم بعينه: دوران ثابت باليوم التقويمي فلا تتغير
/// الآية بإعادة فتح التطبيق، وتتغير منتصف الليل.
(int, int) widgetVerseRefFor(DateTime day) {
  final epochDay =
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  return widgetVerseRefs[epochDay.abs() % widgetVerseRefs.length];
}

/// قسم «ذكر وقتك» بنفس منطق بانر مركز الأذكار ورفيقي حتى لا
/// يختلف الذكر بين الشاشة والويدجت.
String widgetAdhkarKeyForHour(int hour) {
  if (hour >= 4 && hour < 7) return 'istiqaz';
  if (hour >= 7 && hour < 15) return 'sabah';
  if (hour >= 15 && hour < 20) return 'masaa';
  return 'nawm';
}

/// مناسبة هجرية كما في شاشة التقويم (نفس القائمة، بلا ادعاءات
/// فضل): المعرّف يترجم من ARB في الخدمة.
const List<(String, int, int)> widgetHijriEvents = [
  ('newYear', 1, 1),
  ('ashura', 1, 10),
  ('rajabStart', 7, 1),
  ('isra', 7, 27),
  ('midShaban', 8, 15),
  ('ramadanStart', 9, 1),
  ('laylatAlQadr', 9, 21),
  ('eidAlFitr', 10, 1),
  ('arafah', 12, 9),
  ('eidAlAdha', 12, 10),
];

/// أقرب مناسبة هجرية قادمة (اليوم نفسه = صفر) مع إزاحة الهلال
/// التي ضبطها المستخدم، بنفس حساب شاشة التقويم.
({String id, int daysUntil}) widgetNextHijriEvent(
  DateTime now,
  int hijriOffset,
) {
  final today = DateTime(now.year, now.month, now.day);
  final adjusted = DateTime(today.year, today.month, today.day + hijriOffset);
  final todayH = HijriCalendar.fromDate(adjusted);
  String bestId = widgetHijriEvents.first.$1;
  var bestDays = 1 << 30;
  for (final e in widgetHijriEvents) {
    var year = todayH.hYear;
    if (e.$2 < todayH.hMonth || (e.$2 == todayH.hMonth && e.$3 < todayH.hDay)) {
      year++;
    }
    final g = HijriCalendar().hijriToGregorian(year, e.$2, e.$3);
    final gregorian = DateTime(g.year, g.month, g.day - hijriOffset);
    final days = DateTime.utc(
      gregorian.year,
      gregorian.month,
      gregorian.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    if (days >= 0 && days < bestDays) {
      bestDays = days;
      bestId = e.$1;
    }
  }
  return (id: bestId, daysUntil: bestDays == 1 << 30 ? 0 : bestDays);
}

/// حالة رمضان للويدجت: داخل الشهر (اليوم الهجري) أو الأيام
/// الباقية على أوله، بإزاحة الهلال نفسها التي تفتح ركن رمضان.
({bool inRamadan, int hijriDay, int daysUntil}) widgetRamadanState(
  DateTime now,
  int hijriOffset,
) {
  final adjusted = DateTime(now.year, now.month, now.day + hijriOffset);
  final h = HijriCalendar.fromDate(adjusted);
  if (h.hMonth == 9) {
    return (inRamadan: true, hijriDay: h.hDay, daysUntil: 0);
  }
  final targetYear = h.hMonth > 9 ? h.hYear + 1 : h.hYear;
  final g = HijriCalendar().hijriToGregorian(targetYear, 9, 1);
  final start = DateTime(g.year, g.month, g.day - hijriOffset);
  final days = DateTime.utc(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return (inRamadan: false, hijriDay: h.hDay, daysUntil: days < 0 ? 0 : days);
}

/// خطوة رفيقي الجاية: أول خطوة لم تتم من خطوات اليوم الخمس
/// (صباح، ورد، مساء، سبحة، نوم) أو -1 لو تمت كلها. نفس ترتيب
/// شاشة رفيقي، والحساب من التقدم الحقيقي لا من تعليم يدوي وحده.
int widgetRafiqiNextStep(List<bool> steps) => steps.indexOf(false);

/// وجهات لمس الويدجت: قائمة مغلقة واحدة يتقاسمها Dart وKotlin
/// (MainActivity يرفض أي حمولة خارجها، فلا يفتح تطبيق آخر شاشة
/// من داخل الثعلب). الصيغ ذات الوسائط تُفحص بنفس النمط هنا.
bool isWidgetPayload(String payload) {
  const fixed = {
    'prayer',
    'mushaf',
    'wird',
    'khatma',
    'tasbih',
    'qibla',
    'calendar',
    'ramadan',
    'gallery',
    'music',
    'music:play',
    'music:ff',
    'music:rw',
    'qr',
    'sadaqah',
    'rafiqi',
    'more',
    'notes',
    'search',
    'focus',
  };
  if (fixed.contains(payload)) return true;
  if (payload.startsWith('adhkar:')) {
    return const {
      'sabah',
      'masaa',
      'istiqaz',
      'nawm',
    }.contains(payload.substring(7));
  }
  if (payload.startsWith('verse:')) {
    final parts = payload.split(':');
    if (parts.length != 3) return false;
    final surah = int.tryParse(parts[1]);
    final verse = int.tryParse(parts[2]);
    return surah != null &&
        verse != null &&
        surah >= 1 &&
        surah <= 114 &&
        verse >= 1 &&
        verse <= 286;
  }
  return false;
}

/// تبويب القسم الذي تهبط فيه وجهة الويدجت عند الرجوع منها:
/// رفيق 0، المعرض 1، الصوتيات 2، المزيد 3.
int widgetPayloadTab(String payload) {
  if (payload.startsWith('gallery')) return 1;
  if (payload.startsWith('music')) return 2;
  if (payload == 'qr' ||
      payload == 'sadaqah' ||
      payload == 'more' ||
      payload == 'notes' ||
      payload == 'search' ||
      payload == 'focus') {
    return 3;
  }
  return 0;
}

/// اختصارا ويدجت الصلاة القابلان للتخصيص من إعدادات
/// المواقيت: قائمة مغلقة واحدة يتقاسمها Dart وKotlin،
/// والافتراضي المصحف والأذكار كما في محاكاة v2 المعتمدة.
const List<String> prayerWidgetShortcutOptions = [
  'mushaf',
  'tasbih',
  'qibla',
  'adhkar',
  'qr',
  'calendar',
];

const String prayerWidgetShortcut1Key = 'prayer_widget_shortcut_1';
const String prayerWidgetShortcut2Key = 'prayer_widget_shortcut_2';

/// تطبيع اختيارين محفوظين: غريب أو مكرر يعود لافتراضي آمن،
/// فلا تنكسر الويدجت ولا تتكرر البلاطتان أبدًا.
(String, String) normalizePrayerWidgetShortcuts(String? first, String? second) {
  var a = prayerWidgetShortcutOptions.contains(first) ? first! : 'mushaf';
  var b = prayerWidgetShortcutOptions.contains(second) ? second! : 'adhkar';
  if (b == a) b = a == 'adhkar' ? 'mushaf' : 'adhkar';
  return (a, b);
}

/// نمط ويدجت الصلاة القديم: محاكاة widgets-adhan-v2 المعتمدة
/// نظام موحّد واحد بلا أنماط، فهذه المفاتيح لم تعد تُقرأ في
/// Kotlin وبقيت هنا فقط حتى لا تنكسر شاشة الإعدادات الحالية
/// إلى أن تُنظَّف؛ لا تُبنَ عليها واجهة جديدة.
const List<String> prayerWidgetStyleOptions = ['balanced', 'hero', 'times'];

const String prayerWidgetStyleKey = 'prayer_widget_style';
const String prayerWidgetShowShortcutsKey = 'prayer_widget_show_shortcuts';
const String prayerWidgetShowDatesKey = 'prayer_widget_show_dates';
const String prayerWidgetShowAdhkarKey = 'prayer_widget_show_adhkar';

String normalizePrayerWidgetStyle(String? style) =>
    prayerWidgetStyleOptions.contains(style) ? style! : 'balanced';
