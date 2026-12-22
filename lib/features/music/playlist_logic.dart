import 'dart:convert';

import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// منطق نقي لقوائم التشغيل والقوائم الذكية — بلا مشغّل ولا واجهة،
/// عشان يبقى قابلًا للاختبار وحده. المتحكم يملك الحفظ والإشعار فقط.
///
/// المعرّفات: ملفات مكتبة الجهاز معرّفها رقم MediaStore، والملفات
/// الداخلية (تسجيلات/مستخرج) معرّفها مسارها المطلق. الفرق ده مهم
/// للنسخة الاحتياطية (راجع backup_prefs.dart).
/// فكّ قوائم التشغيل من JSON مخزّن بتسامح كامل: أي قيمة مشوّهة
/// (نسخة احتياطية معدّلة يدويًا، إصدار قديم) تُتخطى بدل ما توقّع
/// تهيئة قسم الموسيقى كله — قبل كده cast مباشر كان بيرمي.
/// الأسماء الفارغة بعد القص تُسقط، والمعرّفات تُنقّى من التكرار
/// مع الحفاظ على ترتيبها، وترتيب القوائم نفسه محفوظ.
Map<String, List<String>> decodePlaylists(String? raw) {
  final out = <String, List<String>>{};
  if (raw == null || raw.isEmpty) return out;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'music:playlists-decode', raw: raw);
    ErrorLog.instance.record(
      'music: playlists JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:playlists-decode',
      errorType: '${e.runtimeType}',
    );
    return out;
  }
  if (decoded is! Map) return out;
  for (final entry in decoded.entries) {
    final name = '${entry.key}'.trim();
    if (name.isEmpty || out.containsKey(name)) continue;
    final ids = <String>[];
    final seen = <String>{};
    if (entry.value is List) {
      for (final v in entry.value as List) {
        final id = '$v';
        if (id.isNotEmpty && seen.add(id)) ids.add(id);
      }
    }
    out[name] = ids;
  }
  return out;
}

/// فكّ خريطة معرّف ← عدد (مرات التشغيل/مواضع الاستكمال) بتسامح:
/// القيم غير الرقمية أو السالبة تُسقط.
Map<String, int> decodeIdCounts(String? raw) {
  final out = <String, int>{};
  if (raw == null || raw.isEmpty) return out;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'music:playlist-counts-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'music: playlist counts JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:playlist-counts-decode',
      errorType: '${e.runtimeType}',
    );
    return out;
  }
  if (decoded is! Map) return out;
  for (final entry in decoded.entries) {
    final v = entry.value;
    if (v is num && v > 0) out['${entry.key}'] = v.toInt();
  }
  return out;
}

/// فكّ خريطة معرّف ← نص (العناوين المخصصة) بتسامح.
Map<String, String> decodeIdTitles(String? raw) {
  final out = <String, String>{};
  if (raw == null || raw.isEmpty) return out;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'music:playlist-titles-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'music: playlist titles JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:playlist-titles-decode',
      errorType: '${e.runtimeType}',
    );
    return out;
  }
  if (decoded is! Map) return out;
  for (final entry in decoded.entries) {
    final v = entry.value;
    if (v is String && v.trim().isNotEmpty) out['${entry.key}'] = v;
  }
  return out;
}

/// إنشاء قائمة: يرجّع false لو الاسم فارغ أو مستخدم (بعد القص).
bool playlistCreate(Map<String, List<String>> playlists, String name) {
  final n = name.trim();
  if (n.isEmpty || playlists.containsKey(n)) return false;
  playlists[n] = <String>[];
  return true;
}

/// إعادة تسمية مع الحفاظ على موضع القائمة في الترتيب — قبل كده
/// remove+add كان بينقلها لآخر القائمة كل مرة.
bool playlistRename(
  Map<String, List<String>> playlists,
  String oldName,
  String newName,
) {
  final n = newName.trim();
  if (n.isEmpty || !playlists.containsKey(oldName)) return false;
  if (n == oldName) return true;
  if (playlists.containsKey(n)) return false;
  final rebuilt = <String, List<String>>{};
  for (final e in playlists.entries) {
    rebuilt[e.key == oldName ? n : e.key] = e.value;
  }
  playlists
    ..clear()
    ..addAll(rebuilt);
  return true;
}

/// إضافة معرّفات بلا تكرار، بترتيب الإدخال. يرجّع عدد المُضاف فعلًا.
int playlistAdd(
  Map<String, List<String>> playlists,
  String name,
  Iterable<String> ids,
) {
  final list = playlists.putIfAbsent(name, () => <String>[]);
  var added = 0;
  for (final id in ids) {
    if (id.isNotEmpty && !list.contains(id)) {
      list.add(id);
      added++;
    }
  }
  return added;
}

/// نقل مقطع داخل قائمته بمقدار [delta] (‎-1 لأعلى، ‎+1 لأسفل).
/// بديل متاح لقارئ الشاشة عن السحب. يرجّع false عند الحدود.
bool playlistMove(
  Map<String, List<String>> playlists,
  String name,
  String id,
  int delta,
) {
  final list = playlists[name];
  if (list == null) return false;
  final i = list.indexOf(id);
  final j = i + delta;
  if (i < 0 || j < 0 || j >= list.length) return false;
  list[i] = list[j];
  list[j] = id;
  return true;
}

/// عدد المعرّفات اللي مش موجودة في المكتبة الحالية (ملف اتحذف من
/// خارج التطبيق مثلًا). بتفضل محفوظة لعل الملف يرجع، والتنظيف
/// الصريح متاح للمستخدم بدل الحذف الصامت.
int playlistUnavailableCount(List<String> ids, Set<String> libraryIds) =>
    ids.where((id) => !libraryIds.contains(id)).length;

/// إسقاط المعرّفات غير المتاحة صراحةً. يرجّع عدد المُسقط.
int playlistPrune(
  Map<String, List<String>> playlists,
  String name,
  Set<String> libraryIds,
) {
  final list = playlists[name];
  if (list == null) return 0;
  final before = list.length;
  list.removeWhere((id) => !libraryIds.contains(id));
  return before - list.length;
}

/// دفع مقطع لأول «آخر ما استمعت إليه» بلا تكرار وبسقف [cap].
List<String> recentPush(List<String> recent, String id, {int cap = 40}) {
  final out = <String>[id, ...recent.where((r) => r != id)];
  return out.length > cap ? out.sublist(0, cap) : out;
}

/// ترتيب «الأكثر استماعًا»: عدد مرات التشغيل تنازليًا، وعند التعادل
/// الأحدث استماعًا أولًا ثم المعرّف — ترتيب ثابت لا يهتز بين الفتحات
/// (الفرز غير المستقر كان بيبدّل المتعادلين عشوائيًا).
List<String> topPlayedIds(
  Map<String, int> playCounts,
  List<String> recentIds, {
  int cap = 50,
}) {
  final recentRank = <String, int>{
    for (var i = 0; i < recentIds.length; i++) recentIds[i]: i,
  };
  final ids = playCounts.entries
      .where((e) => e.value > 0)
      .map((e) => e.key)
      .toList();
  ids.sort((a, b) {
    final byCount = (playCounts[b] ?? 0).compareTo(playCounts[a] ?? 0);
    if (byCount != 0) return byCount;
    final byRecent = (recentRank[a] ?? 1 << 30).compareTo(
      recentRank[b] ?? 1 << 30,
    );
    if (byRecent != 0) return byRecent;
    return a.compareTo(b);
  });
  return ids.length > cap ? ids.sublist(0, cap) : ids;
}
