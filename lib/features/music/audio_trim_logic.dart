/// منطق نقي لاستوديو قص الصوت: تحقق من النطاق، مقاطع الدمج بعد الحذف،
/// تسمية التصدير، واختيار مقبض السحب. بلا واجهة ولا قنوات نظام،
/// حتى يُختبَر مباشرة ويبقى سلوك الشاشة صادقًا في الحالات الحدّية.
library;

import 'dart:math' as math;

/// أقصر تحديد مسموح به (ثوانٍ): أقصر من ذلك لا ينتج ملفًا مفيدًا،
/// وبعض المرمّزات ترفض مقطعًا بلا عيّنات كاملة.
const double trimMinSelectionSec = 0.2;

/// أقصر بقية مسموحة بعد حذف المحدد (ثوانٍ): حذف يترك أقل من ذلك
/// عمليًا حذف للملف كله متنكّر في صورة تحرير.
const double trimMinRemainderSec = 0.3;

/// هامش اعتبار التحديد «الملف كله» (ثوانٍ) لامتصاص فروق التقريب
/// بين مدة المشغّل ومواضع المقابض.
const double trimWholeFileEpsilonSec = 0.05;

/// سقف لقطات التراجع: كل تحرير ينتج نسخة كاملة مؤقتة، فبلا سقف
/// جلسة تحرير طويلة تملأ التخزين المؤقت بنسخ لا يحتاجها أحد.
const int trimUndoMaxSnapshots = 10;

/// يدفع لقطة تراجع فوق [stack] ويطرد الأقدم فوق [max]، معيدًا
/// المكدس الجديد والمطرود لتنظيف ملفاته المؤقتة. سقف غير صالح
/// يُعامل كواحد حتى لا يفرغ التراجع كله بصمت.
({List<T> stack, List<T> evicted}) pushTrimUndo<T>(
  List<T> stack,
  T item, {
  int max = trimUndoMaxSnapshots,
}) {
  final cap = max < 1 ? 1 : max;
  final next = <T>[...stack, item];
  final overflow = next.length - cap;
  if (overflow <= 0) return (stack: next, evicted: <T>[]);
  return (stack: next.sublist(overflow), evicted: next.sublist(0, overflow));
}

/// المؤقتات التي لم تعد مرجعية (لا هي العاملة ولا في لقطة تراجع
/// ولا الأصل) فتُحذف فورًا بدل انتظار إغلاق الشاشة.
List<String> trimTempFilesToDelete({
  required Iterable<String> tempFiles,
  required Set<String> keepPaths,
}) => tempFiles.where((f) => !keepPaths.contains(f)).toList();

enum TrimMode { keep, cut }

enum TrimProblem {
  none,

  /// مدة كلية غير صالحة (صفر/سالبة/غير منتهية).
  invalidTotal,

  /// بداية/نهاية خارج الملف أو نهاية قبل البداية أو قيم غير منتهية.
  invalidRange,

  /// التحديد أقصر من [trimMinSelectionSec].
  selectionTooShort,

  /// قص الأطراف والتحديد يغطي الملف كله: لا شيء يُقص.
  keepWholeFile,

  /// حذف المحدد يترك أقل من [trimMinRemainderSec].
  remainderTooShort,
}

bool _finite(double v) => v.isFinite;

/// مدة المشغّل بالمللي ثانية إلى ثوانٍ، أو null إن كانت مجهولة.
/// لا نخترع مدة افتراضية: ملف بلا مدة معروفة لا يمكن قصّه بصدق،
/// والواجهة تعرض خطأً صريحًا بدل مقابض على خط زمني وهمي.
double? trimTotalFromMs(int? ms) {
  if (ms == null || ms <= 0) return null;
  return ms / 1000.0;
}

/// يقيّد بداية التحديد داخل [0, end - minSelection]، مع تحمّل
/// ملف أقصر من الحد الأدنى (عندها البداية صفر حتمًا).
double clampTrimStart(
  double value, {
  required double total,
  required double end,
}) {
  if (!_finite(total) || total <= 0) return 0;
  final hi = (end - trimMinSelectionSec).clamp(0.0, total).toDouble();
  if (!_finite(value)) return 0;
  return value.clamp(0.0, hi).toDouble();
}

/// يقيّد نهاية التحديد داخل [start + minSelection, total]، مع تحمّل
/// ملف أقصر من الحد الأدنى (عندها النهاية هي آخر الملف).
double clampTrimEnd(
  double value, {
  required double total,
  required double start,
}) {
  if (!_finite(total) || total <= 0) return 0;
  final lo = (start + trimMinSelectionSec).clamp(0.0, total).toDouble();
  if (!_finite(value)) return total;
  return value.clamp(lo, total).toDouble();
}

/// هل التحديد جزئي فعلًا (يترك شيئًا خارجًا بهامش التقريب)؟
bool isPartialSelection({
  required double total,
  required double start,
  required double end,
}) {
  if (!_finite(total) || !_finite(start) || !_finite(end)) return false;
  return start > trimWholeFileEpsilonSec ||
      end < total - trimWholeFileEpsilonSec;
}

/// التحقق الكامل قبل أي تحرير أو حفظ بالتحديد.
TrimProblem validateTrim({
  required double total,
  required double start,
  required double end,
  required TrimMode mode,
}) {
  if (!_finite(total) || total <= 0) return TrimProblem.invalidTotal;
  if (!_finite(start) ||
      !_finite(end) ||
      start < 0 ||
      end > total ||
      end <= start) {
    return TrimProblem.invalidRange;
  }
  final selected = end - start;
  if (selected < trimMinSelectionSec) return TrimProblem.selectionTooShort;
  switch (mode) {
    case TrimMode.keep:
      if (!isPartialSelection(total: total, start: start, end: end)) {
        return TrimProblem.keepWholeFile;
      }
      return TrimProblem.none;
    case TrimMode.cut:
      if (total - selected < trimMinRemainderSec) {
        return TrimProblem.remainderTooShort;
      }
      return TrimProblem.none;
  }
}

/// مقاطع البقية بعد حذف [start, end] بترتيب الدمج الصحيح:
/// ما قبل التحديد أولًا ثم ما بعده، بلا مقاطع فارغة وبلا تداخل.

/// أي مقبض يمسكه السحب عند [x]؟ الأقرب ضمن [threshold]، وعند
/// تقارب المقبضين (تحديد ضيّق) يحسم جانب اللمس من منتصفهما حتى
/// لا يعلق المستخدم في مقبض واحد. null يعني سحب للتنقّل (seek).
String? nearestTrimHandle({
  required double x,
  required double startX,
  required double endX,
  double threshold = 30,
}) {
  final ds = (x - startX).abs();
  final de = (x - endX).abs();
  final nearStart = ds <= threshold;
  final nearEnd = de <= threshold;
  if (nearStart && nearEnd) {
    if (ds == de) return x <= (startX + endX) / 2 ? 'start' : 'end';
    return ds < de ? 'start' : 'end';
  }
  if (nearStart) return 'start';
  if (nearEnd) return 'end';
  return null;
}

/// ختم نطاق لاسم الملف المصدَّر: `00-05_01-12` (وساعة عند الحاجة)،
/// حتى لا تتصادم قصّات مختلفة من الملف نفسه في اسم واحد.
String trimRangeStamp(double startSec, double endSec) {
  String stamp(double s) {
    final t = s.isFinite && s > 0 ? s.floor() : 0;
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final sec = t % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = sec.toString().padLeft(2, '0');
    return h > 0 ? '$h-$mm-$ss' : '$mm-$ss';
  }

  return '${stamp(startSec)}_${stamp(endSec)}';
}

const Set<String> _knownAudioExtensions = <String>{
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

/// امتداد مسار (حروف صغيرة، بلا نقطة) أو فارغ إن لم يوجد.
String audioExtensionOf(String path) {
  final name = path.split('/').last.split('\\').last;
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

/// امتداد التصدير الصادق: ناتج التحرير دائمًا M4A، أما حفظ الأصل
/// كما هو فيحتفظ بامتداده الحقيقي — تسمية MP3 باسم ‎.m4a‎ تكذب
/// على المشغّلات وعلى المستخدم. امتداد مجهول يعود إلى m4a لأن
/// قناة النظام لا تعرف نوعه أصلًا.
String exportExtension({required String sourcePath, required bool edited}) {
  if (edited) return 'm4a';
  final ext = audioExtensionOf(sourcePath);
  return _knownAudioExtensions.contains(ext) ? ext : 'm4a';
}

/// عنوان التصدير الكامل مع الامتداد. [rangeStart]/[rangeEnd] تُمرَّر
/// فقط عند قصّ فعلي في هذه الحفظة، حتى لا يحمل الاسم نطاقًا لا
/// يطابق محتوى الملف.
String exportTitle({
  required String base,
  required String suffix,
  required String extension,
  double? rangeStart,
  double? rangeEnd,
}) {
  final cleanBase = base.trim().isEmpty ? 'تسجيل' : base.trim();
  final range = (rangeStart != null && rangeEnd != null)
      ? ' ${trimRangeStamp(rangeStart, rangeEnd)}'
      : '';
  return '$cleanBase - $suffix$range.$extension';
}

/// هامش أفقي داخل بطاقة الموجة حتى تظهر المقابض كاملة عند
/// التحديد الكامل بدل قصّها عند زوايا البطاقة.
const double trimWaveInset = 18;

/// زمن إلى إحداثي داخل بطاقة موجة بعرض [width] مع الهامش الداخلي.
double trimWaveX(
  double seconds, {
  required double total,
  required double width,
}) {
  if (!seconds.isFinite ||
      !total.isFinite ||
      total <= 0 ||
      width <= trimWaveInset * 2) {
    return trimWaveInset;
  }
  final f = (seconds / total).clamp(0.0, 1.0).toDouble();
  return trimWaveInset + f * (width - trimWaveInset * 2);
}

/// إحداثي لمس إلى زمن، عكس [trimWaveX] تمامًا حتى لا ينفصل
/// موضع الإصبع عن المقبض المرسوم.
double trimWaveSeconds(
  double x, {
  required double total,
  required double width,
}) {
  if (!x.isFinite ||
      !total.isFinite ||
      total <= 0 ||
      width <= trimWaveInset * 2) {
    return 0;
  }
  final f = ((x - trimWaveInset) / (width - trimWaveInset * 2))
      .clamp(0.0, 1.0)
      .toDouble();
  return f * total;
}

/// قاع مقياس الموجة بالديسيبل تحت السعة الكاملة (dBFS): ما دونه
/// صمت عملي في عمود القاص، وأعلاه ‎0dBFS‎ قمة البطاقة.
const double trimWaveFloorDb = -60;

/// سعة خام (0..1 من السعة الكاملة) إلى ارتفاع عمود (0..1) بمقياس
/// ديسيبل ثابت لا يعتمد على ذروة الملف: ملف خافت ذروته ‎-40dBFS‎
/// يبقى ثلث الارتفاع ولا يُرفع لكامله كما كان التطبيع للذروة يفعل
/// فيخفي خفوته (AUD-27). الصمت صفر حقيقي، والرسّام له حدّه الأدنى
/// البصري فلا حاجة لأرضية وهمية في البيانات.
double trimWaveHeight(double amplitude) {
  if (amplitude.isNaN || amplitude <= 0) return 0;
  if (amplitude >= 1) return 1;
  final db = 20 * math.log(amplitude) / math.ln10;
  return ((db - trimWaveFloorDb) / -trimWaveFloorDb).clamp(0.0, 1.0).toDouble();
}
