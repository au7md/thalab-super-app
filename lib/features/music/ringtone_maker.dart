import 'dart:convert';

/// «صانع النغمات» (Mu3): قصّ مقطع من قاصّ الصوت القائم وتعيينه
/// نغمة رنين/منبّه/إشعار من داخل التطبيق بدل التنقل في إعدادات
/// النظام.
///
/// صدق القدرة: التعيين الفعلي يتم عبر قناة Kotlin حقيقية
/// (MediaStore بعلم IS_RINGTONE/IS_ALARM/IS_NOTIFICATION +
/// RingtoneManager.setActualDefaultRingtoneUri) ويحتاج إذن تعديل
/// إعدادات النظام (WRITE_SETTINGS) الذي يمنحه المستخدم من شاشة
/// نظام خاصة. إن لم يُمنح الإذن أو رفض النظام، يُحفظ الملف في
/// مجلد النغمات/المنبهات/الإشعارات كبديل صريح ويُقال ذلك —
/// لا ادّعاء تعيين لم يحدث. تجربة جهاز إلزامية (تختلف الشركات).
///
/// قرار النسخة الاحتياطية: سجل النغمات المصنوعة
/// ([ringtoneHistoryPrefsKey]) يدخل النسخة عمدًا — أسماء ونوع
/// ونطاق قصّ اختارها المستخدم، بلا ملفات وبلا مسارات جهاز وبلا
/// معرّفات MediaStore. الملفات نفسها لا تدخل (تعيش في مجلدات
/// النظام العامة). مختبَر في backup_prefs_test.
const String ringtoneHistoryPrefsKey = 'audio_ringtone_history_v1';

const int ringtoneHistoryCap = 50;
const int ringtoneNameMaxLength = 60;

/// حدود التحديد الصادقة: أقصر من ثانية لا يصلح نغمة، وأطول من
/// 40 ثانية يتجاوز ما تقبله أنظمة الرنين عادةً فلا نوهم المستخدم
/// أن مقطعًا كاملًا سيعمل كنغمة.
const double ringtoneMinSelectionSec = 1.0;
const double ringtoneMaxSelectionSec = 40.0;

/// نوع النغمة. الرموز المخزّنة ثابتة، وهي نفسها ما تفهمه قناة
/// Kotlin (ringtone/alarm/notification).
enum RingtoneKind {
  ringtone('ringtone'),
  alarm('alarm'),
  notification('notification');

  final String code;
  const RingtoneKind(this.code);

  static RingtoneKind? fromCode(Object? raw) {
    for (final k in values) {
      if (k.code == raw) return k;
    }
    return null;
  }
}

/// نتيجة صنع نغمة كما أبلغتها قناة النظام فعلًا.
enum RingtoneOutcome {
  /// عُيّنت افتراضية فعلًا عبر RingtoneManager.
  setAsDefault('set'),

  /// حُفظت في مجلد النوع العام فقط (بلا إذن تعديل إعدادات أو
  /// رفض نظام) — بديل صريح لا تعيين مدّعى.
  savedOnly('saved');

  final String code;
  const RingtoneOutcome(this.code);

  static RingtoneOutcome? fromCode(Object? raw) {
    for (final o in values) {
      if (o.code == raw) return o;
    }
    return null;
  }
}

enum RingtoneProblem {
  none,
  invalidTotal,
  invalidRange,
  selectionTooShort,
  selectionTooLong,
}

/// التحقق الكامل قبل أي قصّ أو تعيين. التحديد الكامل لملف قصير
/// (≤ الحد الأقصى) صالح هنا بخلاف قاصّ التحرير: نغمة من ملف
/// قصير كله طلب مشروع.
RingtoneProblem validateRingtoneSelection({
  required double total,
  required double start,
  required double end,
}) {
  if (!total.isFinite || total <= 0) return RingtoneProblem.invalidTotal;
  if (!start.isFinite ||
      !end.isFinite ||
      start < 0 ||
      end > total ||
      end <= start) {
    return RingtoneProblem.invalidRange;
  }
  final selected = end - start;
  if (selected < ringtoneMinSelectionSec) {
    return RingtoneProblem.selectionTooShort;
  }
  if (selected > ringtoneMaxSelectionSec) {
    return RingtoneProblem.selectionTooLong;
  }
  return RingtoneProblem.none;
}

/// تقييد بداية التحديد مع الحفاظ على طول لا يتجاوز الحد الأقصى
/// ولا يقل عن الأدنى قدر الإمكان داخل الملف.
double clampRingtoneStart(
  double value, {
  required double total,
  required double end,
}) {
  if (!total.isFinite || total <= 0) return 0;
  final hi = (end - ringtoneMinSelectionSec).clamp(0.0, total).toDouble();
  final lo = (end - ringtoneMaxSelectionSec).clamp(0.0, hi).toDouble();
  if (!value.isFinite) return lo;
  return value.clamp(lo, hi).toDouble();
}

double clampRingtoneEnd(
  double value, {
  required double total,
  required double start,
}) {
  if (!total.isFinite || total <= 0) return 0;
  final lo = (start + ringtoneMinSelectionSec).clamp(0.0, total).toDouble();
  final hi = (start + ringtoneMaxSelectionSec).clamp(lo, total).toDouble();
  if (!value.isFinite) return hi;
  return value.clamp(lo, hi).toDouble();
}

/// هل التحديد هو الملف كله (بهامش تقريب)؟ عندها لا قصّ أصلًا
/// ويُنسخ الأصل كما هو بامتداده الحقيقي.
bool isWholeFileSelection({
  required double total,
  required double start,
  required double end,
}) {
  if (!total.isFinite || !start.isFinite || !end.isFinite) return false;
  return start <= 0.05 && end >= total - 0.05;
}

/// سجل نغمة صُنعت: بيانات وصفية فقط بلا مسار ولا معرّف جهاز.
class RingtoneRecord {
  final String name;
  final String sourceTitle;
  final RingtoneKind kind;
  final double startSeconds;
  final double endSeconds;
  final RingtoneOutcome outcome;
  final int createdAtMs;

  const RingtoneRecord({
    required this.name,
    required this.sourceTitle,
    required this.kind,
    required this.startSeconds,
    required this.endSeconds,
    required this.outcome,
    this.createdAtMs = 0,
  });

  double get lengthSeconds => endSeconds - startSeconds;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'n': name,
        'src': sourceTitle,
        'k': kind.code,
        's': startSeconds,
        'e': endSeconds,
        'o': outcome.code,
        if (createdAtMs > 0) 'c': createdAtMs,
      };

  static RingtoneRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['n'];
    final kind = RingtoneKind.fromCode(raw['k']);
    final outcome = RingtoneOutcome.fromCode(raw['o']);
    final s = raw['s'];
    final e = raw['e'];
    if (name is! String || name.trim().isEmpty) return null;
    if (kind == null || outcome == null) return null;
    if (s is! num || e is! num) return null;
    final start = s.toDouble();
    final end = e.toDouble();
    if (!start.isFinite || !end.isFinite || start < 0 || end <= start) {
      return null;
    }
    final src = raw['src'];
    final created = raw['c'];
    return RingtoneRecord(
      name: name.trim().length > ringtoneNameMaxLength
          ? name.trim().substring(0, ringtoneNameMaxLength).trimRight()
          : name.trim(),
      sourceTitle: src is String ? src.trim() : '',
      kind: kind,
      startSeconds: start,
      endSeconds: end,
      outcome: outcome,
      createdAtMs: created is num && created > 0 ? created.toInt() : 0,
    );
  }
}

/// فكّ سجل النغمات بتسامح كامل مع سقف.
List<RingtoneRecord> decodeRingtoneHistory(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const <RingtoneRecord>[];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const <RingtoneRecord>[];
  }
  if (decoded is! List) return const <RingtoneRecord>[];
  final out = <RingtoneRecord>[];
  for (final item in decoded) {
    if (out.length >= ringtoneHistoryCap) break;
    final record = RingtoneRecord.fromJson(item);
    if (record != null) out.add(record);
  }
  return out;
}

String encodeRingtoneHistory(List<RingtoneRecord> records) =>
    jsonEncode(<Map<String, dynamic>>[for (final r in records) r.toJson()]);

/// إضافة سجل جديد أولًا (الأحدث أولًا) مع قصّ السقف من الأقدم:
/// السجل تاريخ، وفقد أقدمه عند السقف معلن بالتصميم لا صامت
/// لبيانات لا تُعوَّض.
List<RingtoneRecord> addRingtoneRecord(
  List<RingtoneRecord> records,
  RingtoneRecord record,
) {
  final next = <RingtoneRecord>[record, ...records];
  return next.length > ringtoneHistoryCap
      ? next.sublist(0, ringtoneHistoryCap)
      : next;
}
