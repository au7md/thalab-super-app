import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gallery_organize.dart';
import 'media_thumb_cache.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// سلة محذوفات المعرض: نقل لسلة نظام أندرويد (MediaStore trash، أندرويد 11+)
/// بدل الحذف النهائي الفوري، مع استعادة وحذف نهائي صريح من شاشة السلة.
///
/// لماذا سجل محلي؟ العناصر المنقولة للسلة تختفي من استعلامات MediaStore
/// العادية فلا يمكن إعادة جلبها، لكن `restoreFromTrash`/`deleteWithIds`
/// يحتاجان المعرّفات (ونوع الوسيط) فقط. نحفظ إذن سجلًا صغيرًا لكل عنصر
/// نقلناه نحن فعلًا، ونعيد بناء AssetEntity من السجل عند الاستعادة/الحذف.
///
/// GAL-15 — السجل يُكتب «معلّقًا» (pending) قبل طلب نقل النظام لا بعده:
/// الكتابة بعد النقل كانت تضيع لو قُتل التطبيق أو فشلت الكتابة أو غادرت
/// الشاشة بينهما، فيبقى العنصر في سلة النظام بلا سجل استعادة عندنا.
/// بعد رد النظام: الناجح يُؤكَّد، والباقي (رفض موافقة/فشل جزئي) يُنظَّف
/// معلّقه، والاستثناء يتراجع عن المعلّق كله. معلّق نجا من قتل التطبيق
/// يُسترد عند فتح شاشة السلة بفحص MediaStore (انظر recoverPending).
///
/// حدود صادقة:
/// - السلة هنا تعرض ما نقله الثعلب فقط؛ ما حُذف من تطبيقات أخرى لا يظهر.
/// - نظام أندرويد يحذف عناصر السلة نهائيًا بعد نحو 30 يومًا (قد تختلف
///   المدة باختلاف الجهاز)؛ بعدها يصبح السجل بلا عنصر، فيُتاح «نسيان
///   السجل» الذي لا يمس أي ملف.
/// - لا حذف صامت أبدًا: النقل والاستعادة والحذف النهائي تمر بحوار موافقة
///   النظام (ما لم يمنح المستخدم صلاحية إدارة الوسائط)، ولا نعلن نجاح
///   إلا للمعرّفات التي أعادها النظام فعلًا.
///
/// النسخ الاحتياطي: المفتاح مستثنى صراحة في backup_prefs (معرّفات
/// MediaStore وأسماء ملفات خاصة بهذا الجهاز؛ على جهاز آخر قد تصطدم
/// المعرّفات بوسائط مختلفة تمامًا فتكون الاستعادة خطرة).
const String galleryTrashKey = 'gallery_trash_records_v1';

/// أدنى SDK لسلة MediaStore: `IS_TRASHED` و`createTrashRequest`
/// من API 30 (Android 11)، و`moveToTrash` في photo_manager يرفض
/// ما تحتها. تحت 30 لا يُعرض خيار السلة أصلًا (GAL-16) بدل أن
/// يختاره المستخدم فيفشل النقل.
const int galleryTrashMinSdk = 30;

/// هل يُعرض خيار «نقل إلى السلة»؟ Android وSDK معروف من 30 فأعلى
/// فقط؛ SDK مجهول = مخفي، فلا نعد بما لا نعرفه.
bool galleryTrashSupported({required bool isAndroid, required int? sdkInt}) =>
    isAndroid && sdkInt != null && sdkInt >= galleryTrashMinSdk;

/// SDK الجهاز من الأصلي (`Build.VERSION.SDK_INT` عبر قناة
/// media_tools القائمة)؛ نص نسخة النظام في Dart غير صالح
/// للتحليل رسميًا فلا يُبنى عليه قرار. أي غياب/خطأ = null.
Future<int?> galleryAndroidSdkInt() async {
  try {
    final raw = await const MethodChannel('com.au7md.thalab_app/media_tools')
        .invokeMethod<Object?>('sdkInt');
    return raw is num ? raw.toInt() : null;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// مفتاح معرّفات المفضلة (نفس مفتاح شاشة المعرض والعارض).
const String galleryFavoriteIdsKey = 'gallery_favorite_ids';

/// تنظيف ما بعد الحذف النهائي وحده — مشترك بين حذف المعرض المباشر
/// وحذف شاشة السلة، فلا يبقى أثر لعنصر مات فعلًا: مصغّراته من
/// الكاش، ووسومه، ومفضلته، وموضع استئناف فيديوه
/// (`video_pos_<id>`: تركه كان يكدّس مفاتيح يتيمة بلا حد، وقد
/// يرث فيديو جديد أُعيد استعمال معرّفه موضعًا لا يخصه).
/// النقل للسلة لا يناديه: الاستعادة يجب أن تعيد العنصر بتنظيمه كاملًا.
Future<void> cleanupDeletedForever(Iterable<String> ids) async {
  final done = ids.where((id) => id.isNotEmpty).toSet();
  if (done.isEmpty) return;
  for (final id in done) {
    ThumbCache.instance.invalidate(id);
  }
  final prefs = await SharedPreferences.getInstance();
  for (final id in done) {
    await prefs.remove('video_pos_$id');
  }
  final favs = (prefs.getStringList(galleryFavoriteIdsKey) ?? const [])
      .where((id) => !done.contains(id))
      .toList();
  await prefs.setStringList(galleryFavoriteIdsKey, favs);
  final tags = GalleryTags.decode(prefs.getString(galleryTagsPrefsKey))
      .forgetAssets(done);
  await prefs.setString(galleryTagsPrefsKey, tags.encode());
}

/// مدة احتفاظ نظام أندرويد المعتادة بعناصر السلة (تقريبية، للعرض فقط).
const int galleryTrashRetentionDays = 30;

/// سجل عنصر واحد في سلة النظام نقله الثعلب.
class TrashRecord {
  final String id;
  final int typeInt;
  final String title;
  final int width;
  final int height;
  final int durationSec;
  final int? createDateSecond;
  final int trashedAtMs;

  /// GAL-15: سجل كُتب قبل طلب نقل النظام ولم يُؤكَّد بعد. المؤكد
  /// (false) هو الأصل؛ المعلّق لا يبقى إلا لو انقطع العمل بين
  /// الكتابة ورد النظام، فيُسترد عند فتح السلة.
  final bool pending;

  const TrashRecord({
    required this.id,
    required this.typeInt,
    required this.title,
    this.width = 0,
    this.height = 0,
    this.durationSec = 0,
    this.createDateSecond,
    required this.trashedAtMs,
    this.pending = false,
  });

  factory TrashRecord.fromAsset(
    AssetEntity asset,
    DateTime now, {
    bool pending = false,
  }) => TrashRecord(
    id: asset.id,
    typeInt: asset.typeInt,
    title: asset.title ?? '',
    width: asset.width,
    height: asset.height,
    durationSec: asset.duration,
    createDateSecond: asset.createDateSecond,
    trashedAtMs: now.millisecondsSinceEpoch,
    pending: pending,
  );

  TrashRecord copyWith({bool? pending, int? trashedAtMs}) => TrashRecord(
    id: id,
    typeInt: typeInt,
    title: title,
    width: width,
    height: height,
    durationSec: durationSec,
    createDateSecond: createDateSecond,
    trashedAtMs: trashedAtMs ?? this.trashedAtMs,
    pending: pending ?? this.pending,
  );

  bool get isVideo => typeInt == AssetType.video.index;
  bool get isImage => typeInt == AssetType.image.index;

  DateTime get trashedAt => DateTime.fromMillisecondsSinceEpoch(trashedAtMs);

  /// أيام كاملة منذ النقل للسلة (لا تقل عن صفر لو ساعة الجهاز رجعت).
  int daysInTrash(DateTime now) {
    final d = now.difference(trashedAt).inDays;
    return d < 0 ? 0 : d;
  }

  /// تقدير الأيام المتبقية قبل حذف النظام النهائي (للعرض التحذيري فقط).
  int estimatedDaysLeft(DateTime now) {
    final left = galleryTrashRetentionDays - daysInTrash(now);
    return left < 0 ? 0 : left;
  }

  /// إعادة بناء كيان يكفي لعمليات السلة (النظام يحتاج المعرّف والنوع).
  AssetEntity toAsset() => AssetEntity(
    id: id,
    typeInt: typeInt,
    width: width,
    height: height,
    duration: durationSec,
    title: title.isEmpty ? null : title,
    createDateSecond: createDateSecond,
    isTrashed: true,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': typeInt,
    'title': title,
    'w': width,
    'h': height,
    'dur': durationSec,
    if (createDateSecond != null) 'created': createDateSecond,
    'trashedAt': trashedAtMs,
    if (pending) 'pending': true,
  };

  /// فك متسامح: أي سجل مشوّه يُرفض وحده ولا يوقع باقي السلة.
  static TrashRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    int asInt(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;
    final trashedAt = asInt(raw['trashedAt'], -1);
    if (trashedAt < 0) return null;
    final created = raw['created'];
    return TrashRecord(
      id: id,
      typeInt: asInt(raw['type'], AssetType.image.index),
      title: raw['title'] is String ? raw['title'] as String : '',
      width: asInt(raw['w']),
      height: asInt(raw['h']),
      durationSec: asInt(raw['dur']),
      createDateSecond: created is num ? created.toInt() : null,
      trashedAtMs: trashedAt,
      // سجلات ما قبل GAL-15 بلا علم = مؤكدة كما كانت.
      pending: raw['pending'] == true,
    );
  }
}

String encodeTrashRecords(List<TrashRecord> records) =>
    jsonEncode(records.map((r) => r.toJson()).toList());

/// فك متسامح: نص تالف = سلة فارغة، سجلات مشوّهة تُتخطى، والتكرار
/// بالمعرّف يُحسم للأحدث نقلًا — إلا أن المؤكد يغلب المعلّق دائمًا
/// فلا يُنزَّل سجل ثبت نقله بمعلّق أحدث. الناتج مرتب الأحدث أولًا.
List<TrashRecord> decodeTrashRecords(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  Object? parsed;
  try {
    parsed = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'media:trash-decode', raw: raw);
    ErrorLog.instance.record(
      'media: trash JSON unreadable',
      StackTrace.current,
      kind: 'media',
      where: 'media:trash-decode',
      errorType: '${e.runtimeType}',
    );
    return const [];
  }
  if (parsed is! List) return const [];
  final byId = <String, TrashRecord>{};
  for (final entry in parsed) {
    final record = TrashRecord.fromJson(entry);
    if (record == null) continue;
    final existing = byId[record.id];
    if (existing == null ||
        (existing.pending && !record.pending) ||
        (existing.pending == record.pending &&
            record.trashedAtMs >= existing.trashedAtMs)) {
      byId[record.id] = record;
    }
  }
  final out = byId.values.toList()
    ..sort((a, b) => b.trashedAtMs.compareTo(a.trashedAtMs));
  return out;
}

/// دمج سجلات جديدة فوق الموجودة (الأحدث يفوز عند تكرار المعرّف).
List<TrashRecord> mergeTrashRecords(
  List<TrashRecord> existing,
  List<TrashRecord> added,
) => decodeTrashRecords(
  encodeTrashRecords(<TrashRecord>[...existing, ...added]),
);

List<TrashRecord> removeTrashRecords(
  List<TrashRecord> records,
  Iterable<String> ids,
) {
  final drop = ids.toSet();
  return records.where((r) => !drop.contains(r.id)).toList();
}

/// نتيجة عملية جماعية بصدق: ما نجح فعلًا وما بقي، من قوائم المعرّفات.
/// النظام يعيد فقط معرّفات النجاح؛ رفض الموافقة أو فشل جزئي يظهر هنا
/// كباقٍ لا يُخفى ولا يُعلن نجاحه.
class BulkOutcome {
  final List<String> requestedIds;
  final List<String> doneIds;
  final List<String> remainingIds;

  const BulkOutcome(this.requestedIds, this.doneIds, this.remainingIds);

  int get requested => requestedIds.length;
  int get done => doneIds.length;
  int get remaining => remainingIds.length;
  bool get allDone => remainingIds.isEmpty && requestedIds.isNotEmpty;
  bool get noneDone => doneIds.isEmpty;
  bool get partial => doneIds.isNotEmpty && remainingIds.isNotEmpty;
}

/// تجميع نتيجة عملية جماعية: تكرارات تُزال، ونجاحات غير مطلوبة تُتجاهل.
BulkOutcome bulkOutcome(List<String> requested, List<String> done) {
  final req = <String>[];
  final seen = <String>{};
  for (final id in requested) {
    if (seen.add(id)) req.add(id);
  }
  final doneSet = done.toSet().intersection(seen);
  return BulkOutcome(
    req,
    req.where(doneSet.contains).toList(),
    req.where((id) => !doneSet.contains(id)).toList(),
  );
}

/// مخزن سجلات السلة في SharedPreferences (مفتاح واحد، مستثنى من النسخ).
class GalleryTrashStore {
  const GalleryTrashStore();

  Future<List<TrashRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decodeTrashRecords(prefs.getString(galleryTrashKey));
  }

  Future<void> save(List<TrashRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    // نتيجة الكتابة تُحترم: رفض التخزين (false) كان يمر
    // صامتًا فيُنقل العنصر لسلة النظام بلا سجل معلّق، وهو
    // عكس ضمان GAL-15 المعلن. الرمي يجعل addPending يفشل
    // قبل طلب النظام، وباقي المستدعين يرون الفشل صراحة.
    final ok = records.isEmpty
        ? await prefs.remove(galleryTrashKey)
        : await prefs.setString(galleryTrashKey, encodeTrashRecords(records));
    if (!ok) {
      throw StateError('gallery trash records save rejected');
    }
  }

  Future<List<TrashRecord>> add(List<TrashRecord> added) async {
    final merged = mergeTrashRecords(await load(), added);
    await save(merged);
    return merged;
  }

  Future<List<TrashRecord>> removeIds(Iterable<String> ids) async {
    final kept = removeTrashRecords(await load(), ids);
    await save(kept);
    return kept;
  }

  /// GAL-15: كتابة السجل المعلّق قبل طلب نقل النظام. مؤكد سابق
  /// لنفس المعرّف لا يُنزَّل لمعلّق (حسم الفك يضمنه).
  Future<List<TrashRecord>> addPending(List<TrashRecord> records) =>
      add(records.map((r) => r.copyWith(pending: true)).toList());

  /// GAL-15: حسم المعلّق بعد رد النظام — الناجح يُؤكَّد (ويُدرج
  /// مؤكدًا من السجل لو غاب لسبب ما)، والباقي يُحذف معلّقه وحده؛
  /// مؤكد سابق لا يُمس في الحالتين.
  Future<List<TrashRecord>> settlePending(
    List<TrashRecord> journal,
    BulkOutcome outcome, {
    DateTime? now,
  }) async {
    final done = outcome.doneIds.toSet();
    final remaining = outcome.remainingIds.toSet();
    final settledAtMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final out = <TrashRecord>[];
    final seen = <String>{};
    for (final record in await load()) {
      seen.add(record.id);
      if (!record.pending) {
        out.add(record);
      } else if (done.contains(record.id)) {
        out.add(record.copyWith(pending: false, trashedAtMs: settledAtMs));
      } else if (!remaining.contains(record.id)) {
        out.add(record);
      }
      // معلّق باقٍ (رفض/فشل جزئي): يُنظَّف فلا يظهر في السلة وهمًا.
    }
    for (final record in journal) {
      if (done.contains(record.id) && !seen.contains(record.id)) {
        out.add(record.copyWith(pending: false, trashedAtMs: settledAtMs));
      }
    }
    final sorted = decodeTrashRecords(encodeTrashRecords(out));
    await save(sorted);
    return sorted;
  }

  /// GAL-15: تراجع عن المعلّق وحده عند استثناء النقل؛ مؤكد سابق
  /// لنفس المعرّف يبقى كما هو.
  Future<List<TrashRecord>> rollbackPending(Iterable<String> ids) async {
    final drop = ids.toSet();
    final kept = (await load())
        .where((r) => !(r.pending && drop.contains(r.id)))
        .toList();
    await save(kept);
    return kept;
  }

  /// GAL-15: استرداد معلّق نجا من انقطاع (قتل التطبيق أثناء حوار
  /// النظام أو بعده قبل التأكيد). [isTrashedLookup] يعيد: true =
  /// في سلة النظام فعلًا فيُؤكَّد، false = حيّ غير منقول (الرفض
  /// سبق القتل) فيُحذف معلّقه فلا يتكرر في المعرض والسلة، null =
  /// غير موجود/مجهول (منقول مخفي، أو حذفه النظام نهائيًا، أو وصول
  /// محدود) فيُؤكَّد ويبقى «نسيان السجل» مخرجه الصريح — لا فقد
  /// صامت. خطأ الفحص يبقيه معلّقًا لمحاولة عند الفتح التالي.
  Future<List<TrashRecord>> recoverPending({
    required Future<bool?> Function(String id) isTrashedLookup,
  }) async {
    final records = await load();
    if (!records.any((r) => r.pending)) return records;
    final out = <TrashRecord>[];
    var changed = false;
    for (final record in records) {
      if (!record.pending) {
        out.add(record);
        continue;
      }
      bool? trashed;
      try {
        trashed = await isTrashedLookup(record.id);
      } catch (e, s) {
        // خطأ الفحص يبقيه معلّقًا لمحاولة عند الفتح التالي.
        ErrorLog.instance.record(
          'media: trash pending lookup failed',
          s,
          kind: 'media',
          where: 'media:trash-recover',
          errorType: '${e.runtimeType}',
        );
        out.add(record);
        continue;
      }
      changed = true;
      if (trashed == false) continue;
      out.add(record.copyWith(pending: false));
    }
    final sorted = decodeTrashRecords(encodeTrashRecords(out));
    if (changed) await save(sorted);
    return sorted;
  }
}

/// GAL-15: فشلت كتابة السجل المعلّق فلم يُطلب نقل النظام أصلًا —
/// مميَّز عن فشل النقل نفسه لتعرض الواجهة «لم يُنقل شيء» بصدق
/// لا «غير مدعوم».
class TrashJournalWriteException implements Exception {
  final Object cause;
  const TrashJournalWriteException(this.cause);

  @override
  String toString() => 'TrashJournalWriteException: $cause';
}

/// GAL-15: نقل للسلة بسجل معلّق مكتوب قبل طلب النظام — المسار
/// المشترك بين تحديد المعرض والعارض فلا يفترقان.
///
/// - فشل كتابة المعلّق يرمي قبل أي طلب للنظام: لا نقل بلا سجل.
/// - استثناء النقل يتراجع عن المعلّق ثم يعيد الرمي كما هو.
/// - رفض الموافقة/الفشل الجزئي يظهر في [BulkOutcome] ويُنظَّف
///   معلّق الباقي وحده.
/// - فشل التأكيد بعد نجاح النظام لا يرمي ولا يفقد: المعلّق يبقى
///   ويؤكده استرداد فتح السلة، والنتيجة تعلن ما فعله النظام فعلًا.
Future<BulkOutcome> moveAssetsToTrashWithJournal({
  required List<AssetEntity> items,
  required Future<List<String>> Function(List<AssetEntity> items) moveToTrash,
  GalleryTrashStore store = const GalleryTrashStore(),
  DateTime Function() now = DateTime.now,
}) async {
  final journal = items
      .map((a) => TrashRecord.fromAsset(a, now(), pending: true))
      .toList();
  try {
    await store.addPending(journal);
  } catch (e) {
    throw TrashJournalWriteException(e);
  }
  final List<String> trashed;
  try {
    trashed = await moveToTrash(items);
  } on Object {
    try {
      await store.rollbackPending(journal.map((r) => r.id));
    } catch (e, s) {
      // التراجع نفسه فشل: المعلّق يبقى ويحسمه استرداد فتح السلة.
      ErrorLog.instance.record(
        'media: trash pending rollback failed',
        s,
        kind: 'media',
        where: 'media:trash-journal',
        errorType: '${e.runtimeType}',
      );
    }
    rethrow;
  }
  final outcome = bulkOutcome(items.map((a) => a.id).toList(), trashed);
  try {
    await store.settlePending(journal, outcome, now: now());
  } catch (e, s) {
    ErrorLog.instance.record(
      'media: trash pending settle failed',
      s,
      kind: 'media',
      where: 'media:trash-journal',
      errorType: '${e.runtimeType}',
    );
  }
  return outcome;
}
