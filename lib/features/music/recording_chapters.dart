import 'dart:convert';

import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// فصول التسجيل (العلامات المرجعية): منطق نقي بلا واجهة ولا تخزين،
/// حتى يُختبر وحده ويُستخدم من المسجل وقاصّ الصوت معًا.
///
/// الفصل = ثانية بداية مقطع داخل التسجيل (عدد صحيح ≥ 0). القائمة
/// الصالحة دائمًا مرتبة تصاعديًا بلا تكرار. التخزين الحالي في
/// SharedPreferences بمفتاح `audio_bookmarks` على صورة
/// `{اسم الملف بلا امتداد: [ثوانٍ]}` — نفس الصيغة القديمة، فلا ترحيل.
const int kMaxRecordingChapters = 200;

/// ينظّف أي قائمة خام (من التخزين أو الواجهة) إلى قائمة فصول صالحة:
/// أعداد فقط، بلا سالب، مرتبة، بلا تكرار، وبسقف [kMaxRecordingChapters]
/// (الأبكر يبقى). القيم غير العددية تُتخطى بدل إفساد القائمة كلها.
List<int> normalizeChapters(Iterable<Object?> raw) {
  final seen = <int>{};
  for (final e in raw) {
    if (e is! num || !e.isFinite) continue;
    final sec = e.toInt();
    if (sec < 0) continue;
    seen.add(sec);
  }
  final list = seen.toList()..sort();
  return list.length <= kMaxRecordingChapters
      ? list
      : list.sublist(0, kMaxRecordingChapters);
}

/// يضيف فصلًا عند [second]. يرجع القائمة كما هي (منظّفة) إن كان الفصل
/// موجودًا أصلًا أو سالبًا أو بلغت القائمة السقف — المقارنة بالطول أو
/// الاحتواء تخبر المستدعي هل أُضيف فعلًا.
List<int> addChapter(List<int> chapters, int second) {
  final base = normalizeChapters(chapters);
  if (second < 0 || base.contains(second)) return base;
  if (base.length >= kMaxRecordingChapters) return base;
  return normalizeChapters(<int>[...base, second]);
}

/// يحذف فصلًا إن وُجد، ويرجع قائمة منظّفة في كل الأحوال.
List<int> removeChapter(List<int> chapters, int second) {
  return normalizeChapters(chapters.where((s) => s != second));
}

/// رقم الفصل الحالي عند موضع [positionSec] (آخر فصل بدأ قبل الموضع أو
/// عنده)، أو ‎-1 إن كان الموضع قبل أول فصل.
int chapterIndexAt(List<int> chapters, int positionSec) {
  var idx = -1;
  for (var i = 0; i < chapters.length; i++) {
    if (chapters[i] <= positionSec) {
      idx = i;
    } else {
      break;
    }
  }
  return idx;
}

/// بداية الفصل التالي بعد [positionSec]، أو null إن لا فصل بعده.
int? nextChapterSec(List<int> chapters, int positionSec) {
  for (final s in chapters) {
    if (s > positionSec) return s;
  }
  return null;
}

/// بداية الفصل السابق: إن تجاوز الموضع بداية فصله الحالي بأكثر من
/// [restartThresholdSec] يرجع لبداية الفصل الحالي نفسه (سلوك «السابق»
/// المعتاد في المشغلات)، وإلا بداية الفصل الذي قبله، أو null.
int? previousChapterSec(
  List<int> chapters,
  int positionSec, {
  int restartThresholdSec = 3,
}) {
  final idx = chapterIndexAt(chapters, positionSec);
  if (idx < 0) return null;
  if (positionSec - chapters[idx] > restartThresholdSec) return chapters[idx];
  return idx == 0 ? null : chapters[idx - 1];
}

/// يفك خريطة التخزين `{مفتاح: [ثوانٍ]}` بتسامح: JSON فاسد أو أنواع
/// غريبة ترجع خريطة فارغة/مدخلات منظّفة بدل رمي استثناء، والقوائم
/// الفارغة بعد التنظيف تُحذف.
Map<String, List<int>> decodeChaptersMap(String? raw) {
  if (raw == null || raw.isEmpty) return <String, List<int>>{};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return <String, List<int>>{};
    final out = <String, List<int>>{};
    decoded.forEach((key, value) {
      if (value is! List) return;
      final chapters = normalizeChapters(value);
      if (chapters.isNotEmpty) out[key.toString()] = chapters;
    });
    return out;
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'music:chapters-decode', raw: raw);
    ErrorLog.instance.record(
      'music: recording chapters JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:chapters-decode',
      errorType: '${e.runtimeType}',
    );
    return <String, List<int>>{};
  }
}

/// يشفّر الخريطة لصيغة التخزين، منظّفة وبلا قوائم فارغة.
String encodeChaptersMap(Map<String, List<int>> map) {
  final out = <String, List<int>>{};
  map.forEach((key, value) {
    final chapters = normalizeChapters(value);
    if (chapters.isNotEmpty) out[key] = chapters;
  });
  return jsonEncode(out);
}
