import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_data.dart';
import './corrupt_json_quarantine.dart';
import './error_log.dart';

/// توحيد احتساب تقدّم الأذكار اليومي بين كل المداخل.
///
/// قبلها كان قارئ مركز الأذكار يحفظ `adhkar_v2_<قسم>_<تاريخ>` فقط،
/// بينما بانر رفيق وإكمال عادة الأذكار يقرآن `adhkar_completed_today`
/// الذي تكتبه الشاشة القديمة وحدها — فقراءة الورد من مدخل رفيق
/// الرئيسي لا تُحتسب. الآن أي حفظ من القارئ يحدّث المفتاح الموحّد
/// بمجموع أقسام اليوم، دون إنقاص ما سجّلته الشاشة القديمة في اليوم نفسه.
abstract final class AdhkarProgress {
  static const List<String> categoryKeys = [
    'sabah',
    'masaa',
    'istiqaz',
    'nawm',
    'salah',
    'asma',
    'ruqyah',
    // أبواب «أذكار متنوعة» الستة تُحتسب كأي قسم.
    'safar',
    'manzil',
    'taam',
    'hamm',
    'istighfar',
    'qurani',
    // المفضلة قسم في المركز الموحّد؛ قراءتها تُحتسب كأي قسم (كما كانت
    // تُحتسب من تبويب المفضلة في الشاشة القديمة).
    'favorites',
  ];

  /// مفتاح تفضيلات المفضلة نفسه كما كان (`adhkar_favorites`) حتى
  /// لا تضيع مفضلة محفوظة؛ الذي تغيّر هو صيغة كل عنصر داخله:
  /// من `text.hashCode` غير المضمون الثبات عبر إصدارات Dart/المنصة
  /// إلى [stableDhikrKey] الحتمي، مع هجرة قراءة وكتابة أدناه.
  static const String favoritesPrefsKey = 'adhkar_favorites';

  /// بادئة صيغة المفتاح الثابت الحالية (إصدار الخوارزمية 1).
  static const String stableKeyPrefix = 'd1-';

  /// مفتاح ثابت حتمي لنص ذكر: FNV-1a ‏64-بت فوق بايتات UTF-8
  /// للنص بعد تطبيع المسافات الطرفية فقط (لا حذف تشكيل ولا
  /// توحيد حروف، حتى لا يتصادم ذكران مختلفان رسمًا). نفس النص
  /// يعطي نفس المفتاح في كل إصدار ومنصة وتشغيل، بخلاف
  /// `String.hashCode` الذي لا يضمن Dart ثباته. تعديل نص الذكر
  /// نفسه يغيّر مفتاحه بطبيعة الحال؛ الهجرة تحفظ العناصر غير
  /// المعروفة كما هي فلا تُحذف مفضلة بصمت.
  static String stableDhikrKey(String text) {
    var hash = 0xcbf29ce484222325;
    for (final byte in utf8.encode(text.trim())) {
      hash ^= byte;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    // int في Dart موقّع 64-بت: النصف الأعلى من قيم FNV يظهر سالبًا،
    // وtoRadixString يطبع إشارة ومقدارًا لا بتات القيمة. نطبع النصفين
    // كلًّا 32-بت بلا إشارة فيخرج دائمًا 16 رقمًا سداسيًا.
    final high = (hash >> 32) & 0xFFFFFFFF;
    final low = hash & 0xFFFFFFFF;
    return '$stableKeyPrefix'
        '${high.toRadixString(16).padLeft(8, '0')}'
        '${low.toRadixString(16).padLeft(8, '0')}';
  }

  /// يصلح مفتاحًا ثابتًا كُتب بصيغة السالب الخاطئة (`d1--…`، مقدار
  /// القيمة الموقّعة سداسيًا) إلى صيغته الصحيحة بلا إشارة، حتى لا
  /// تضيع مفضلة حُفظت أثناء تجربة تلك الصيغة. أي صيغة أخرى تعود
  /// كما هي حرفيًا.
  static String normalizeStableKey(String key) {
    final match = RegExp(r'^d1--([0-9a-f]{1,16})$').firstMatch(key);
    if (match == null) return key;
    final magnitude = BigInt.parse(match.group(1)!, radix: 16);
    if (magnitude == BigInt.zero) return key;
    final unsigned = (BigInt.one << 64) - magnitude;
    return '$stableKeyPrefix'
        '${unsigned.toRadixString(16).padLeft(16, '0')}';
  }

  /// المفتاح القديم كما كتبته الشاشات السابقة (للقراءة/الهجرة فقط).
  static String legacyDhikrKey(String text) => text.hashCode.toString();

  /// هل النص مفضّل في مجموعة قد تحوي الصيغتين؟
  static bool isFavoriteKey(Set<String> keys, String text) =>
      keys.contains(stableDhikrKey(text)) ||
      keys.map(normalizeStableKey).contains(stableDhikrKey(text)) ||
      keys.contains(legacyDhikrKey(text));

  /// يرحّل قائمة مفضلة محفوظة إلى المفاتيح الثابتة: كل عنصر
  /// قديم يطابق نصًا معروفًا يُستبدل بمفتاحه الثابت، وكل عنصر
  /// ثابت يبقى، وكل عنصر غير معروف (نص تغيّر أو حُذف من
  /// البيانات) يبقى حرفيًا بلا حذف حتى لا تضيع بيانات بصمت.
  /// يعيد القائمة الجديدة، ويكتبها فقط إن تغيّرت فعلًا.
  static Future<List<String>> migrateFavoriteKeys(
    SharedPreferences prefs, {
    required Iterable<String> knownTexts,
  }) async {
    final saved = prefs.getStringList(favoritesPrefsKey) ?? const <String>[];
    if (saved.isEmpty) return saved;
    final legacyToStable = <String, String>{
      for (final text in knownTexts) legacyDhikrKey(text): stableDhikrKey(text),
    };
    final migrated = <String>[];
    final seen = <String>{};
    for (final key in saved) {
      final next = legacyToStable[key] ?? normalizeStableKey(key);
      if (seen.add(next)) migrated.add(next);
    }
    if (migrated.length != saved.length ||
        !migrated.asMap().entries.every((e) => e.value == saved[e.key])) {
      await prefs.setStringList(favoritesPrefsKey, migrated);
    }
    return migrated;
  }

  /// ترتيب تبويبات الشاشة القديمة لكل قسم، لترحيل تقدّم اليوم فقط.
  /// الأسماء الحسنى (تبويب 7) لم يكن لها عدّاد تقدّم فلا تُرحَّل.
  static const Map<String, int> legacyTabByCategory = {
    'sabah': 0,
    'masaa': 1,
    'salah': 2,
    'nawm': 3,
    'istiqaz': 4,
    'ruqyah': 6,
    'favorites': 8,
  };

  static String dateKey(DateTime now) => '${now.year}-${now.month}-${now.day}';

  static String categoryStoreKey(String categoryKey, String date) =>
      'adhkar_v2_${categoryKey}_$date';

  /// يسجّل إنجاز قسم ويعيد مجموع أذكار اليوم الموحّد.
  static Future<int> recordCategoryDone(
    SharedPreferences prefs, {
    required String categoryKey,
    required int doneCount,
    DateTime? now,
  }) async {
    final today = dateKey(now ?? DateTime.now());
    await prefs.setInt(categoryStoreKey(categoryKey, today), doneCount);
    var total = 0;
    for (final key in categoryKeys) {
      total += prefs.getInt(categoryStoreKey(key, today)) ?? 0;
    }
    final sameDay = prefs.getString('adhkar_progress_date') == today;
    final previous = sameDay
        ? (prefs.getInt('adhkar_completed_today') ?? 0)
        : 0;
    // إعادة تعيين صريحة لقسم (doneCount=0) تُنقص الموحّد لمجموع
    // الأقسام الفعلي؛ غيرها لا يُنقص ما سجّلته الشاشة القديمة.
    final unified = doneCount == 0
        ? total
        : (total > previous ? total : previous);
    await prefs.setString('adhkar_progress_date', today);
    await prefs.setInt('adhkar_completed_today', unified);
    return unified;
  }

  /// يطبّق «التالي» القادم من ويدجت محذوفة: أول [doneCount]
  /// أذكار بالترتيب مكتملة. العدّات تُكتب بالمفتاح الثابت نفسه
  /// الذي يكتبه القارئ (لا `hashCode` القديم)، مع دمج أي عدّة
  /// قديمة/ثابتة موجودة بأخذ الأكبر، فلا ينقص تقدّم مسجّل
  /// أبدًا: لا عدّة ذكر، ولا عدد المُتمّ في القسم اليوم
  /// (`max` مع المحفوظ). يعيد عدد المُتمّ الفعلي بعد الدمج.
  static Future<int> applyWidgetDone(
    SharedPreferences prefs, {
    required String categoryKey,
    required List<DhikrItem> items,
    required int doneCount,
    DateTime? now,
  }) async {
    final today = dateKey(now ?? DateTime.now());
    final countsKey = 'adhkar_counts_v1_$categoryKey';
    final done = doneCount.clamp(0, items.length);
    final byKey = <String, int>{};
    final saved = prefs.getString(countsKey) ?? '';
    final sep = saved.indexOf('|');
    if (sep > 0 && saved.substring(0, sep) == today) {
      for (final part in saved.substring(sep + 1).split(',')) {
        final kv = part.split(':');
        if (kv.length != 2) continue;
        final v = int.tryParse(kv[1]);
        if (v == null || v <= 0) continue;
        if (v > (byKey[kv[0]] ?? 0)) byKey[kv[0]] = v;
      }
    }
    int effective(DhikrItem item) {
      final stable = byKey[stableDhikrKey(item.text)] ?? 0;
      final legacy = byKey[legacyDhikrKey(item.text)] ?? 0;
      return stable > legacy ? stable : legacy;
    }

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      var count = effective(item);
      if (i < done && count < item.count) count = item.count;
      // توحيد على المفتاح الثابت وحده للمعروف، وبقاء أي مدخل
      // غير معروف كما هو فلا تُحذف بيانات بصمت.
      byKey.remove(legacyDhikrKey(item.text));
      if (count > 0) {
        byKey[stableDhikrKey(item.text)] = count;
      } else {
        byKey.remove(stableDhikrKey(item.text));
      }
    }
    final encoded = byKey.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key}:${e.value}')
        .join(',');
    await prefs.setString(countsKey, '$today|$encoded');
    final completed = items
        .where((item) => effective(item) >= item.count)
        .length;
    final previous = prefs.getInt(categoryStoreKey(categoryKey, today)) ?? 0;
    final merged = completed > previous ? completed : previous;
    await recordCategoryDone(
      prefs,
      categoryKey: categoryKey,
      doneCount: merged,
      now: now,
    );
    return merged;
  }

  /// يرحّل تقدّم اليوم من الشاشة القديمة (`adhkar_progress_items` بصيغة
  /// `<تبويب>-<hashCode النص>:<نقرات>`) إلى مفاتيح القارئ الموحّد.
  ///
  /// القارئ تسلسلي: يبدأ من أول ذكر لم يكتمل. لذلك يُرحَّل فقط أطول
  /// بادئة مكتملة بالترتيب من أول القسم — لا ندّعي أن أذكارًا لاحقة
  /// اكتملت خارج الترتيب صارت «مقروءة» في مواضع لم تُقرأ. مجموع اليوم
  /// `adhkar_completed_today` لا يُمسّ هنا، و[recordCategoryDone] لا
  /// يُنقصه في اليوم نفسه، فلا يضيع العدّ الإجمالي. مفاتيح الشاشة
  /// القديمة تبقى كما هي (نسخ احتياطي/رجوع)، والترحيل لا يُنقص قيمة
  /// موحّدة موجودة أبدًا ولا يعمل إلا لتقدّم اليوم نفسه.
  static Future<void> migrateLegacyDailyProgress(
    SharedPreferences prefs, {
    required Map<String, List<DhikrItem>> itemsByCategory,
    DateTime? now,
  }) async {
    final today = dateKey(now ?? DateTime.now());
    if (prefs.getString('adhkar_progress_date') != today) return;
    final saved = prefs.getStringList('adhkar_progress_items') ?? const [];
    if (saved.isEmpty) return;
    final legacy = <String, int>{};
    for (final entry in saved) {
      final sep = entry.lastIndexOf(':');
      if (sep <= 0) continue;
      legacy[entry.substring(0, sep)] =
          int.tryParse(entry.substring(sep + 1)) ?? 0;
    }
    for (final e in itemsByCategory.entries) {
      final tab = legacyTabByCategory[e.key];
      if (tab == null) continue;
      var prefix = 0;
      for (final item in e.value) {
        if ((legacy['$tab-${item.text.hashCode}'] ?? 0) >= item.count) {
          prefix++;
        } else {
          break;
        }
      }
      if (prefix == 0) continue;
      final key = categoryStoreKey(e.key, today);
      if (prefix > (prefs.getInt(key) ?? 0)) {
        await prefs.setInt(key, prefix);
      }
    }
  }
}

/// تنظيف المفاتيح المؤرخة القديمة حتى لا تتراكم بلا حد في
/// التفضيلات (وتدخل كل نسخة احتياطية): تقدّم أذكار يومي، عدد
/// سبحة يومي، خطوات/ذكر رفيقي، ومهام ختمة مؤرخة داخل JSON.
/// يُحذف فقط ما تجاوز [keepDays] يومًا بصيغة تاريخ صالحة تمامًا؛
/// أي مفتاح لا يطابق الصيغ المعروفة حرفيًا لا يُمسّ، والتواريخ
/// المستقبلية تبقى (ساعة جهاز تغيّرت لا تعني بيانات فاسدة).
abstract final class DatedPrefsPrune {
  static const int keepDays = 60;

  static final RegExp _adhkarKey = RegExp(
    r'^adhkar_v2_[a-z]+_(\d{4})-(\d{1,2})-(\d{1,2})$',
  );
  static final RegExp _tasbihKey = RegExp(
    r'^tasbih_daily_(\d{4})_(\d{1,2})_(\d{1,2})$',
  );
  static final RegExp _rafiqiKey = RegExp(
    r'^rafiqi_(?:steps|step_overrides|dhikr_[a-z]+)_(\d{4})-(\d{1,2})-(\d{1,2})$',
  );
  static final RegExp _khatmaTaskKey = RegExp(
    r'^[^:]+:(\d{4})-(\d{2})-(\d{2})$',
  );

  static DateTime? _validDate(String y, String m, String d) {
    final year = int.parse(y);
    final month = int.parse(m);
    final day = int.parse(d);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime(year, month, day);
    // DateTime يطبّع الفائض (32 يناير = 1 فبراير)؛ لا نقبل إلا
    // تاريخًا حقيقيًا كما كُتب.
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  static bool _isStale(DateTime? date, DateTime cutoff) =>
      date != null && date.isBefore(cutoff);

  /// هل مفتاح التفضيلات هذا مؤرخ قديم يستحق الحذف؟
  static bool isStaleDatedKey(String key, DateTime today) {
    final cutoff = DateTime(today.year, today.month, today.day - keepDays);
    for (final pattern in [_adhkarKey, _tasbihKey, _rafiqiKey]) {
      final match = pattern.firstMatch(key);
      if (match != null) {
        return _isStale(
          _validDate(match.group(1)!, match.group(2)!, match.group(3)!),
          cutoff,
        );
      }
    }
    return false;
  }

  /// يحذف القديم ويعيد عدد ما حُذف (مفاتيح + مهام ختمة).
  static Future<int> prune(SharedPreferences prefs, {DateTime? now}) async {
    final today = now ?? DateTime.now();
    var removed = 0;
    for (final key in prefs.getKeys().toList()) {
      if (isStaleDatedKey(key, today)) {
        await prefs.remove(key);
        removed++;
      }
    }
    // مهام الختمة داخل JSON واحد: مفاتيحها «خطة:تاريخ».
    final raw = prefs.getString('khatma_tasks_v1');
    try {
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final cutoff = DateTime(
            today.year,
            today.month,
            today.day - keepDays,
          );
          final before = decoded.length;
          decoded.removeWhere((key, _) {
            final match = _khatmaTaskKey.firstMatch('$key');
            if (match == null) return false;
            return _isStale(
              _validDate(match.group(1)!, match.group(2)!, match.group(3)!),
              cutoff,
            );
          });
          if (decoded.length != before) {
            removed += before - decoded.length;
            await prefs.setString('khatma_tasks_v1', jsonEncode(decoded));
          }
        }
      }
    } catch (e) {
      if (raw != null && raw.isNotEmpty) {
        CorruptJsonQuarantine.preserve(
          where: 'adhkar:khatma-cleanup',
          raw: raw,
        );
      }
      ErrorLog.instance.record(
        'adhkar: khatma tasks cleanup failed',
        StackTrace.current,
        kind: 'adhkar',
        where: 'adhkar:khatma-cleanup',
        errorType: '${e.runtimeType}',
      );
      // JSON فاسد لا يوقف التنظيف ولا المزامنة.
    }
    return removed;
  }
}
