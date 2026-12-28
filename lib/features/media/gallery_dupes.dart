import 'gallery_organize.dart';

/// إكمال المكررات والذكريات: مراجعة مجموعة-مجموعة وتحقق اختياري
/// بالحجم وبصمة عينة، وأقسام ذكريات بحسب السنة. منطق نقي بلا
/// photo_manager ولا قراءة ملفات — الشاشة تجلب الأدلة وتمّررها هنا.
///
/// الصدق في التسمية مقصود:
/// - الكشف الأولي (gallery_organize) بيانات وصفية فقط = «محتملة».
/// - التحقق الاختياري يقرأ — بضغطة المستخدم وعلى المرشحات فقط —
///   الحجم الدقيق وبصمة عينات من أول الملف ووسطه وآخره، لا الملف
///   كله. تطابق الحجم والعينة يجعل التطابق «على الأرجح» لا يقينًا،
///   فلا حذف تلقائي أبدًا: أقصى ما يفعله الزر تحديدُ الزائد، والحذف
///   يمر بتأكيد المستخدم ثم سلة النظام القابلة للاستعادة.
/// - اختلاف الحجم أو العينة دليل اختلاف حقيقي، فيُعطَّل زر تحديد
///   الزائد لتلك المجموعة (يبقى التحديد اليدوي ممكنًا من الشبكة).

/// حجم عينة واحدة من الملف عند التحقق (أول/وسط/آخر).
const int galleryDupSampleBytes = 64 * 1024;

/// دليل تحقق أصل واحد: حجمه الدقيق وبصمة عيناته وختم تعديله
/// (الحجم + وقت تعديل الملف لحظة القراءة). لا محتوى يُحفظ —
/// البصمة رقم لا يمكن عكسه لصورة، ولا تُخزَّن أصلًا (ذاكرة الشاشة).
///
/// الختم هو ما يُبطل الدليل (GAL-19): ملف تغيّر بعد التحقق — من
/// محرر خارجي مثلًا — لا يبقى حكمه «متطابق على الأرجح» صالحًا
/// لتحديد زائد قد يُحذف. [modifiedMillis] صفر يعني ختمًا غير
/// معروف، ودليل كهذا لا يُعد صالحًا أبدًا فيُعاد التحقق منه.
class GalleryDupEvidence {
  final int sizeBytes;
  final String fingerprint;

  /// وقت تعديل الملف (millisecondsSinceEpoch) لحظة قراءة العينة.
  final int modifiedMillis;
  const GalleryDupEvidence(
    this.sizeBytes,
    this.fingerprint, [
    this.modifiedMillis = 0,
  ]);
}

/// هل ما زال [evidence] يصف الملف الحالي؟ يلزم تطابق الحجم ووقت
/// التعديل معًا؛ اختلاف أيٍّ منهما — أو ختم مجهول — يُبطل الدليل.
bool galleryDupEvidenceIsCurrent(
  GalleryDupEvidence evidence, {
  required int sizeBytes,
  required int modifiedMillis,
}) =>
    evidence.modifiedMillis != 0 &&
    evidence.sizeBytes == sizeBytes &&
    evidence.modifiedMillis == modifiedMillis;

/// مطابقة ختم الدليل لثانية تعديل MediaStore (DATE_MODIFIED
/// بالثواني، وهي ما يعرفه AssetEntity بلا قراءة ملف): اختلاف
/// الثانية يعني أن الملف تغيّر منذ التحقق فيُسقط الدليل عند
/// إعادة تحميل المعرض. غياب الثانية (null/صفر) يُبطل أيضًا —
/// الاتجاه الآمن إعادةُ التحقق لا حكمٌ بائت. حدّ صادق: تعديل
/// داخل الثانية نفسها وبالحجم نفسه لا تلتقطه هذه المطابقة،
/// ويلتقطه ختم الميلي ثانية عند إعادة التحقق الصريحة.
bool galleryDupEvidenceMatchesSecond(
  GalleryDupEvidence evidence,
  int? modifiedSecond,
) =>
    evidence.modifiedMillis != 0 &&
    modifiedSecond != null &&
    modifiedSecond != 0 &&
    evidence.modifiedMillis ~/ 1000 == modifiedSecond;

/// حكم مجموعة بعد التحقق (أو قبله).
enum GalleryDupVerdict {
  /// لم يُتحقق بعد (أو تحقق جزئي بلا دليل اختلاف).
  unverified,

  /// كل الأحجام متساوية وكل بصمات العينة متطابقة: تطابق على الأرجح.
  sameSizeAndSample,

  /// حجم واحد على الأقل مختلف: ليست نسخًا متطابقة.
  differentSize,

  /// الأحجام متساوية لكن عينة واحدة على الأقل مختلفة.
  differentSample,

  /// تعذّرت قراءة أصل واحد على الأقل فلا حكم.
  unreadable,
}

/// نطاقات العينة [بداية، نهاية) لملف بحجم [sizeBytes]: أول ووسط وآخر
/// [galleryDupSampleBytes]، مدمجة عند التداخل ومرتبة. ملف صغير يُقرأ
/// كله كنطاق واحد — عندها البصمة بصمة محتوى كامل فعلًا، لكن الواجهة
/// تبقى على تسمية «عينة» حتى لا يتغير المعنى بحسب الحجم.
List<(int, int)> galleryDupSampleRanges(int sizeBytes) {
  if (sizeBytes <= 0) return const [];
  const s = galleryDupSampleBytes;
  if (sizeBytes <= s * 3) return [(0, sizeBytes)];
  final mid = (sizeBytes - s) ~/ 2;
  return [(0, s), (mid, mid + s), (sizeBytes - s, sizeBytes)];
}

/// بصمة FNV-1a ‏64-بت لعينات ملف مع حجمه، بصيغة سداسية ثابتة الطول.
/// ليست بصمة تشفيرية ولا تُقدَّم كذلك: غرضها مقارنة نسخ مرشحة
/// أصلًا بالبيانات الوصفية، وتصادمها العرضي شبه مستحيل عمليًا هنا،
/// ومع ذلك يبقى الحكم «على الأرجح» والحذف بيد المستخدم.
String galleryDupFingerprint(int sizeBytes, List<List<int>> chunks) {
  // FNV-1a 64: offset basis وprime، والحساب modulo 2^64 بقناع صريح
  // لأن أعداد Dart الصحيحة 64-بت موقّعة على المنصات الأصلية.
  var hash = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  const mask = 0xFFFFFFFFFFFFFFFF;
  void mix(int byte) {
    hash ^= byte & 0xFF;
    hash = (hash * prime) & mask;
  }

  // الحجم داخل البصمة حتى لا تتساوى عينات ملفين مختلفي الحجم صدفة.
  for (var i = 0; i < 8; i++) {
    mix(sizeBytes >> (i * 8));
  }
  for (final chunk in chunks) {
    for (final byte in chunk) {
      mix(byte);
    }
    mix(0xFF); // فاصل نطاقات: حدود العينات جزء من البصمة
  }
  // نصفان 32-بت: toUnsigned(64) يبقي الإشارة على المنصات الأصلية.
  final hi = (hash >> 32) & 0xFFFFFFFF;
  final lo = hash & 0xFFFFFFFF;
  return hi.toRadixString(16).padLeft(8, '0') +
      lo.toRadixString(16).padLeft(8, '0');
}

/// حكم مجموعة من أدلة أعضائها. [evidence] بمعرّف الأصل؛ غياب معرّف
/// يعني لم يُقرأ بعد، ووجوده في [unreadableIds] يعني تعذّرت قراءته.
/// دليل الاختلاف (حجم/عينة) يتقدم على النقص: اختلاف مثبت لا يلغيه
/// عضو لم يُقرأ.
GalleryDupVerdict assessGalleryDupGroup(
  List<String> ids,
  Map<String, GalleryDupEvidence> evidence, {
  Set<String> unreadableIds = const {},
}) {
  final known = <GalleryDupEvidence>[];
  var missing = false;
  var unreadable = false;
  for (final id in ids) {
    final e = evidence[id];
    if (e != null) {
      known.add(e);
    } else if (unreadableIds.contains(id)) {
      unreadable = true;
    } else {
      missing = true;
    }
  }
  if (known.length >= 2) {
    final size = known.first.sizeBytes;
    if (known.any((e) => e.sizeBytes != size)) {
      return GalleryDupVerdict.differentSize;
    }
    final fp = known.first.fingerprint;
    if (known.any((e) => e.fingerprint != fp)) {
      return GalleryDupVerdict.differentSample;
    }
  }
  if (unreadable) return GalleryDupVerdict.unreadable;
  if (missing || known.length < 2) return GalleryDupVerdict.unverified;
  return GalleryDupVerdict.sameSizeAndSample;
}

/// تأكيد مرشحي الحجم (GAL-18) ببصمة عينة المحتوى قبل عرضهم
/// مكررات: داخل كل مجموعة مرشحة يُجمَّع من تطابق حجم دليله
/// وبصمته فعلًا، فالمختلف المحتوى (ولو تساوى حجمه وأبعاده)
/// يخرج، ومن لم تُقرأ عينته لا يدخل مجموعة معروضة أصلًا.
/// التجميع بحجم الدليل لا حجم المسح: ملف تغيّر بين المسح
/// والقراءة يُحكم عليه بما قُرئ فعلًا. الحكم يبقى «على الأرجح»
/// (عينة لا محتوى كامل) ولا حذف تلقائي أبدًا.
List<GalleryDuplicateGroup> confirmedGallerySizeDuplicates(
  List<GalleryDuplicateGroup> candidates,
  Map<String, GalleryDupEvidence> evidence,
) {
  final out = <GalleryDuplicateGroup>[];
  for (final group in candidates) {
    final byFingerprint = <String, List<GalleryAssetMeta>>{};
    for (final item in group.items) {
      final e = evidence[item.id];
      if (e == null || e.sizeBytes <= 0) continue;
      byFingerprint
          .putIfAbsent('${e.sizeBytes}|${e.fingerprint}', () => [])
          .add(item);
    }
    for (final items in byFingerprint.values) {
      if (items.length < 2) continue;
      out.add(
        GalleryDuplicateGroup(
          List<GalleryAssetMeta>.of(items)
            ..sort((a, b) => a.created.compareTo(b.created)),
          GalleryDuplicateReason.sameSizeAndDimensions,
        ),
      );
    }
  }
  return out;
}

/// دمج مجموعات العرض: المؤكدة بالحجم والعينة أولًا (أقوى دليلًا)،
/// ثم الوصفية المحتملة بعد إخراج ما ظهر مؤكدًا — لا أصل في
/// مجموعتين، ومجموعة وصفية بقي منها عنصر واحد تسقط.
List<GalleryDuplicateGroup> mergeGalleryDuplicateGroups({
  required List<GalleryDuplicateGroup> descriptive,
  required List<GalleryDuplicateGroup> confirmedSize,
}) {
  final claimed = <String>{};
  final out = <GalleryDuplicateGroup>[];
  for (final group in confirmedSize) {
    final items = [
      for (final item in group.items)
        if (claimed.add(item.id)) item,
    ];
    if (items.length >= 2) {
      out.add(GalleryDuplicateGroup(items, group.reason));
    }
  }
  for (final group in descriptive) {
    final items = [
      for (final item in group.items)
        if (!claimed.contains(item.id)) item,
    ];
    if (items.length >= 2) {
      claimed.addAll(items.map((e) => e.id));
      out.add(GalleryDuplicateGroup(items, group.reason));
    }
  }
  return out;
}

/// من يُبقى ومن هو «الزائد» المقترح للتحديد — اقتراح لا قرار:
/// المفضلة محمية دائمًا (لا تُقترح أبدًا)، والمُبقى مفضلة إن وجدت
/// وإلا الأقدم إنشاءً (الأصل غالبًا)، والتعادل بالاسم ثم المعرّف
/// حتى لا يتقلب الاقتراح بين إعادة بناء وأخرى.
class GalleryDupKeepPlan {
  final String keepId;

  /// هل المُبقى مفضلة (لشرح السبب في الواجهة بصدق).
  final bool keepIsFavorite;

  /// الزائد المقترح تحديده — لا يشمل أي مفضلة أبدًا.
  final List<String> extraIds;
  const GalleryDupKeepPlan(this.keepId, this.keepIsFavorite, this.extraIds);
}

GalleryDupKeepPlan galleryDupKeepPlan(
  List<GalleryAssetMeta> items,
  Set<String> favoriteIds,
) {
  final sorted = List<GalleryAssetMeta>.of(items)
    ..sort((a, b) {
      final byDate = a.created.compareTo(b.created);
      if (byDate != 0) return byDate;
      // الاسم الأقصر أولًا: الأصل قبل «(1)»/«copy» عند تعادل اللحظة
      final byLength = a.title.length.compareTo(b.title.length);
      if (byLength != 0) return byLength;
      final byTitle = a.title.compareTo(b.title);
      if (byTitle != 0) return byTitle;
      return a.id.compareTo(b.id);
    });
  final keep = sorted.firstWhere(
    (a) => favoriteIds.contains(a.id),
    orElse: () => sorted.first,
  );
  return GalleryDupKeepPlan(keep.id, favoriteIds.contains(keep.id), [
    for (final a in sorted)
      if (a.id != keep.id && !favoriteIds.contains(a.id)) a.id,
  ]);
}

/// تقدير ما يتحرر لو نُقل زائد المجموعات المتحقق منها للسلة —
/// مجموعات [GalleryDupVerdict.sameSizeAndSample] فقط: المثبت اختلافها
/// لا تدخل أصلًا، وغير المتحقق منها لا يُدّعى تحريرها. من أحجام
/// معروفة فقط؛ أصل بلا حجم معروف لا يُخمَّن له رقم. يرجع null إن
/// لم يُعرف حجم أي زائد، حتى تعرض الواجهة لا شيء بدل صفر كاذب.
int? galleryDupReclaimableBytes(
  List<({GalleryDupKeepPlan plan, GalleryDupVerdict verdict})> groups,
  Map<String, GalleryDupEvidence> evidence,
) {
  var total = 0;
  var any = false;
  for (final group in groups) {
    if (group.verdict != GalleryDupVerdict.sameSizeAndSample) continue;
    for (final id in group.plan.extraIds) {
      final e = evidence[id];
      if (e == null) continue;
      total += e.sizeBytes;
      any = true;
    }
  }
  return any ? total : null;
}

// ───────────────────────── أقسام الذكريات ─────────────────────────

/// قسم ذكريات سنة واحدة: «قبل سنة — 13 ديسمبر 2025».
class GalleryMemorySection {
  final int yearsAgo;
  final int year;

  /// أحدث عنصر في القسم، لصياغة تاريخ العنوان.
  final DateTime anchor;
  final List<GalleryAssetMeta> items;
  const GalleryMemorySection(this.yearsAgo, this.year, this.anchor, this.items);
}

/// تجميع ذكريات «في مثل هذا اليوم» بحسب سنة الإنشاء، الأقرب أولًا
/// (قبل سنة ثم سنتين...) وداخل السنة الأحدث أولًا. الإدخال من
/// [galleryMemoriesOnThisDay] أصلًا مرتب، لكن التجميع لا يفترض ذلك.
List<GalleryMemorySection> groupGalleryMemoriesByYear(
  List<GalleryAssetMeta> memories, {
  required DateTime today,
}) {
  final byYear = <int, List<GalleryAssetMeta>>{};
  for (final m in memories) {
    byYear.putIfAbsent(m.created.year, () => []).add(m);
  }
  final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final year in years)
      () {
        final items = byYear[year]!
          ..sort((a, b) => b.created.compareTo(a.created));
        return GalleryMemorySection(
          galleryMemoryYearsAgo(items.first.created, today),
          year,
          items.first.created,
          items,
        );
      }(),
  ];
}
