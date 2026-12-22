// «آخر ما بحثت» في البحث الشامل.
//
// محلي على الجهاز فقط:
// - مش بيتزامن ولا بيخرج من الجهاز.
// - مش بيسافر في النسخة الاحتياطية: `backup_prefs.dart` بيشتغل
//   بقائمة سماح صريحة، وأي مفتاح جديد محجوب افتراضيًا هناك — فمفتاح
//   [SearchHistory.prefsKey] لازم يفضل **بره** القائمة دي عن قصد،
//   لأن البحث بيمس ملاحظات المستخدم.
// - [clear] بيمسحه، ومسح بيانات التطبيق بيمسحه كمان.

import 'package:shared_preferences/shared_preferences.dart';

import 'unified_search.dart';

abstract final class SearchHistory {
  /// مفتاح التخزين — عمدًا مش في قائمة سماح النسخة الاحتياطية.
  static const String prefsKey = 'unified_search_recent';

  /// أقصى عدد استعلامات محفوظة.
  static const int maxEntries = 8;

  /// أقصى طول لاستعلام محفوظ (حماية من لصق نص ضخم).
  static const int maxQueryLength = 60;

  /// تنظيف قائمة خام: بلا فراغات زايدة، بلا تكرار (بعد التطبيع
  /// العربي، فـ«رحمه» و«رحمة» استعلام واحد)، وبحد أقصى للعدد والطول.
  static List<String> sanitize(List<String> raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final entry in raw) {
      var query = entry.trim();
      if (query.isEmpty) continue;
      if (query.length > maxQueryLength) {
        query = query.substring(0, maxQueryLength).trim();
      }
      final key = unifiedNormalize(query);
      if (key.isEmpty) continue;
      if (!seen.add(key)) continue;
      out.add(query);
      if (out.length >= maxEntries) break;
    }
    return out;
  }

  static Future<List<String>> load([SharedPreferences? prefs]) async {
    final store = prefs ?? await SharedPreferences.getInstance();
    return sanitize(store.getStringList(prefsKey) ?? const <String>[]);
  }

  /// بتسجّل استعلام في الأول وتشيل الأقدم لو زاد العدد.
  static Future<List<String>> remember(
    String query, [
    SharedPreferences? prefs,
  ]) async {
    final store = prefs ?? await SharedPreferences.getInstance();
    final current = sanitize(store.getStringList(prefsKey) ?? const <String>[]);
    final next = sanitize(<String>[query, ...current]);
    if (next.isNotEmpty) await store.setStringList(prefsKey, next);
    return next;
  }

  static Future<void> clear([SharedPreferences? prefs]) async {
    final store = prefs ?? await SharedPreferences.getInstance();
    await store.remove(prefsKey);
  }
}
