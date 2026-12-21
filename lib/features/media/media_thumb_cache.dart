import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';
import '../../core/error_log.dart';

/// جلب مصغّرة واحدة من النظام (قابل للحقن في الاختبارات).
typedef ThumbFetcher = Future<Uint8List?> Function();

/// كاش مصغّرات مشترك لكل المعرض، مصمم للمكتبات الكبيرة:
///
/// - **ذاكرة محدودة بالبايتات** (لا بعدد العناصر فقط): LRU بسقف
///   [maxMemoryBytes] وسقف عناصر، فلا تتضخم مع مصغّرات كبيرة.
/// - **قرص محدود** في مجلد كاش التطبيق (يمسحه النظام عند الحاجة ولا يدخل
///   النسخة الاحتياطية): سقف [maxDiskBytes] وسقف عناصر، تقليم للأقدم،
///   وكتابة ذرّية (ملف مؤقت ثم إعادة تسمية) حتى لا يترك انقطاعٌ ملفًا نصف
///   مكتوب يُقرأ لاحقًا كصورة.
/// - **إبطال صريح**: المفتاح يشمل `modifiedDateSecond` فتعديل الوسيط يولّد
///   مفتاحًا جديدًا، و[invalidate] يمسح كل أحجام وسيط محذوف من الذاكرة
///   والقرص، و[invalidateAll] يمسح الكل. مداخل اليتامى يزيلها تقليم العمر
///   والحجم.
/// - **تزامن محدود**: لا أكثر من [maxConcurrentFetches] طلبات نظام معًا مهما
///   كبرت الشبكة، مع دمج الطلبات المتطابقة المتزامنة في طلب واحد.
/// - **فشل صادق ومؤقت**: الفشل يُحفظ مدة [failureTtl] فقط (لا للأبد) وبسقف
///   عناصر، ثم يُعاد المحاولة؛ وملف قرص تالف يُحذف ويُعامل كغياب لا كصورة.
/// - أي خطأ قرص (صلاحية/امتلاء/اختفاء المجلد) لا يُفشل التحميل أبدًا:
///   يرجع الكاش لطلب النظام مباشرة.
class ThumbCache {
  ThumbCache._()
    : maxMemoryBytes = defaultMaxMemoryBytes,
      maxMemoryEntries = defaultMaxMemoryEntries,
      maxDiskBytes = defaultMaxDiskBytes,
      maxDiskEntries = defaultMaxDiskEntries,
      maxConcurrentFetches = defaultMaxConcurrentFetches,
      failureTtl = defaultFailureTtl,
      maxEntryBytes = defaultMaxEntryBytes,
      _diskDirProvider = _defaultDiskDir,
      _now = DateTime.now;

  /// نسخة للاختبارات بحدود صغيرة ومجلد قرص مؤقت وساعة قابلة للتحكم.
  @visibleForTesting
  ThumbCache.testable({
    this.maxMemoryBytes = defaultMaxMemoryBytes,
    this.maxMemoryEntries = defaultMaxMemoryEntries,
    this.maxDiskBytes = defaultMaxDiskBytes,
    this.maxDiskEntries = defaultMaxDiskEntries,
    this.maxConcurrentFetches = defaultMaxConcurrentFetches,
    this.failureTtl = defaultFailureTtl,
    this.maxEntryBytes = defaultMaxEntryBytes,
    Future<Directory?> Function()? diskDirProvider,
    DateTime Function()? now,
  }) : _diskDirProvider = diskDirProvider ?? (() async => null),
       _now = now ?? DateTime.now;

  static final ThumbCache instance = ThumbCache._();

  static const int defaultMaxMemoryBytes = 24 * 1024 * 1024;
  static const int defaultMaxMemoryEntries = 700;
  static const int defaultMaxDiskBytes = 96 * 1024 * 1024;
  static const int defaultMaxDiskEntries = 4000;
  static const int defaultMaxConcurrentFetches = 6;
  static const Duration defaultFailureTtl = Duration(minutes: 5);

  /// أكبر مصغّرة مقبولة للتخزين؛ الأكبر تُعرض ولا تُحفظ (ليست مصغّرة فعلًا).
  static const int defaultMaxEntryBytes = 2 * 1024 * 1024;

  /// مداخل قرص أقدم من هذا تُقلم حتى لو لم يمتلئ السقف (يتامى محذوفات).
  static const Duration diskMaxAge = Duration(days: 90);
  static const int _maxFailedEntries = 256;
  static const int _writesBetweenPrunes = 32;

  final int maxMemoryBytes;
  final int maxMemoryEntries;
  final int maxDiskBytes;
  final int maxDiskEntries;
  final int maxConcurrentFetches;
  final Duration failureTtl;
  final int maxEntryBytes;
  final Future<Directory?> Function() _diskDirProvider;
  final DateTime Function() _now;

  final LinkedHashMap<String, Uint8List> _map = LinkedHashMap();
  int _memoryBytes = 0;
  final Map<String, Future<Uint8List?>> _inflight = {};
  final LinkedHashMap<String, DateTime> _failed = LinkedHashMap();

  int _activeFetches = 0;
  final Queue<Completer<void>> _fetchQueue = Queue();

  /// جيل الإبطال لكل وسيط + جيل عام: طلب بدأ قبل الحذف لا يعيد زرع
  /// مصغّرة وسيط محذوف في الكاش عند اكتماله.
  final LinkedHashMap<String, int> _assetGeneration = LinkedHashMap();
  int _globalGeneration = 0;

  Future<Directory?>? _diskDirFuture;
  int _writesSincePrune = 0;
  final Set<Future<void>> _pendingDiskOps = {};

  static Future<Directory?> _defaultDiskDir() async {
    try {
      final base = await getApplicationCacheDirectory();
      return Directory('${base.path}/thalab_thumbs');
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail cache dir unavailable',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-dir',
        errorType: '${e.runtimeType}',
      );
      return null; // بلا قرص: ذاكرة فقط، ولا فشل للمستخدم.
    }
  }

  String _key(String id, int modifiedSecond, int size) =>
      '$id\u0000$modifiedSecond\u0000$size';

  String _keyFor(AssetEntity a, int size) =>
      _key(a.id, a.modifiedDateSecond ?? 0, size);

  @visibleForTesting
  int get memoryEntryCount => _map.length;
  @visibleForTesting
  int get memoryBytes => _memoryBytes;
  @visibleForTesting
  int get failedCount => _failed.length;

  /// قراءة متزامنة من الذاكرة فقط (بدون وميض عند إعادة بناء الشبكة).
  Uint8List? peek(AssetEntity a, int size) => _peekKey(_keyFor(a, size));

  Uint8List? _peekKey(String k) {
    final v = _map.remove(k);
    if (v != null) _map[k] = v; // تحديث ترتيب الاستخدام (LRU)
    return v;
  }

  Future<Uint8List?> load(AssetEntity a, int size) {
    return loadByKey(
      id: a.id,
      modifiedSecond: a.modifiedDateSecond ?? 0,
      size: size,
      fetch: () =>
          a.thumbnailDataWithSize(ThumbnailSize.square(size), quality: 80),
    );
  }

  /// قلب التحميل بمفتاح صريح — يفصل المنطق عن [AssetEntity] للاختبار.
  Future<Uint8List?> loadByKey({
    required String id,
    required int modifiedSecond,
    required int size,
    required ThumbFetcher fetch,
  }) {
    final k = _key(id, modifiedSecond, size);
    final hit = _peekKey(k);
    if (hit != null) return Future.value(hit);
    if (_isFailed(k)) return Future.value(null);
    return _inflight[k] ??= _load(id, modifiedSecond, size, k, fetch)
        .whenComplete(() {
          // جسم كتلي لا سهمي: remove يعيد الـFuture نفسه فينتظره whenComplete للأبد.
          _inflight.remove(k);
        });
  }

  bool _isFailed(String k) {
    final at = _failed[k];
    if (at == null) return false;
    if (_now().difference(at) >= failureTtl) {
      _failed.remove(k);
      return false;
    }
    return true;
  }

  void _recordFailure(String k) {
    _failed.remove(k);
    _failed[k] = _now();
    while (_failed.length > _maxFailedEntries) {
      _failed.remove(_failed.keys.first);
    }
  }

  Future<Uint8List?> _load(
    String id,
    int modifiedSecond,
    int size,
    String k,
    ThumbFetcher fetch,
  ) async {
    final generation = _generationOf(id);
    bool stillValid() => _generationOf(id) == generation;

    // القرص أولًا: لا يقف خلف طابور طلبات النظام.
    final fromDisk = await _readDisk(id, modifiedSecond, size);
    if (fromDisk != null) {
      if (stillValid()) _putMemory(k, fromDisk);
      return fromDisk;
    }

    await _acquireFetchSlot();
    Uint8List? data;
    try {
      for (var attempt = 0; attempt < 2 && data == null; attempt++) {
        try {
          data = await fetch();
        } catch (e) {
          debugPrint('thumb failed $id: $e');
        }
        if (data == null && attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      }
    } finally {
      _releaseFetchSlot();
    }

    if (data == null || data.isEmpty) {
      if (stillValid()) _recordFailure(k);
      return null;
    }
    if (stillValid()) {
      _failed.remove(k);
      _putMemory(k, data);
      _trackDiskOp(_writeDisk(id, modifiedSecond, size, data));
    }
    return data;
  }

  void _putMemory(String k, Uint8List data) {
    if (data.length > maxMemoryBytes || data.length > maxEntryBytes) return;
    final old = _map.remove(k);
    if (old != null) _memoryBytes -= old.length;
    _map[k] = data;
    _memoryBytes += data.length;
    while (_map.length > maxMemoryEntries || _memoryBytes > maxMemoryBytes) {
      final first = _map.keys.first;
      if (first == k) break;
      _memoryBytes -= _map.remove(first)!.length;
    }
  }

  Future<void> _acquireFetchSlot() {
    if (_activeFetches < maxConcurrentFetches) {
      _activeFetches++;
      return Future.value();
    }
    final c = Completer<void>();
    _fetchQueue.add(c);
    return c.future;
  }

  void _releaseFetchSlot() {
    if (_fetchQueue.isNotEmpty) {
      _fetchQueue.removeFirst().complete(); // الخانة تنتقل للمنتظر
    } else {
      _activeFetches--;
    }
  }

  int _generationOf(String id) =>
      _globalGeneration * 1000003 + (_assetGeneration[id] ?? 0);

  void _bumpGeneration(String id) {
    _assetGeneration[id] = (_assetGeneration[id] ?? 0) + 1;
    while (_assetGeneration.length > 512) {
      _assetGeneration.remove(_assetGeneration.keys.first);
    }
  }

  /// يمسح محاولات الفشل (عند التحديث اليدوي) لإعادة المحاولة فورًا.
  void clearFailed() => _failed.clear();

  /// هل هذا الحجم في فترة فشل حالية؟ بلاطة فاشلة تعيد المحاولة عند
  /// إعادة بنائها بعد [clearFailed] بدل بقائها مكسورة حتى انتهاء TTL.
  bool isFailed(AssetEntity a, int size) => _isFailed(_keyFor(a, size));

  /// بايتات وصلت لكنها لا تُفكّ صورة: إبطال الأصل كله وتسجيل فشل
  /// هذا الحجم، فلا إعادة محاولة حتى تحديث يمسح الفشل صراحة.
  void invalidateDecodeFailed(AssetEntity a, int size) {
    invalidate(a.id);
    _recordFailure(_keyFor(a, size));
  }

  /// إبطال وسيط محذوف/معدّل: كل الأحجام من الذاكرة والفشل والقرص.
  void invalidate(String assetId) {
    _bumpGeneration(assetId);
    final prefix = '$assetId\u0000';
    for (final k in _map.keys.where((k) => k.startsWith(prefix)).toList()) {
      _memoryBytes -= _map.remove(k)!.length;
    }
    _failed.removeWhere((k, _) => k.startsWith(prefix));
    _trackDiskOp(_deleteDiskForAsset(assetId));
  }

  /// إبطال الكل (مثلًا بعد سحب صلاحية الوسائط أو مسح كاش مستقبلي).
  void invalidateAll() {
    _globalGeneration++;
    _map.clear();
    _memoryBytes = 0;
    _failed.clear();
    _trackDiskOp(_clearDisk());
  }

  // ---- القرص ----

  /// الـFuture نفسه يُحفظ: أول تحميلات متزامنة تنتظر الحلّ نفسه بدل
  /// أن ترى علم «حُلّ» قبل اكتماله فتظن القرص غائبًا وتتجاوزه.
  Future<Directory?> _resolveDiskDir() {
    return _diskDirFuture ??= () async {
      try {
        return await _diskDirProvider();
      } catch (e) {
        ErrorLog.instance.record(
          'media: thumbnail cache dir provider failed',
          StackTrace.current,
          kind: 'media',
          where: 'media:thumb-dir-provider',
          errorType: '${e.runtimeType}',
        );
        return null;
      }
    }();
  }

  /// اسم ملف ثابت: بادئة بصمة الوسيط (لإبطال كل أحجامه بمسح بادئة) +
  /// التعديل والحجم + بصمة 128-بت للمفتاح الكامل ضد التصادم.
  @visibleForTesting
  static String diskFileName(String id, int modifiedSecond, int size) {
    final key = '$id\u0000$modifiedSecond\u0000$size';
    return '${_hash64(id)}_${modifiedSecond}_${size}_'
        '${_hash64(key)}${_hash64(key, seed: 0x9e3779b97f4a7c15)}.bin';
  }

  static String _hash64(String s, {int seed = 0xcbf29ce484222325}) {
    var h = seed;
    for (final b in utf8.encode(s)) {
      h ^= b;
      h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    final hi = (h >> 32) & 0xFFFFFFFF;
    final lo = h & 0xFFFFFFFF;
    return hi.toRadixString(16).padLeft(8, '0') +
        lo.toRadixString(16).padLeft(8, '0');
  }

  /// توقيع صورة معروف؟ ملف لا يبدأ به تالف/غريب ويُعامل كغياب.
  @visibleForTesting
  static bool looksLikeImage(Uint8List d) {
    if (d.length < 12) return false;
    final jpeg = d[0] == 0xFF && d[1] == 0xD8;
    final png = d[0] == 0x89 && d[1] == 0x50 && d[2] == 0x4E && d[3] == 0x47;
    final gif = d[0] == 0x47 && d[1] == 0x49 && d[2] == 0x46;
    final webp =
        d[0] == 0x52 &&
        d[1] == 0x49 &&
        d[2] == 0x46 &&
        d[3] == 0x46 &&
        d[8] == 0x57 &&
        d[9] == 0x45 &&
        d[10] == 0x42 &&
        d[11] == 0x50;
    return jpeg || png || gif || webp;
  }

  Future<Uint8List?> _readDisk(String id, int modifiedSecond, int size) async {
    try {
      final dir = await _resolveDiskDir();
      if (dir == null) return null;
      final file = File(
        '${dir.path}/${diskFileName(id, modifiedSecond, size)}',
      );
      if (!await file.exists()) return null;
      final len = await file.length();
      if (len == 0 || len > maxEntryBytes) {
        await _deleteQuietly(file);
        return null;
      }
      final data = await file.readAsBytes();
      if (!looksLikeImage(data)) {
        await _deleteQuietly(file); // تالف: يُحذف ولا يُعرض كصورة
        return null;
      }
      // لمس وقت التعديل يجعل تقليم الأقدم تقليمَ الأقل استخدامًا تقريبًا.
      _trackDiskOp(() async {
        try {
          await file.setLastModified(_now());
        } catch (e) {
          ErrorLog.instance.record(
            'media: thumbnail touch failed',
            StackTrace.current,
            kind: 'media',
            where: 'media:thumb-touch',
            errorType: '${e.runtimeType}',
          );
        }
      }());
      return data;
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail disk read failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-read',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  Future<void> _writeDisk(
    String id,
    int modifiedSecond,
    int size,
    Uint8List data,
  ) async {
    if (data.length > maxEntryBytes || data.length > maxDiskBytes) return;
    if (!looksLikeImage(data)) return;
    try {
      final dir = await _resolveDiskDir();
      if (dir == null) return;
      await dir.create(recursive: true);
      final name = diskFileName(id, modifiedSecond, size);
      final tmp = File('${dir.path}/$name.tmp${identityHashCode(this)}');
      await tmp.writeAsBytes(data, flush: true);
      await tmp.rename('${dir.path}/$name');
      if (++_writesSincePrune >= _writesBetweenPrunes) {
        _writesSincePrune = 0;
        await pruneDisk();
      }
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail cache write failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-write',
        errorType: '${e.runtimeType}',
      );
      // امتلاء/صلاحية: الكاش اختياري، التحميل نفسه نجح أصلًا.
    }
  }

  /// تقليم القرص: مؤقتات قديمة، ثم الأقدم عمرًا، ثم الأقل استخدامًا حتى
  /// السقفين (بايتات وعناصر). آمن للاستدعاء في أي وقت.
  Future<void> pruneDisk() async {
    try {
      final dir = await _resolveDiskDir();
      if (dir == null || !await dir.exists()) return;
      final now = _now();
      final entries = <({File file, int bytes, DateTime modified})>[];
      await for (final e in dir.list()) {
        if (e is! File) continue;
        try {
          final stat = await e.stat();
          // اسم الملف فقط: مسار مجلد فيه «.tmp» لا يجعل كل
          // المصغّرات مؤقتات تُحذف بعد ساعة من عمرها.
          final isTmp = e.uri.pathSegments.last.contains('.tmp');
          if (isTmp &&
              now.difference(stat.modified) > const Duration(hours: 1)) {
            await _deleteQuietly(e);
            continue;
          }
          if (isTmp) continue;
          if (now.difference(stat.modified) > diskMaxAge) {
            await _deleteQuietly(e);
            continue;
          }
          entries.add((file: e, bytes: stat.size, modified: stat.modified));
        } catch (e) {
          ErrorLog.instance.record(
            'media: thumbnail scan entry failed',
            StackTrace.current,
            kind: 'media',
            where: 'media:thumb-scan',
            errorType: '${e.runtimeType}',
          );
          // ملف اختفى أثناء المسح: تجاهل.
        }
      }
      entries.sort((a, b) => a.modified.compareTo(b.modified));
      var total = entries.fold<int>(0, (s, e) => s + e.bytes);
      var i = 0;
      while (i < entries.length &&
          (total > maxDiskBytes || entries.length - i > maxDiskEntries)) {
        total -= entries[i].bytes;
        await _deleteQuietly(entries[i].file);
        i++;
      }
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail prune failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-prune',
        errorType: '${e.runtimeType}',
      );
      // التقليم أفضل جهد فقط.
    }
  }

  Future<void> _deleteDiskForAsset(String assetId) async {
    try {
      final dir = await _resolveDiskDir();
      if (dir == null || !await dir.exists()) return;
      final prefix = '${_hash64(assetId)}_';
      await for (final e in dir.list()) {
        if (e is File && e.uri.pathSegments.last.startsWith(prefix)) {
          await _deleteQuietly(e);
        }
      }
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail clear failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-clear',
        errorType: '${e.runtimeType}',
      );
    }
  }

  Future<void> _clearDisk() async {
    try {
      final dir = await _resolveDiskDir();
      if (dir == null || !await dir.exists()) return;
      await for (final e in dir.list()) {
        if (e is File) await _deleteQuietly(e);
      }
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail clear all failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-clear-all',
        errorType: '${e.runtimeType}',
      );
    }
  }

  Future<void> _deleteQuietly(File f) async {
    try {
      await f.delete();
    } catch (e) {
      ErrorLog.instance.record(
        'media: thumbnail delete failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:thumb-delete',
        errorType: '${e.runtimeType}',
      );
    }
  }

  void _trackDiskOp(Future<void> op) {
    _pendingDiskOps.add(op);
    op.whenComplete(() {
      _pendingDiskOps.remove(op);
    });
  }

  /// انتظار عمليات القرص المعلّقة (كتابة/إبطال/لمس) — للاختبارات.
  @visibleForTesting
  Future<void> flushDiskOps() async {
    while (_pendingDiskOps.isNotEmpty) {
      await Future.wait(List.of(_pendingDiskOps));
    }
  }
}

/// مصغّرة وسيط: تقرأ الكاش بشكل متزامن (بدون وميض) وتحمّل بصمت لو لم تكن موجودة.
/// بديل الفشل/التحميل صادق: أيقونة مكسورة عند الفشل لا صورة مزيّفة، بتسمية
/// قارئ شاشة موطّنة، وظهور يحترم تقليل الحركة.
class AssetThumb extends StatefulWidget {
  final AssetEntity asset;
  final int size;
  final BoxFit fit;
  final Widget? placeholder;

  const AssetThumb({
    super.key,
    required this.asset,
    this.size = 300,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  @override
  State<AssetThumb> createState() => _AssetThumbState();
}

class _AssetThumbState extends State<AssetThumb> {
  Uint8List? _data;
  bool _fromCache = false;
  bool _failed = false;
  bool _decodeErrorHandled = false;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant AssetThumb old) {
    super.didUpdateWidget(old);
    if (old.asset.id != widget.asset.id ||
        old.asset.modifiedDateSecond != widget.asset.modifiedDateSecond ||
        old.size != widget.size) {
      _data = null;
      _failed = false;
      _decodeErrorHandled = false;
      _resolve();
    } else if (_failed &&
        !ThumbCache.instance.isFailed(widget.asset, widget.size)) {
      // تحديث مسح الفشل: إعادة محاولة فورية بدل انتظار TTL.
      _failed = false;
      _decodeErrorHandled = false;
      _resolve();
    }
  }

  void _resolve() {
    final token = ++_requestToken;
    final hit = ThumbCache.instance.peek(widget.asset, widget.size);
    if (hit != null) {
      _data = hit;
      _fromCache = true;
      return;
    }
    _fromCache = false;
    ThumbCache.instance.load(widget.asset, widget.size).then((d) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _data = d;
        _failed = d == null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      if (widget.placeholder != null) return widget.placeholder!;
      return _placeholder(context, failed: _failed);
    }
    final img = Image.memory(
      d,
      fit: widget.fit,
      gaplessPlayback: true,
      // فك الترميز بحجم العرض لا بحجم الملف: ذاكرة أقل في الشبكات الكبيرة.
      cacheWidth: widget.size,
      errorBuilder: (context, error, stack) {
        // بايتات لا تُفكّ لا تبقى في الكاش تعيد الخطأ كل مرة:
        // إبطال الأصل (ذاكرة وقرص) مرة واحدة خارج البناء.
        if (!_decodeErrorHandled) {
          _decodeErrorHandled = true;
          final asset = widget.asset;
          final assetId = asset.id;
          final size = widget.size;
          Future.microtask(() {
            ThumbCache.instance.invalidateDecodeFailed(asset, size);
            if (mounted && widget.asset.id == assetId) {
              setState(() {
                _data = null;
                _failed = true;
              });
            }
          });
        }
        return _placeholder(context, failed: true);
      },
    );
    if (_fromCache || ThalabMotion.reduced(context)) return img;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: ThalabMotion.effective(context, ThalabMotion.navItem),
      curve: ThalabMotion.micro,
      builder: (_, o, child) => Opacity(opacity: o, child: child),
      child: img,
    );
  }

  Widget _placeholder(BuildContext context, {required bool failed}) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: failed ? l10n.galleryThumbUnavailable : l10n.galleryThumbLoading,
      child: ExcludeSemantics(
        child: Container(
          color: scheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(
            failed
                ? Icons.broken_image_outlined
                : (widget.asset.type == AssetType.video
                      ? Icons.videocam_outlined
                      : Icons.image_outlined),
            color: scheme.onSurfaceVariant,
            size: 20,
          ),
        ),
      ),
    );
  }
}
