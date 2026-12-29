import 'dart:math' as math;

/// منطق نقي لاستوديو تحرير الفيديو: تطبيع نطاق القص، تنسيق الوقت،
/// أسماء ملفات التصدير، وتقدم التصدير. مفصول عن الواجهة حتى يُختبر
/// مباشرة بلا مشغّل فيديو ولا قناة native.
abstract final class VideoStudioLogic {
  /// أقصر مدة قص مسموحة بالثواني لفيديو طويل بما يكفي.
  static const double minTrimSeconds = 1.0;

  /// الحد الأدنى الفعلي: فيديو أقصر من ثانية يُقص كله، لا يُرفض.
  static double effectiveMinTrim(double totalSeconds) {
    if (!totalSeconds.isFinite || totalSeconds <= 0) return 0;
    return math.min(minTrimSeconds, totalSeconds);
  }

  /// يطبّع نطاق قص داخل [0, total] مع ضمان حد أدنى للمدة.
  /// قيم غير منتهية (NaN/لانهاية) أو مدة كلية غير صالحة تعود لنطاق آمن
  /// بدل أن تنهار المقابض أو يصل للـ native نطاق مستحيل.
  static ({double start, double end}) normalizeTrim({
    required double start,
    required double end,
    required double total,
  }) {
    if (!total.isFinite || total <= 0) return (start: 0, end: 0);
    final minLen = effectiveMinTrim(total);
    var s = start.isFinite ? start.clamp(0.0, total) : 0.0;
    var e = end.isFinite ? end.clamp(0.0, total) : total;
    if (e - s < minLen) {
      // وسّع النهاية أولًا، فإن اصطدمت بآخر الفيديو حرّك البداية للخلف.
      e = math.min(total, s + minLen);
      s = math.max(0.0, e - minLen);
    }
    return (start: s, end: e);
  }

  /// سحب مقبض البداية بمقدار [deltaSeconds] (موجب = للأمام).
  /// لا ينهار أبدًا حتى لو كان الفيديو أقصر من الحد الأدنى المعتاد:
  /// clamp بحدّين مقلوبين كان يرمي ArgumentError في المقابض القديمة.
  static ({double start, double end}) dragTrimStart({
    required double start,
    required double end,
    required double total,
    required double deltaSeconds,
  }) {
    final base = normalizeTrim(start: start, end: end, total: total);
    if (!deltaSeconds.isFinite || total <= 0) return base;
    final maxStart = math.max(0.0, base.end - effectiveMinTrim(total));
    final next = (base.start + deltaSeconds).clamp(0.0, maxStart);
    return (start: next, end: base.end);
  }

  /// سحب مقبض النهاية بمقدار [deltaSeconds] (موجب = للأمام).
  static ({double start, double end}) dragTrimEnd({
    required double start,
    required double end,
    required double total,
    required double deltaSeconds,
  }) {
    final base = normalizeTrim(start: start, end: end, total: total);
    if (!deltaSeconds.isFinite || total <= 0) return base;
    final minEnd = math.min(total, base.start + effectiveMinTrim(total));
    final next = (base.end + deltaSeconds).clamp(minEnd, total);
    return (start: base.start, end: next);
  }

  /// هل النطاق قابل للتصدير فعلًا؟ (مدة موجبة لا تقل عن الحد الأدنى)
  static bool isExportableTrim({
    required double start,
    required double end,
    required double total,
  }) {
    if (!total.isFinite || total <= 0) return false;
    if (!start.isFinite || !end.isFinite) return false;
    if (start < 0 || end > total + 0.001) return false;
    return end - start >= effectiveMinTrim(total) - 0.001;
  }

  /// تنسيق ساعة فيديو: mm:ss، و h:mm:ss بعد الساعة.
  /// السالب وغير المنتهي يعرض 00:00 بدل نص مشوّه.
  static String formatClock(double seconds) {
    if (!seconds.isFinite || seconds <= 0) return '00:00';
    final total = seconds.floor();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  /// اسم ملف تصدير مقروء وثابت: Thalab_Clip_20261213_064700.mp4
  /// عند التصادم مع اسم موجود يُضاف لاحق _2، _3... بدل الكتابة فوقه.
  static String exportFileName({
    required String prefix,
    required String extension,
    required DateTime at,
    Set<String> taken = const {},
  }) {
    final safePrefix = prefix.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final safeExt = extension.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp =
        '${at.year.toString().padLeft(4, '0')}${two(at.month)}'
        '${two(at.day)}_${two(at.hour)}${two(at.minute)}${two(at.second)}';
    final base = '${safePrefix}_$stamp';
    var candidate = safeExt.isEmpty ? base : '$base.$safeExt';
    var n = 2;
    while (taken.contains(candidate)) {
      candidate = safeExt.isEmpty ? '${base}_$n' : '${base}_$n.$safeExt';
      n++;
    }
    return candidate;
  }

  /// تقدم تصدير أحادي الاتجاه: نسبة native (0..100) تُقصّ إلى 0..1
  /// ولا تتراجع أبدًا عن أعلى قيمة وصلتها، حتى لا يقفز الشريط للخلف
  /// عند تقارير متذبذبة من Media3.
  static double monotonicProgress(double previous, num rawPercent) {
    final prev = previous.isFinite ? previous.clamp(0.0, 1.0) : 0.0;
    if (!rawPercent.isFinite) return prev;
    final next = (rawPercent.toDouble() / 100.0).clamp(0.0, 1.0);
    return math.max(prev, next);
  }

  /// هامش أمان يبقى حرًا بعد التصدير حتى لا يمتلئ القرص تمامًا
  /// أثناء الكتابة فيموت التصدير (وربما غيره) في آخر لحظة.
  static const int exportSpaceReserveBytes = 16 * 1024 * 1024;

  /// مهلة تصدير متناسبة مع مدة المقطع (GAL-14): Transformer معلّق
  /// لا يترك طبقة «جاري المعالجة» للأبد. الفيديو إعادة ترميز قد تكون
  /// أبطأ من الزمن الحقيقي على هاتف ضعيف، فالمهلة سخية (قاعدة +
  /// 3× المدة) لكن بسقف نصف ساعة؛ الصوت وحده أسرع فمهلته أقصر.
  /// مدة غير صالحة تعود للحد الأدنى لا لصفر أو لانهاية.
  static Duration exportTimeout({
    required double clipSeconds,
    required bool audioOnly,
  }) {
    final clip = (clipSeconds.isFinite && clipSeconds > 0) ? clipSeconds : 0.0;
    final seconds = audioOnly
        ? (45 + clip).clamp(60.0, 900.0)
        : (90 + 3 * clip).clamp(90.0, 1800.0);
    return Duration(seconds: seconds.round());
  }

  /// تقدير بايتات ناتج التصدير شاملًا هامش الأمان (GAL-14)، ليُفحص
  /// ضد المساحة الحرة قبل البدء بدل موت متأخر على قرص ممتلئ.
  /// الفيديو: حصة المقطع من حجم المصدر × 1.5 (إعادة الترميز بمعدل
  /// بت افتراضي قد تكبر عن الحصة النسبية)، وحجم مصدر مجهول يُقدَّر
  /// من المدة بمعدل سخي لا بصفر يمرّر أي قرص. الصوت وحده: مدة ×
  /// 256kbps × 1.5.
  static int requiredExportBytes({
    required int sourceBytes,
    required double clipSeconds,
    required double totalSeconds,
    required bool audioOnly,
  }) {
    final clip = (clipSeconds.isFinite && clipSeconds > 0) ? clipSeconds : 0.0;
    final double estimate;
    if (audioOnly) {
      estimate = clip * 32 * 1024 * 1.5;
    } else if (sourceBytes > 0) {
      final share = (totalSeconds.isFinite && totalSeconds > 0)
          ? (clip / totalSeconds).clamp(0.0, 1.0)
          : 1.0;
      estimate = sourceBytes * share * 1.5;
    } else {
      // ~10Mbps تقديرًا سخيًا لفيديو مجهول الحجم.
      estimate = clip * 1.25 * 1024 * 1024 * 1.5;
    }
    final floored = math.max(estimate, 1024 * 1024.0);
    return floored.ceil() + exportSpaceReserveBytes;
  }

  /// هل المساحة الحرة تكفي للمطلوب؟ مساحة مجهولة (سالبة) لا تمنع
  /// التصدير: فشل قراءة المساحة ليس دليل امتلاء.
  static bool hasEnoughSpace({
    required int availableBytes,
    required int requiredBytes,
  }) {
    if (availableBytes < 0) return true;
    return availableBytes >= requiredBytes;
  }

  /// مستطيل قص مقيّس (0..1) متمركز بنسبة عرض/ارتفاع مقيّسة [normRatio].
  /// نسبة غير صالحة تعيد الإطار الكامل.
  static ({double left, double top, double right, double bottom})
  centeredCropRect(double? normRatio) {
    if (normRatio == null || !normRatio.isFinite || normRatio <= 0) {
      return (left: 0, top: 0, right: 1, bottom: 1);
    }
    final double w;
    final double h;
    if (normRatio >= 1) {
      w = 1;
      h = 1 / normRatio;
    } else {
      h = 1;
      w = normRatio;
    }
    return (
      left: (1 - w) / 2,
      top: (1 - h) / 2,
      right: (1 + w) / 2,
      bottom: (1 + h) / 2,
    );
  }

  /// هل مستطيل القص هو الإطار الكامل عمليًا؟
  static bool isFullCrop({
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) => left <= 0.001 && top <= 0.001 && right >= 0.999 && bottom >= 0.999;

  /// اسم ملف غير متصادم: عند وجود الاسم يُضاف _2، _3... قبل الامتداد
  /// بدل الكتابة فوق ملف قائم في ألبوم الوجهة.
  static String uniqueFileName(String name, Set<String> taken) {
    if (!taken.contains(name)) return name;
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    var n = 2;
    var candidate = '${base}_$n$ext';
    while (taken.contains(candidate)) {
      n++;
      candidate = '${base}_$n$ext';
    }
    return candidate;
  }

  /// اسم ألبوم جديد آمن أو null إن كان مرفوضًا: فواصل مسارات أو
  /// «.»/«..» أو اسم يبدأ بنقطة (مخفي/اجتياز) تُرفض صراحة بدل
  /// تحويلها صامتًا لمجلد آخر غير ما قصده المستخدم.
  static String? sanitizeAlbumName(String raw) {
    final name = raw.trim();
    if (name.isEmpty) return null;
    if (name.contains('/') || name.contains('\\')) return null;
    if (name == '.' || name == '..' || name.startsWith('.')) return null;
    final safe = name.replaceAll(RegExp(r'[:*?"<>|]'), '_').trim();
    if (safe.isEmpty || safe == '.' || safe == '..') return null;
    return safe;
  }

  /// يطبّع مجلد وجهة نسبيًا: يزيل الشرطات الطرفية ومقاطع «.»/«..»،
  /// ويبدّل جذر Pictures/Movies بما يناسب نوع الوسائط (فيديو لا
  /// يذهب لمجلد صور والعكس)، ويبقي جذورًا أخرى (DCIM مثلًا) كما هي
  /// حتى لا ننشئ ألبومًا مختلفًا عن المقصود.
  static String normalizeAlbumDir(String dir, {required bool isVideo}) {
    final parts = dir
        .split('/')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e != '.' && e != '..')
        .toList();
    if (parts.isEmpty) return isVideo ? 'Movies' : 'Pictures';
    final root = parts.first.toLowerCase();
    if (root == 'pictures' || root == 'movies') {
      parts[0] = isVideo ? 'Movies' : 'Pictures';
    }
    return parts.join('/');
  }
}
