import 'package:hijri/hijri_calendar.dart';
import 'package:quran/quran.dart' as quran;

/// منطق نقي لويدجت الشاشة الرئيسية الأربع: اختيار آية اليوم، ذكر
/// الوقت، أقرب مناسبة هجرية، ووجهات اللمس.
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

/// خطوة رفيقي الجاية: أول خطوة لم تتم من خطوات اليوم الخمس
/// (صباح، ورد، مساء، سبحة، نوم) أو -1 لو تمت كلها. نفس ترتيب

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
    'more',
    'notifications',
    'music:play',
    'music:next',
    'music:prev',
    // قديمتان من نسخ ويدجت قبل تحويل الزرين لمقطع تالٍ/سابق:
    // تبقيان مقبولتين حتى لا تنكسر نية في الطريق.
    'music:ff',
    'music:rw',
    'qr',
    'sadaqah',
    'rafiqi',
    'recitations',
    'alarm',
    'focus',
    'notes',
    'students',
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
    return parseVersePayload(payload) != null;
  }
  return false;
}

/// حمولة آية `verse:<سورة>:<آية>` من ويدجت/إشعار: مرجع صالح
/// فقط، وإلا `null`. الحدّ هو عدد آيات السورة نفسها لا سقف
/// عام (286): `verse:94:9` و`verse:1:286` كانتا تمرّان بسقف
/// عام ثم ترميان/تخطئان عند حساب صفحة المصحف، وحمولة ناقصة
/// (`verse:`/`verse:2`) كانت ترمي RangeError في شاشة الفتح.
(int, int)? parseVersePayload(String payload) {
  final parts = payload.split(':');
  if (parts.length != 3 || parts[0] != 'verse') return null;
  final surah = int.tryParse(parts[1]);
  final verse = int.tryParse(parts[2]);
  if (surah == null || verse == null) return null;
  if (surah < 1 || surah > 114) return null;
  if (verse < 1 || verse > quran.getVerseCount(surah)) return null;
  return (surah, verse);
}

/// تبويب القسم الذي تهبط فيه وجهة الويدجت عند الرجوع منها:
/// رفيق 0، المعرض 1، الصوتيات 2، المزيد 3.
int widgetPayloadTab(String payload) {
  if (payload.startsWith('gallery')) return 1;
  if (payload.startsWith('music')) return 2;
  if (payload == 'more' ||
      payload == 'qr' ||
      payload == 'alarm' ||
      payload == 'focus' ||
      payload == 'notes' ||
      payload == 'students') {
    return 3;
  }
  return 0;
}

/// تخصيص الويدجت كله في قاعدة واحدة داخل إعدادات «المزيد»
/// (widget_customization.dart)؛ لا أنماط ولا اختصارا صلاة
/// منفصلان بعد اعتماد الكحلي العملي رقم ١.
