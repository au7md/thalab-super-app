import 'dart:convert';

import 'gallery_filter.dart';
import 'gallery_organize.dart';

/// ألبومات ذكية (G1): ألبوم بقواعد صريحة يراها المستخدم ويحرّرها،
/// يتحدّث تلقائيًا كلما تغيّرت المكتبة — لا تصنيف ذكاء اصطناعي
/// مدّعى ولا تحليل محتوى. القواعد تُبنى فقط من بيانات وصفية موجودة
/// أصلًا عند المعرض: النوع، تاريخ الإنشاء، المفضلة، وسوم المستخدم،
/// اسم المجلد/الملف، الاتجاه، مدة الفيديو، الأبعاد، ووجود موقع
/// (وجوده فقط، لا إحداثياته أبدًا).
///
/// منطق نقي بلا photo_manager حتى يُختبر مباشرة؛ الشاشة تترجم كل
/// AssetEntity إلى [SmartAlbumAssetMeta]. لاحظ أن [SmartAlbumAssetMeta]
/// لا يحمل إحداثيات ولا مسار ملف ولا معرّف أصل: «فيه موقع» قيمة
/// منطقية ثلاثية (نعم/لا/غير معروف) لأن النظام قد يحجب الموقع،
/// والمجهول لا يطابق «فيه موقع» ولا «بدون موقع» — صدقًا لا تخمينًا.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر في backup_prefs_test و
/// gallery_smart_albums_test): **القواعد تدخل** النسخة الاحتياطية
/// تحت [gallerySmartAlbumsPrefsKey]، لأنها تنظيم اختاره المستخدم
/// صراحةً ويعمل على أي جهاز (بعكس وسوم الأصول المربوطة بمعرّفات
/// MediaStore). ما يدخل هو الاسم والقواعد فقط — بلا معرّفات أصول
/// وبلا وسائط وبلا إحداثيات. تنبيه صادق: اسم الألبوم ونصوص قواعده
/// (ومنها أسماء الوسوم المذكورة في قاعدة) نصوص كتبها المستخدم
/// بنفسه داخل قاعدة، فتظهر في ملف النسخة كما كتبها؛ يُقال ذلك في
/// ورقة التحرير نفسها. استعادة النسخة على جهاز جديد تُرجع الألبومات
/// وتُحسب عضويتها من مكتبة ذلك الجهاز فورًا.
const String gallerySmartAlbumsPrefsKey = 'gallery_smart_albums_v1';

/// حدود تحمي التخزين من الإدخال العبثي/الملفات المستوردة الفاسدة.
const int smartAlbumsMax = 100;
const int smartAlbumNameMaxLength = 60;
const int smartAlbumTagsMax = 10;
const int smartAlbumTextRuleMaxLength = 80;

enum SmartAlbumType { all, image, video }

/// وجود موقع في البيانات الوصفية كما يبلّغه النظام.
enum SmartAlbumLocation { any, withLocation, withoutLocation }

/// مصدر معروف من الاسم فقط (نفس كشف فئتي لقطات الشاشة/تعديلات
/// الثعلب القائمتين)، لا تحليل محتوى.
enum SmartAlbumSource { any, screenshot, thalabEdit }

/// قاعدة ألبوم ذكي واحد. كل حقل اختياري؛ الحقول تُركَّب بـ«و»
/// (كل قاعدة مفعّلة يجب أن تطابق)، والوسوم وحدها لها وضع
/// «كلها/أيٌّ منها». ألبوم بلا أي قاعدة يطابق كل شيء، فالواجهة
/// تمنع حفظه وتطلب قاعدة واحدة على الأقل.
class SmartAlbumRule {
  /// معرّف ثابت يولّده التطبيق عند الإنشاء (لا علاقة له بمعرّفات
  /// الأصول) حتى يبقى التحرير/الحذف/الاختيار ثابتًا عبر إعادة التحميل
  /// والنسخة الاحتياطية.
  final String id;
  final String name;
  final SmartAlbumType type;
  final bool favoritesOnly;
  final List<String> tags;
  final bool matchAllTags;
  final String folderContains;
  final String nameContains;

  /// نطاق تاريخ الإنشاء شاملًا اليومين (يُقارن باليوم لا بالساعة).
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final GalleryOrientationFilter orientation;

  /// حد أدنى لمدة الفيديو بالثواني؛ صفر = بلا حد. الصور مدتها صفر
  /// فلا تطابق حدًّا موجبًا.
  final int minDurationSeconds;

  /// حد أدنى للأبعاد بالبكسل (العرض×الارتفاع)؛ صفر = بلا حد.
  /// الأبعاد المجهولة (صفر) لا تطابق حدًّا موجبًا.
  final int minPixels;
  final SmartAlbumLocation location;
  final SmartAlbumSource source;

  const SmartAlbumRule({
    required this.id,
    required this.name,
    this.type = SmartAlbumType.all,
    this.favoritesOnly = false,
    this.tags = const [],
    this.matchAllTags = true,
    this.folderContains = '',
    this.nameContains = '',
    this.dateFrom,
    this.dateTo,
    this.orientation = GalleryOrientationFilter.all,
    this.minDurationSeconds = 0,
    this.minPixels = 0,
    this.location = SmartAlbumLocation.any,
    this.source = SmartAlbumSource.any,
  });

  /// عدد القواعد المفعّلة (للعرض والتحقق: صفر = يطابق كل شيء).
  int get activeRuleCount => [
        type != SmartAlbumType.all,
        favoritesOnly,
        tags.isNotEmpty,
        folderContains.trim().isNotEmpty,
        nameContains.trim().isNotEmpty,
        dateFrom != null || dateTo != null,
        orientation != GalleryOrientationFilter.all,
        minDurationSeconds > 0,
        minPixels > 0,
        location != SmartAlbumLocation.any,
        source != SmartAlbumSource.any,
      ].where((on) => on).length;

  bool get hasRules => activeRuleCount > 0;

  SmartAlbumRule copyWith({
    String? name,
    SmartAlbumType? type,
    bool? favoritesOnly,
    List<String>? tags,
    bool? matchAllTags,
    String? folderContains,
    String? nameContains,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool clearDateFrom = false,
    bool clearDateTo = false,
    GalleryOrientationFilter? orientation,
    int? minDurationSeconds,
    int? minPixels,
    SmartAlbumLocation? location,
    SmartAlbumSource? source,
  }) =>
      SmartAlbumRule(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        favoritesOnly: favoritesOnly ?? this.favoritesOnly,
        tags: tags ?? this.tags,
        matchAllTags: matchAllTags ?? this.matchAllTags,
        folderContains: folderContains ?? this.folderContains,
        nameContains: nameContains ?? this.nameContains,
        dateFrom: clearDateFrom ? null : (dateFrom ?? this.dateFrom),
        dateTo: clearDateTo ? null : (dateTo ?? this.dateTo),
        orientation: orientation ?? this.orientation,
        minDurationSeconds: minDurationSeconds ?? this.minDurationSeconds,
        minPixels: minPixels ?? this.minPixels,
        location: location ?? this.location,
        source: source ?? this.source,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'favoritesOnly': favoritesOnly,
        'tags': tags,
        'matchAllTags': matchAllTags,
        'folderContains': folderContains,
        'nameContains': nameContains,
        if (dateFrom != null) 'dateFrom': _dayKey(dateFrom!),
        if (dateTo != null) 'dateTo': _dayKey(dateTo!),
        'orientation': orientation.name,
        'minDurationSeconds': minDurationSeconds,
        'minPixels': minPixels,
        'location': location.name,
        'source': source.name,
      };

  static String _dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// فكّ قاعدة واحدة بتسامح: أنواع غلط/قيم عبثية تُسقط أو تُقصّ
  /// بدل أن تُسقط المعرض. يرجع null إن غاب الاسم أو المعرّف.
  static SmartAlbumRule? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = '${raw['id'] ?? ''}'.trim();
    var name = '${raw['name'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (id.isEmpty || name.isEmpty) return null;
    if (name.length > smartAlbumNameMaxLength) {
      name = name.substring(0, smartAlbumNameMaxLength).trimRight();
    }
    T enumOf<T extends Enum>(List<T> values, Object? v, T fallback) =>
        values.where((e) => e.name == v).firstOrNull ?? fallback;
    String textOf(Object? v) {
      var t = '${v ?? ''}'.trim();
      if (t.length > smartAlbumTextRuleMaxLength) {
        t = t.substring(0, smartAlbumTextRuleMaxLength).trimRight();
      }
      return t;
    }

    int nonNegativeInt(Object? v, int max) {
      final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
      return n.clamp(0, max).toInt();
    }

    DateTime? dayOf(Object? v) {
      final parts = '${v ?? ''}'.split('-');
      if (parts.length != 3) return null;
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y == null || m == null || d == null) return null;
      if (y < 1970 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) {
        return null;
      }
      final date = DateTime(y, m, d);
      // DateTime يطوي 31 فبراير لمارس؛ نرفض اليوم غير الحقيقي.
      if (date.month != m || date.day != d) return null;
      return date;
    }

    var from = dayOf(raw['dateFrom']);
    var to = dayOf(raw['dateTo']);
    if (from != null && to != null && from.isAfter(to)) {
      final tmp = from;
      from = to;
      to = tmp;
    }
    final tags = <String>[];
    final seenTags = <String>{};
    if (raw['tags'] is List) {
      for (final v in raw['tags'] as List) {
        if (tags.length >= smartAlbumTagsMax) break;
        final t = cleanGalleryTag('$v');
        if (t.isNotEmpty && seenTags.add(galleryTagKey(t))) tags.add(t);
      }
    }
    return SmartAlbumRule(
      id: id.length > 80 ? id.substring(0, 80) : id,
      name: name,
      type: enumOf(SmartAlbumType.values, raw['type'], SmartAlbumType.all),
      favoritesOnly: raw['favoritesOnly'] == true,
      tags: List<String>.unmodifiable(tags),
      matchAllTags: raw['matchAllTags'] != false,
      folderContains: textOf(raw['folderContains']),
      nameContains: textOf(raw['nameContains']),
      dateFrom: from,
      dateTo: to,
      orientation: enumOf(GalleryOrientationFilter.values, raw['orientation'],
          GalleryOrientationFilter.all),
      minDurationSeconds: nonNegativeInt(raw['minDurationSeconds'], 86400),
      minPixels: nonNegativeInt(raw['minPixels'], 1000000000),
      location: enumOf(
          SmartAlbumLocation.values, raw['location'], SmartAlbumLocation.any),
      source:
          enumOf(SmartAlbumSource.values, raw['source'], SmartAlbumSource.any),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SmartAlbumRule &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.favoritesOnly == favoritesOnly &&
      other.matchAllTags == matchAllTags &&
      other.folderContains == folderContains &&
      other.nameContains == nameContains &&
      other.dateFrom == dateFrom &&
      other.dateTo == dateTo &&
      other.orientation == orientation &&
      other.minDurationSeconds == minDurationSeconds &&
      other.minPixels == minPixels &&
      other.location == location &&
      other.source == source &&
      _listEquals(other.tags, tags);

  @override
  int get hashCode => Object.hash(
        id,
        name,
        type,
        favoritesOnly,
        Object.hashAll(tags),
        matchAllTags,
        folderContains,
        nameContains,
        dateFrom,
        dateTo,
        orientation,
        minDurationSeconds,
        minPixels,
        location,
        source,
      );
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// بيانات أصل كما تحتاجها قواعد الألبوم الذكي فقط — بلا إحداثيات
/// ولا مسار ولا معرّف (الخصوصية بالبناء، مثل GalleryAssetMeta).
class SmartAlbumAssetMeta {
  final GalleryMediaMeta media;

  /// وسوم المستخدم على هذا الأصل بصيغة العرض.
  final List<String> tags;

  /// هل يبلّغ النظام عن موقع لهذا الأصل؟ null = غير معروف
  /// (محجوب أو غير محمّل) ولا يطابق قاعدتي الموقع معًا.
  final bool? hasLocation;

  const SmartAlbumAssetMeta({
    required this.media,
    this.tags = const [],
    this.hasLocation,
  });
}

bool _isScreenshot(String title) {
  final t = title.toLowerCase();
  return t.contains('screenshot') ||
      t.contains('screen_shot') ||
      title.contains('لقطة');
}

/// قيم القاعدة المطبّعة مرة واحدة قبل مسح مكتبة كبيرة، حتى لا
/// تُعاد تطبيع نصوص القاعدة ووسومها مع كل أصل.
class _PreparedRule {
  final SmartAlbumRule rule;
  final List<String> tagKeys;
  final String folderNeedle;
  final String nameNeedle;
  _PreparedRule(this.rule)
      : tagKeys = rule.tags.map(galleryTagKey).toList(),
        folderNeedle = normalizeGalleryText(rule.folderContains),
        nameNeedle = normalizeGalleryText(rule.nameContains);
}

/// هل يطابق الأصل كل قواعد الألبوم المفعّلة؟ مقارنة النصوص مطبّعة
/// عربيًا (بلا همزات/تشكيل) مثل بحث المعرض ووسومه.
bool smartAlbumMatches(SmartAlbumRule rule, SmartAlbumAssetMeta meta) =>
    _matchesPrepared(_PreparedRule(rule), meta);

bool _matchesPrepared(_PreparedRule prepared, SmartAlbumAssetMeta meta) {
  final rule = prepared.rule;
  final m = meta.media;
  switch (rule.type) {
    case SmartAlbumType.image:
      if (m.isVideo) return false;
    case SmartAlbumType.video:
      if (!m.isVideo) return false;
    case SmartAlbumType.all:
      break;
  }
  if (rule.favoritesOnly && !m.isFavorite) return false;
  if (rule.tags.isNotEmpty) {
    final have = meta.tags.map(galleryTagKey).toSet();
    final want = prepared.tagKeys;
    final ok =
        rule.matchAllTags ? want.every(have.contains) : want.any(have.contains);
    if (!ok) return false;
  }
  if (prepared.folderNeedle.isNotEmpty &&
      !normalizeGalleryText(m.folder).contains(prepared.folderNeedle)) {
    return false;
  }
  if (prepared.nameNeedle.isNotEmpty &&
      !normalizeGalleryText(m.title).contains(prepared.nameNeedle)) {
    return false;
  }
  final day = DateTime(m.created.year, m.created.month, m.created.day);
  if (rule.dateFrom != null) {
    final from =
        DateTime(rule.dateFrom!.year, rule.dateFrom!.month, rule.dateFrom!.day);
    if (day.isBefore(from)) return false;
  }
  if (rule.dateTo != null) {
    final to =
        DateTime(rule.dateTo!.year, rule.dateTo!.month, rule.dateTo!.day);
    if (day.isAfter(to)) return false;
  }
  if (rule.orientation != GalleryOrientationFilter.all &&
      m.orientation != rule.orientation) {
    return false;
  }
  if (rule.minDurationSeconds > 0 &&
      m.durationSeconds < rule.minDurationSeconds) {
    return false;
  }
  if (rule.minPixels > 0 && m.pixels < rule.minPixels) return false;
  switch (rule.location) {
    case SmartAlbumLocation.withLocation:
      if (meta.hasLocation != true) return false;
    case SmartAlbumLocation.withoutLocation:
      if (meta.hasLocation != false) return false;
    case SmartAlbumLocation.any:
      break;
  }
  switch (rule.source) {
    case SmartAlbumSource.screenshot:
      if (_isScreenshot(m.title) == false) return false;
    case SmartAlbumSource.thalabEdit:
      if (!m.title.startsWith('Thalab_')) return false;
    case SmartAlbumSource.any:
      break;
  }
  return true;
}

/// أعضاء الألبوم من أي قائمة عبر محوّل بيانات، بترتيب القائمة
/// الأصلي (الشاشة تفرض ترتيب الشبكة بعدها مثل بقية الفئات).
List<T> smartAlbumMembers<T>(
  SmartAlbumRule rule,
  List<T> items,
  SmartAlbumAssetMeta Function(T) metaOf,
) {
  final prepared = _PreparedRule(rule);
  return [
    for (final item in items)
      if (_matchesPrepared(prepared, metaOf(item))) item,
  ];
}

/// مجموعة ألبومات المستخدم الذكية. غير قابلة للتعديل من الخارج؛
/// كل عملية ترجع نسخة جديدة حتى تبقى حالة الشاشة واضحة.
class SmartAlbums {
  final List<SmartAlbumRule> albums;

  const SmartAlbums._(this.albums);

  static const SmartAlbums empty = SmartAlbums._(<SmartAlbumRule>[]);

  bool get isEmpty => albums.isEmpty;
  int get length => albums.length;

  SmartAlbumRule? byId(String? id) =>
      albums.where((a) => a.id == id).firstOrNull;

  /// فكّ التخزين/النسخة المستوردة بتسامح: JSON فاسد أو قاعدة
  /// بلا اسم تُسقط، والمعرّفات المكررة تُستبعد لاحقًا (الأول يبقى).
  factory SmartAlbums.decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return empty;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return empty;
    }
    if (decoded is! List) return empty;
    final out = <SmartAlbumRule>[];
    final seenIds = <String>{};
    for (final entry in decoded) {
      if (out.length >= smartAlbumsMax) break;
      final rule = SmartAlbumRule.fromJson(entry);
      if (rule == null || !seenIds.add(rule.id)) continue;
      out.add(rule);
    }
    return SmartAlbums._(List<SmartAlbumRule>.unmodifiable(out));
  }

  String encode() => jsonEncode([for (final a in albums) a.toJson()]);

  /// إنشاء أو تحديث بالمعرّف. الجديد يُضاف في الآخر (ترتيب إنشاء
  /// المستخدم)، والمحدَّث يبقى في مكانه. عند بلوغ الحد يُرفض
  /// الجديد وترجع النسخة نفسها لتعلن الواجهة ذلك.
  SmartAlbums upsert(SmartAlbumRule rule) {
    final idx = albums.indexWhere((a) => a.id == rule.id);
    if (idx < 0 && albums.length >= smartAlbumsMax) return this;
    final next = List<SmartAlbumRule>.of(albums);
    if (idx < 0) {
      next.add(rule);
    } else {
      next[idx] = rule;
    }
    return SmartAlbums._(List<SmartAlbumRule>.unmodifiable(next));
  }

  SmartAlbums remove(String id) {
    if (byId(id) == null) return this;
    return SmartAlbums._(List<SmartAlbumRule>.unmodifiable(
      albums.where((a) => a.id != id),
    ));
  }
}

/// معرّف ألبوم جديد: وقت الإنشاء + عدّاد داخل الجلسة، بلا أي
/// علاقة بمعرّفات الأصول أو الجهاز.
int _smartAlbumSeq = 0;
String newSmartAlbumId({DateTime? now}) {
  _smartAlbumSeq++;
  final t = (now ?? DateTime.now()).microsecondsSinceEpoch;
  return 'smart_${t}_$_smartAlbumSeq';
}
