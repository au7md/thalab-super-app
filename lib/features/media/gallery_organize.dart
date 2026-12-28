import 'dart:convert';

import '../../core/arabic_text.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// تنظيم المعرض: وسوم المستخدم + مكررات محتملة + ذكريات «في مثل هذا اليوم».
///
/// منطق نقي بلا photo_manager حتى يُختبر مباشرة، والشاشة تترجم
/// AssetEntity إلى [GalleryAssetMeta].
///
/// الخصوصية بالبناء: [GalleryAssetMeta] لا يحمل موقعًا ولا مسار ملف ولا
/// EXIF أصلًا، فلا شيء هنا يستطيع تسريب إحداثيات إلى تخزين أو نسخة
/// احتياطية أو مشاركة. الوسوم وحدها بيانات مستخدم محفوظة، بمفتاح
/// [galleryTagsPrefsKey] مربوطة بمعرّفات MediaStore على هذا الجهاز.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر في backup_prefs_test):
/// الوسوم **لا تدخل** النسخة الاحتياطية. سببان: (1) معرّفات الأصول
/// معرّفات MediaStore خاصة بالجهاز، لا معنى لها على جهاز آخر؛
/// (2) نص الوسم حرّ يكتبه المستخدم وقد يكون حساسًا، فلا يخرج في ملف
/// نسخة نصي غير مشفّر افتراضيًا. الثمن الصادق: استعادة النسخة على جهاز
/// جديد لا تُرجع الوسوم. المكررات والذكريات لا تحفظ شيئًا أصلًا —
/// تُحسب من بيانات الأصول عند العرض.
const String galleryTagsPrefsKey = 'gallery_asset_tags_json';

/// حدود تحمي التخزين من الإدخال العبثي/الملفات المستوردة الفاسدة.
const int galleryTagMaxLength = 32;
const int galleryTagsPerAssetMax = 20;
const int galleryTaggedAssetsMax = 20000;

/// بيانات أصل وصفية فقط — بلا موقع/مسار/EXIF قصدًا (انظر أعلى الملف).
class GalleryAssetMeta {
  final String id;
  final String title;
  final bool isVideo;
  final DateTime created;
  final int width;
  final int height;

  /// مدة الفيديو بالثواني؛ صفر للصور.
  final int durationSeconds;

  /// حجم الملف بالبايت إن جُلب بمسح الحجم الاختياري (GAL-18)؛
  /// null أو صفر = غير معروف. لا يُجلب عند فتح المعرض، ولا يُحفظ.
  final int? sizeBytes;

  const GalleryAssetMeta({
    required this.id,
    required this.title,
    required this.isVideo,
    required this.created,
    required this.width,
    required this.height,
    this.durationSeconds = 0,
    this.sizeBytes,
  });
}

// ───────────────────────── الوسوم ─────────────────────────

/// تنظيف وسم واحد للعرض: قصّ، إزالة # بادئة، ضغط المسافات، حد الطول.
/// يرجع '' إن لم يبقَ شيء صالح.
String cleanGalleryTag(String raw) {
  var t = raw.trim();
  while (t.startsWith('#')) {
    t = t.substring(1).trimLeft();
  }
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length > galleryTagMaxLength) {
    t = t.substring(0, galleryTagMaxLength).trimRight();
  }
  return t;
}

/// مفتاح مقارنة الوسم: تطبيع عربي موحّد + حروف صغيرة، حتى «عائلة»
/// و«عائله» و«Family»/«family» وسم واحد لا وسمان.
String galleryTagKey(String tag) => normalizeArabic(cleanGalleryTag(tag));

/// تقسيم إدخال المستخدم: فواصل عربية/إنجليزية/أسطر، تنظيف، إزالة
/// التكرار بالمفتاح مع بقاء أول صيغة عرض.
List<String> parseGalleryTagsInput(String input) {
  final out = <String>[];
  final seen = <String>{};
  for (final part in input.split(RegExp(r'[,،;؛\n]'))) {
    final t = cleanGalleryTag(part);
    if (t.isEmpty) continue;
    if (seen.add(galleryTagKey(t))) out.add(t);
  }
  return out;
}

/// مخزن وسوم: معرّف أصل ← وسومه بصيغة العرض. غير قابل للتعديل من
/// الخارج؛ كل عملية ترجع نسخة جديدة حتى تبقى حالة الشاشة واضحة.
class GalleryTags {
  final Map<String, List<String>> _byAsset;

  const GalleryTags._(this._byAsset);

  static const GalleryTags empty = GalleryTags._(<String, List<String>>{});

  /// فكّ التخزين بتسامح: JSON فاسد/أنواع غلط/قيم عبثية تُسقط بصمت
  /// بدل أن تُسقط المعرض — الوسوم تنظيم، ليست بيانات لا تُعوَّض.
  factory GalleryTags.decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return empty;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (e) {
      CorruptJsonQuarantine.preserve(where: 'media:organize-decode', raw: raw);
      ErrorLog.instance.record(
        'media: organizer JSON unreadable',
        StackTrace.current,
        kind: 'media',
        where: 'media:organize-decode',
        errorType: '${e.runtimeType}',
      );
      return empty;
    }
    if (decoded is! Map) return empty;
    final out = <String, List<String>>{};
    for (final entry in decoded.entries) {
      if (out.length >= galleryTaggedAssetsMax) break;
      final id = '${entry.key}'.trim();
      if (id.isEmpty || entry.value is! List) continue;
      final tags = <String>[];
      final seen = <String>{};
      for (final v in entry.value as List) {
        if (tags.length >= galleryTagsPerAssetMax) break;
        final t = cleanGalleryTag('$v');
        if (t.isEmpty) continue;
        if (seen.add(galleryTagKey(t))) tags.add(t);
      }
      if (tags.isNotEmpty) out[id] = tags;
    }
    return GalleryTags._(out);
  }

  String encode() => jsonEncode(_byAsset);

  bool get isEmpty => _byAsset.isEmpty;

  List<String> tagsFor(String assetId) =>
      List<String>.unmodifiable(_byAsset[assetId] ?? const <String>[]);

  bool hasTag(String assetId, String tag) {
    final k = galleryTagKey(tag);
    return (_byAsset[assetId] ?? const <String>[]).any(
      (t) => galleryTagKey(t) == k,
    );
  }

  /// كل الوسوم مع عدد أصولها، الأكثر استخدامًا أولًا ثم بالاسم المطبّع.
  /// صيغة العرض هي أول صيغة ظهرت لذلك المفتاح.
  List<({String tag, int count})> get allTags {
    final counts = <String, int>{};
    final display = <String, String>{};
    for (final tags in _byAsset.values) {
      for (final t in tags) {
        final k = galleryTagKey(t);
        counts[k] = (counts[k] ?? 0) + 1;
        display.putIfAbsent(k, () => t);
      }
    }
    final list =
        [for (final e in counts.entries) (tag: display[e.key]!, count: e.value)]
          ..sort((a, b) {
            final byCount = b.count.compareTo(a.count);
            if (byCount != 0) return byCount;
            return galleryTagKey(a.tag).compareTo(galleryTagKey(b.tag));
          });
    return list;
  }

  Set<String> assetIdsForTag(String tag) {
    final k = galleryTagKey(tag);
    return {
      for (final e in _byAsset.entries)
        if (e.value.any((t) => galleryTagKey(t) == k)) e.key,
    };
  }

  /// إضافة وسوم لأصول (تحديد متعدد). يحترم حد الوسوم لكل أصل؛
  /// ما زاد يُترك بصمت وترجع الشاشة بعدد ما أُضيف فعليًا عبر المقارنة.
  GalleryTags addTags(Iterable<String> assetIds, Iterable<String> tags) {
    final clean = <String>[];
    final seen = <String>{};
    for (final t in tags) {
      final c = cleanGalleryTag(t);
      if (c.isNotEmpty && seen.add(galleryTagKey(c))) clean.add(c);
    }
    if (clean.isEmpty) return this;
    final next = {
      for (final e in _byAsset.entries) e.key: List<String>.of(e.value),
    };
    for (final id in assetIds) {
      if (id.trim().isEmpty) continue;
      if (!next.containsKey(id) && next.length >= galleryTaggedAssetsMax) {
        continue;
      }
      final list = next.putIfAbsent(id, () => <String>[]);
      final keys = list.map(galleryTagKey).toSet();
      for (final t in clean) {
        if (list.length >= galleryTagsPerAssetMax) break;
        if (keys.add(galleryTagKey(t))) list.add(t);
      }
      if (list.isEmpty) next.remove(id);
    }
    return GalleryTags._(next);
  }

  GalleryTags removeTag(Iterable<String> assetIds, String tag) {
    final k = galleryTagKey(tag);
    if (k.isEmpty) return this;
    final next = {
      for (final e in _byAsset.entries) e.key: List<String>.of(e.value),
    };
    for (final id in assetIds) {
      final list = next[id];
      if (list == null) continue;
      list.removeWhere((t) => galleryTagKey(t) == k);
      if (list.isEmpty) next.remove(id);
    }
    return GalleryTags._(next);
  }

  /// نسيان وسوم أصول حُذفت فعلًا من الجهاز (حذف داخل المعرض فقط؛
  /// لا تقليم تلقائي عند غياب أصل من قائمة محمّلة، لأن الوصول المحدود
  /// أو التحميل الجزئي كانا سيمسحان وسوم أصول موجودة).
  GalleryTags forgetAssets(Iterable<String> assetIds) {
    if (_byAsset.isEmpty) return this;
    final next = Map<String, List<String>>.of(_byAsset);
    var changed = false;
    for (final id in assetIds) {
      changed = next.remove(id) != null || changed;
    }
    return changed ? GalleryTags._(next) : this;
  }

  /// هل كل الأصول تحمل الوسم؟ (حالة شريحة التبديل في ورقة الوسوم)
  bool allHaveTag(Iterable<String> assetIds, String tag) {
    final ids = assetIds.toList();
    return ids.isNotEmpty && ids.every((id) => hasTag(id, tag));
  }
}

// ───────────────────────── المكررات المحتملة ─────────────────────────

enum GalleryDuplicateReason {
  /// نفس الاسم الأساسي والأبعاد (ونسخة «(1)»/«copy» تُطوى للاسم نفسه).
  sameNameAndDimensions,

  /// نفس لحظة الإنشاء بالثانية والأبعاد والمدة باسم مختلف (تصدير/نسخ
  /// حافظ على التاريخ).
  sameMomentAndDimensions,

  /// نفس الحجم الدقيق والأبعاد والمدة، مؤكد ببصمة عينة المحتوى
  /// (GAL-18) — يشمل النسخة المعاد تسميتها بتاريخ مختلف. مجموعة
  /// بهذا السبب لا تُعرض إلا بعد التحقق (انظر gallery_dupes).
  sameSizeAndDimensions,
}

class GalleryDuplicateGroup {
  final List<GalleryAssetMeta> items;
  final GalleryDuplicateReason reason;
  const GalleryDuplicateGroup(this.items, this.reason);
}

/// اسم أساسي مطبّع للمقارنة: بلا امتداد، بلا لواحق نسخ شائعة
/// «(1)»/«- copy»/«_copy»/«نسخة»، تطبيع عربي وحروف صغيرة.
String galleryDuplicateBaseName(String title) {
  var t = title.trim();
  final dot = t.lastIndexOf('.');
  if (dot > 0) t = t.substring(0, dot);
  t = normalizeArabic(t);
  // لواحق النسخ تُطوى تكراريًا: «img (1) (2)» و«img - copy copy».
  var prev = '';
  while (t != prev) {
    prev = t;
    t = t
        .replaceAll(RegExp(r'[\s_\-]*\(\d+\)\s*$'), '')
        .replaceAll(RegExp(r'[\s_\-]+(copy|نسخه|نسخة)[\s_\-]*\d*\s*$'), '')
        .trim();
  }
  return t.replaceAll(RegExp(r'[\s_\-]+'), ' ').trim();
}

/// كشف مكررات **محتملة** من البيانات الوصفية فقط.
///
/// الصدق هنا مقصود: لا بصمة محتوى في هذا الكشف الوصفي (قراءة كل
/// ملف في المكتبة بطيئة وتستهلك بطارية، وحجم الملف غير متاح
/// متزامنًا من AssetEntity)، فالنتيجة «محتملة» تُعرض للمراجعة
/// اليدوية ولا حذف تلقائي أبدًا. النسخة المعاد تسميتها بتاريخ
/// مختلف تفوت هذا الكشف، ويلتقطها مسح الحجم الاختياري أدناه
/// (GAL-18) مرشحةً ثم مؤكدة ببصمة عينة قبل أن تُعرض.
/// أصلان بنفس الأبعاد فقط (صور متتالية burst مثلًا) لا يُجمَّعان:
/// يلزم تطابق الاسم الأساسي أو لحظة الإنشاء بالثانية فوق الأبعاد
/// والنوع ومدة الفيديو. أبعاد صفرية (فشل EXIF) تُستبعد من الكشف.
List<GalleryDuplicateGroup> findGalleryDuplicates(
  List<GalleryAssetMeta> assets,
) {
  String dims(GalleryAssetMeta a) =>
      '${a.isVideo ? 'v' : 'i'}:${a.width}x${a.height}:${a.durationSeconds}';

  final usable = assets.where((a) => a.width > 0 && a.height > 0).toList();

  final byName = <String, List<GalleryAssetMeta>>{};
  for (final a in usable) {
    final base = galleryDuplicateBaseName(a.title);
    if (base.isEmpty) continue;
    byName.putIfAbsent('${dims(a)}|$base', () => []).add(a);
  }

  final groups = <GalleryDuplicateGroup>[];
  final groupedIds = <String>{};
  for (final items in byName.values) {
    if (items.length < 2) continue;
    final sorted = List<GalleryAssetMeta>.of(items)
      ..sort((a, b) => a.created.compareTo(b.created));
    groups.add(
      GalleryDuplicateGroup(
        sorted,
        GalleryDuplicateReason.sameNameAndDimensions,
      ),
    );
    groupedIds.addAll(sorted.map((a) => a.id));
  }

  // الباقي: نفس اللحظة بالثانية + الأبعاد، بأسماء مختلفة.
  final byMoment = <String, List<GalleryAssetMeta>>{};
  for (final a in usable) {
    if (groupedIds.contains(a.id)) continue;
    final second = a.created.millisecondsSinceEpoch ~/ 1000;
    byMoment.putIfAbsent('${dims(a)}|$second', () => []).add(a);
  }
  for (final items in byMoment.values) {
    if (items.length < 2) continue;
    // نفس الاسم أيضًا كان سيُلتقط أعلاه؛ هنا الأسماء مختلفة فعلًا.
    final sorted = List<GalleryAssetMeta>.of(items)
      ..sort((a, b) => a.title.compareTo(b.title));
    groups.add(
      GalleryDuplicateGroup(
        sorted,
        GalleryDuplicateReason.sameMomentAndDimensions,
      ),
    );
  }

  // الأكبر مجموعة أولًا، ثم الأحدث عنصرًا — مراجعة الأهم أولًا.
  groups.sort((a, b) {
    final bySize = b.items.length.compareTo(a.items.length);
    if (bySize != 0) return bySize;
    DateTime newest(GalleryDuplicateGroup g) =>
        g.items.map((a) => a.created).reduce((x, y) => x.isAfter(y) ? x : y);
    return newest(b).compareTo(newest(a));
  });
  return groups;
}

String _galleryDupDimsKey(GalleryAssetMeta a) =>
    '${a.isVideo ? 'v' : 'i'}:${a.width}x${a.height}:${a.durationSeconds}';

/// من يستحق جلب حجمه في مسح GAL-18: من يشارك غيره النوع والأبعاد
/// والمدة فقط — شرط لازم لتجميع الحجم، فلا يُسأل عن حجم أصل
/// أبعاده فريدة أصلًا، ولا تُقرأ محتويات المكتبة. أبعاد صفرية
/// (فشل EXIF) خارج المسح كالكشف الوصفي.
Set<String> galleryDupSizeScanCandidateIds(List<GalleryAssetMeta> assets) {
  final byDims = <String, List<GalleryAssetMeta>>{};
  for (final a in assets) {
    if (a.width <= 0 || a.height <= 0) continue;
    byDims.putIfAbsent(_galleryDupDimsKey(a), () => []).add(a);
  }
  return {
    for (final items in byDims.values)
      if (items.length >= 2) ...items.map((a) => a.id),
  };
}

/// مرشحو مكررات بالحجم الدقيق + الأبعاد + المدة + النوع، بصرف
/// النظر عن الاسم وتاريخ الإنشاء — فيدخل المعاد تسميته (GAL-18).
///
/// **مرشحون لا مكررات معروضة**: تساوي الحجم والأبعاد وحده لا
/// يُعرض للمستخدم؛ الشاشة تتحقق ببصمة عينة المحتوى أولًا
/// (confirmedGallerySizeDuplicates في gallery_dupes) فلا تظهر
/// إلا مجموعة تطابقت عيناتها، ولا حذف تلقائي أبدًا. حجم غير
/// معروف/صفر أو أبعاد صفرية لا يدخل التجميع.
List<GalleryDuplicateGroup> findGalleryDuplicateCandidatesBySize(
  List<GalleryAssetMeta> assets,
) {
  final bySize = <String, List<GalleryAssetMeta>>{};
  for (final a in assets) {
    final size = a.sizeBytes;
    if (size == null || size <= 0 || a.width <= 0 || a.height <= 0) continue;
    bySize.putIfAbsent('${_galleryDupDimsKey(a)}|$size', () => []).add(a);
  }
  final groups = <GalleryDuplicateGroup>[
    for (final items in bySize.values)
      if (items.length >= 2)
        GalleryDuplicateGroup(
          List<GalleryAssetMeta>.of(items)
            ..sort((a, b) => a.created.compareTo(b.created)),
          GalleryDuplicateReason.sameSizeAndDimensions,
        ),
  ];
  groups.sort((a, b) {
    final byCount = b.items.length.compareTo(a.items.length);
    if (byCount != 0) return byCount;
    DateTime newest(GalleryDuplicateGroup g) =>
        g.items.map((a) => a.created).reduce((x, y) => x.isAfter(y) ? x : y);
    return newest(b).compareTo(newest(a));
  });
  return groups;
}

// ───────────────────────── الذكريات ─────────────────────────

/// ذكريات «في مثل هذا اليوم»: نفس الشهر واليوم من سنوات سابقة فقط
/// (لا اليوم نفسه ولا المستقبل). 29 فبراير يُعرض في 28 فبراير بالسنوات
/// غير الكبيسة حتى لا تختفي الذكرى ثلاث سنوات من أربع.
/// الترتيب: الأقرب سنة أولًا (قبل سنة، قبل سنتين...) وداخل السنة الأحدث.
List<GalleryAssetMeta> galleryMemoriesOnThisDay(
  List<GalleryAssetMeta> assets, {
  required DateTime today,
}) {
  bool isLeap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
  final out = assets.where((a) {
    final d = a.created;
    if (d.year >= today.year) return false;
    if (d.month == today.month && d.day == today.day) return true;
    // ذكرى 29 فبراير في سنة غير كبيسة: تُعرض يوم 28 فبراير.
    return d.month == 2 &&
        d.day == 29 &&
        today.month == 2 &&
        today.day == 28 &&
        !isLeap(today.year);
  }).toList()..sort((a, b) => b.created.compareTo(a.created));
  return out;
}

/// قبل كم سنة؟ لعنوان الذكرى («قبل 3 سنوات») — فرق سنوات تقويمي.
int galleryMemoryYearsAgo(DateTime created, DateTime today) =>
    today.year - created.year;
