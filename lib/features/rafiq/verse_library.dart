import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// علامة آية واحدة في مكتبة «آياتي»: حفظ و/أو تظليل و/أو ملاحظة شخصية.
///
/// تُخزَّن كل العلامات JSON في مفتاح واحد [VerseLibraryStore.prefsKey].
/// القرار الموثّق: المفتاح يدخل النسخة الاحتياطية (بيانات مستخدم شخصية
/// لا أسرار فيها، مثل علامات الصفحات والختمة)، ولا يُستبعد منها.
class VerseMark {
  final int surah;
  final int verse;
  final bool bookmarked;
  final bool highlighted;
  final String note;
  final int updatedAtMs;

  const VerseMark({
    required this.surah,
    required this.verse,
    this.bookmarked = false,
    this.highlighted = false,
    this.note = '',
    this.updatedAtMs = 0,
  });

  String get key => '$surah:$verse';

  bool get isEmpty => !bookmarked && !highlighted && note.trim().isEmpty;

  VerseMark copyWith({
    bool? bookmarked,
    bool? highlighted,
    String? note,
    int? updatedAtMs,
  }) {
    return VerseMark(
      surah: surah,
      verse: verse,
      bookmarked: bookmarked ?? this.bookmarked,
      highlighted: highlighted ?? this.highlighted,
      note: note ?? this.note,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
    's': surah,
    'v': verse,
    if (bookmarked) 'b': true,
    if (highlighted) 'h': true,
    if (note.isNotEmpty) 'n': note,
    't': updatedAtMs,
  };

  static VerseMark? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final s = raw['s'];
    final v = raw['v'];
    if (s is! int || v is! int || s < 1 || s > 114 || v < 1) return null;
    return VerseMark(
      surah: s,
      verse: v,
      bookmarked: raw['b'] == true,
      highlighted: raw['h'] == true,
      note: raw['n'] is String ? raw['n'] as String : '',
      updatedAtMs: raw['t'] is int ? raw['t'] as int : 0,
    );
  }
}

/// مخزن علامات الآيات: قراءة/كتابة ذرّية للمفتاح الواحد، وتبديلات
/// جاهزة لورقة أفعال الآية. العلامة الفارغة تُحذف لا تُخزَّن.
class VerseLibraryStore {
  static const String prefsKey = 'quran_verse_marks_json';

  static Map<String, VerseMark> decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final list = jsonDecode(raw);
      if (list is! List) return {};
      final out = <String, VerseMark>{};
      for (final item in list) {
        final mark = VerseMark.fromJson(item);
        if (mark != null && !mark.isEmpty) out[mark.key] = mark;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  static String encode(Map<String, VerseMark> marks) {
    final list = marks.values.where((m) => !m.isEmpty).toList()
      ..sort((a, b) {
        final bySurah = a.surah.compareTo(b.surah);
        return bySurah != 0 ? bySurah : a.verse.compareTo(b.verse);
      });
    return jsonEncode(list.map((m) => m.toJson()).toList());
  }

  static Future<Map<String, VerseMark>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(Map<String, VerseMark> marks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, encode(marks));
  }

  /// يطبّق تعديلًا على علامة آية ويحفظ، ويرجع العلامة بعد التعديل
  /// (أو null إن صارت فارغة وحُذفت).
  static Future<VerseMark?> update(
    int surah,
    int verse,
    VerseMark Function(VerseMark current) change,
  ) async {
    final marks = await load();
    final key = '$surah:$verse';
    final current = marks[key] ?? VerseMark(surah: surah, verse: verse);
    final next = change(current)
        .copyWith(updatedAtMs: DateTime.now().millisecondsSinceEpoch);
    if (next.isEmpty) {
      marks.remove(key);
      await save(marks);
      return null;
    }
    marks[key] = next;
    await save(marks);
    return next;
  }
}
