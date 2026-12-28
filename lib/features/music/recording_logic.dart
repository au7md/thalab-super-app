/// منطق نقي لقسم التسجيل الصوتي: تحويل سعة الميكروفون الحقيقية
/// إلى مستوى موجة مقروء، تنسيق العدّاد، تنظيف اسم التسجيل الجديد،
/// والتحقق من مدة ناتج التحرير قبل حفظه. بلا واجهة ولا قنوات نظام
/// حتى يُختبَر مباشرة.
library;

import 'dart:math' as math;

/// أرضية الموجة وقت الصمت: شريط صغير صادق، لا اختفاء ولا نقطة جامدة.
const double waveFloorLevel = 0.04;

/// سعة خام من MediaRecorder.getMaxAmplitude (0..32767) إلى مستوى
/// موجة 0..1 بمقياس ديسيبل. المقياس الخطي القديم (amp/32767) كان
/// يجعل الكلام العادي (سعة ~500-3000) يظهر نقاطًا عند الأرضية رغم
/// أن الصوت مسموع بوضوح؛ الديسيبل يطابق إدراك الأذن: ‎-55dB‎ صمت
/// عملي و0dB أعلى سعة ممكنة.
double amplitudeToWaveLevel(int rawAmplitude) {
  if (rawAmplitude <= 0) return waveFloorLevel;
  final clamped = rawAmplitude.clamp(1, 32767).toDouble();
  final db = 20 * (math.log(clamped / 32767) / math.ln10);
  final level = (db + 55) / 55;
  return level.clamp(waveFloorLevel, 1.0).toDouble();
}

/// تنعيم مستوى الموجة: صعود سريع مع الصوت (هجوم) ونزول أبطأ
/// (تحرير) حتى لا ترتعش الأعمدة ولا تتأخر عن الكلام.
double smoothWaveLevel(double previous, double next) {
  final prev = previous.isFinite
      ? previous.clamp(waveFloorLevel, 1.0).toDouble()
      : waveFloorLevel;
  final target = next.isFinite
      ? next.clamp(waveFloorLevel, 1.0).toDouble()
      : waveFloorLevel;
  final factor = target > prev ? 0.75 : 0.35;
  return prev + (target - prev) * factor;
}

/// إزاحة أعمدة الموجة خطوة وإضافة مستوى جديد في آخرها، في
/// مكانها بلا تغيير طول القائمة: القائمة ثابتة الطول
/// (List.filled) فـremoveAt/add عليها يرمي UnsupportedError
/// كل نبضة ويملأ سجل الأخطاء.
void pushWaveLevel(List<double> bars, double level) {
  if (bars.isEmpty) return;
  for (var i = 0; i < bars.length - 1; i++) {
    bars[i] = bars[i + 1];
  }
  bars[bars.length - 1] = level;
}

/// عدّاد التسجيل: mm:ss.t وقبل الساعة، وh:mm:ss.t بعدها.
/// الأعشار من المدة الحقيقية لا من عدد نبضات المؤقّت.
String formatRecordingElapsed(Duration elapsed) {
  final ms = elapsed.inMilliseconds < 0 ? 0 : elapsed.inMilliseconds;
  final totalSec = ms ~/ 1000;
  final h = totalSec ~/ 3600;
  final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
  final s = (totalSec % 60).toString().padLeft(2, '0');
  final tenths = (ms % 1000) ~/ 100;
  return h > 0 ? '$h:$m:$s.$tenths' : '$m:$s.$tenths';
}

const Set<String> _audioExtensions = <String>{
  'm4a',
  'aac',
  'mp3',
  'wav',
  'ogg',
  'oga',
  'opus',
  'flac',
  'amr',
  '3gp',
};

/// اسم تسجيل نظيف يصلح اسم ملف: بلا فواصل مسارات أو رموز ممنوعة
/// أو امتداد صوتي مكرر لو كتبه المستخدم بنفسه. يرجع فارغًا إن لم
/// يبقَ اسم حقيقي، حتى تمنع الواجهة الحفظ بدل اختراع اسم.
String cleanRecordingName(String raw) {
  var t = raw.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ');
  t = t.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  // نقاط/مسافات أخيرة تكسر أسماء الملفات على بعض الأنظمة.
  t = t.replaceAll(RegExp(r'[.\s]+$'), '');
  final dot = t.lastIndexOf('.');
  if (dot > 0 &&
      _audioExtensions.contains(t.substring(dot + 1).toLowerCase())) {
    t = t.substring(0, dot).trim();
  }
  if (t.length > 80) t = t.substring(0, 80).trim();
  return t;
}

/// المدة المتوقعة بعد تحرير: قص الأطراف يبقي المحدد، وحذف المحدد
/// يبقي ما حوله.
double expectedEditedDurationSec({
  required String mode,
  required double total,
  required double start,
  required double end,
}) {
  final selected = (end - start).clamp(0.0, total).toDouble();
  return mode == 'cut' ? (total - selected) : selected;
}

/// هل مدة الملف الناتج تطابق المتوقع بهامش إطارات AAC والتقريب؟
/// ناتج بلا مدة أو بمدة بعيدة جدًا ملف تالف لا يُحفظ ولا يُعرض
/// كأنه نجاح. السماح 10% بسقف 5 ثوانٍ (AUD-20): بلا سقف كان
/// ناتج ساعة يمر ناقصًا 6 دقائق، وهامش الإطارات والتقريب لا
/// يكبر مع طول الملف أصلًا.
bool editedDurationPlausible({
  required double expectedSec,
  required double? actualSec,
}) {
  if (actualSec == null || !actualSec.isFinite || actualSec <= 0) {
    return false;
  }
  if (!expectedSec.isFinite || expectedSec <= 0) return false;
  final tolerance = math.min(5.0, math.max(0.75, expectedSec * 0.1));
  return (actualSec - expectedSec).abs() <= tolerance;
}

/// إعادة موضعة علامات التسجيل بعد تحرير حتى لا تشير لمواضع من
/// الملف القديم: قص الأطراف يزحزحها ببداية المحدد ويحذف الخارج،
/// وحذف المحدد يحذف ما داخله ويزحزح ما بعده بطول المحذوف.
List<int> remapBookmarksAfterEdit({
  required List<int> bookmarks,
  required String mode,
  required double start,
  required double end,
}) {
  final out = <int>[];
  for (final b in bookmarks) {
    final double? mapped;
    if (mode == 'cut') {
      if (b >= start && b < end) {
        mapped = null;
      } else if (b >= end) {
        mapped = b - (end - start);
      } else {
        mapped = b.toDouble();
      }
    } else {
      mapped = (b >= start && b <= end) ? b - start : null;
    }
    if (mapped == null) continue;
    final sec = mapped.round();
    if (sec >= 0 && !out.contains(sec)) out.add(sec);
  }
  out.sort();
  return out;
}

/// اسم ملف تسجيل جديد: «تسجيل_التاريخ_الوقت» بدقة ثانية، ولاحقة
/// «_2»/«_3»… عند تصادمه مع اسم موجود فعلًا (AUD-22) — تسجيلان
/// في الثانية نفسها كانا يتشاركان المسار فيكتب الثاني فوق الأول
/// أو يلتبس عنواناهما وفصولهما. بلا تصادم يبقى الاسم المألوف كما
/// هو. البادئة ثابتة عمدًا (مفاتيح الفصول مشتقة من اسم الملف)
/// فلا تتبع لغة الواجهة. [taken] أسماء بلا امتداد.
String uniqueRecordingLabel(DateTime now, Set<String> taken) {
  String two(int v) => v.toString().padLeft(2, '0');
  final base =
      'تسجيل_${now.year}-${two(now.month)}-${two(now.day)}_'
      '${two(now.hour)}-${two(now.minute)}-${two(now.second)}';
  if (!taken.contains(base)) return base;
  var n = 2;
  while (taken.contains('${base}_$n')) {
    n++;
  }
  return '${base}_$n';
}

/// نتيجة حفظ تسجيل كما يرجع بها الأصلي من `stopRecord`:
/// مسار في Music عند نجاح التصدير، والمسار الخاص داخل التطبيق
/// (`voice_recordings`) عند فشل التصدير مع بقاء التسجيل سليمًا،
/// وفارغ عند فشل الحفظ نفسه.
enum RecordingSaveOutcome { exportedToMusic, keptInApp, failed }

/// تمييز نتيجة الحفظ من المسار المرجع (AUD-22): الواجهة كانت
/// تعلن «تم الحفظ في Music» لأي مسار غير فارغ، ففشل التصدير
/// وبقاء التسجيل داخل التطبيق كان يظهر نجاحًا كاذبًا.
RecordingSaveOutcome recordingSaveOutcome(String savedPath) {
  final path = savedPath.trim();
  if (path.isEmpty) return RecordingSaveOutcome.failed;
  if (path.contains('/voice_recordings/')) {
    return RecordingSaveOutcome.keptInApp;
  }
  return RecordingSaveOutcome.exportedToMusic;
}

/// حجم ملف مقروء لملخص تسجيلاتي وتفاصيل التسجيل.
String formatRecordingBytes(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).toStringAsFixed(0)} KB';
}
