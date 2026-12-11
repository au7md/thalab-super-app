import 'dart:collection';
import 'dart:typed_data';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

/// كاش مصغّرات مشترك لكل المعرض (يبقى حيًا بين الشاشات) بحد أقصى،
/// ويمنع تكرار طلب نفس المصغّرة لو طُلبت أكثر من مرة في نفس اللحظة.
class ThumbCache {
  ThumbCache._();
  static final ThumbCache instance = ThumbCache._();

  static const int _max = 700;
  final LinkedHashMap<String, Uint8List> _map = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _inflight = {};
  final Set<String> _failed = {};

  String _key(AssetEntity a, int size) =>
      '${a.id}_${a.modifiedDateSecond ?? 0}_$size';

  Uint8List? peek(AssetEntity a, int size) {
    final k = _key(a, size);
    final v = _map.remove(k);
    if (v != null) _map[k] = v; // تحديث ترتيب الاستخدام (LRU)
    return v;
  }

  Future<Uint8List?> load(AssetEntity a, int size) {
    final k = _key(a, size);
    final hit = peek(a, size);
    if (hit != null) return Future.value(hit);
    if (_failed.contains(k)) return Future.value(null);
    return _inflight[k] ??= _fetch(a, size, k);
  }

  Future<Uint8List?> _fetch(AssetEntity a, int size, String k) async {
    Uint8List? data;
    try {
      for (var attempt = 0; attempt < 2 && data == null; attempt++) {
        try {
          data = await a.thumbnailDataWithSize(
            ThumbnailSize.square(size),
            quality: 80,
          );
        } catch (e) {
          debugPrint('thumb failed ${a.id}: $e');
        }
        if (data == null && attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      }
    } finally {
      _inflight.remove(k);
    }
    if (data == null) {
      _failed.add(k);
      return null;
    }
    _map[k] = data;
    while (_map.length > _max) {
      _map.remove(_map.keys.first);
    }
    return data;
  }

  /// يمسح محاولات الفشل (عند التحديث اليدوي) لإعادة المحاولة.
  void clearFailed() => _failed.clear();
}

/// مصغّرة وسيط: تقرأ الكاش بشكل متزامن (بدون وميض) وتحمّل بصمت لو لم تكن موجودة.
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

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant AssetThumb old) {
    super.didUpdateWidget(old);
    if (old.asset.id != widget.asset.id || old.size != widget.size) {
      _data = null;
      _failed = false;
      _resolve();
    }
  }

  void _resolve() {
    final hit = ThumbCache.instance.peek(widget.asset, widget.size);
    if (hit != null) {
      _data = hit;
      _fromCache = true;
      return;
    }
    _fromCache = false;
    final id = widget.asset.id;
    ThumbCache.instance.load(widget.asset, widget.size).then((d) {
      if (!mounted || widget.asset.id != id) return;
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
      return widget.placeholder ??
          Container(
            color: Colors.grey.withValues(alpha: 0.16),
            alignment: Alignment.center,
            child: Icon(
              _failed
                  ? Icons.broken_image_outlined
                  : (widget.asset.type == AssetType.video
                      ? Icons.videocam_outlined
                      : Icons.image_outlined),
              color: Colors.grey.withValues(alpha: 0.55),
              size: 20,
            ),
          );
    }
    final img = Image.memory(d, fit: widget.fit, gaplessPlayback: true);
    if (_fromCache) return img;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      builder: (_, o, child) => Opacity(opacity: o, child: child),
      child: img,
    );
  }
}
