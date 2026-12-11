import 'dart:async';
import '../../core/pdf_export.dart';
import 'dart:math' as math;
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/tab_back_guard.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'media_events.dart';
import 'media_thumb_cache.dart';
import 'media_viewer_screen.dart';

enum _GallerySortType { newest, oldest, nameAsc, nameDesc }

class _DayGroup {
  final String label;
  final List<int> indices;
  _DayGroup(this.label, this.indices);
}

class _AlbumMeta {
  final AssetPathEntity path;
  final int count;
  final AssetEntity? cover;
  const _AlbumMeta(this.path, this.count, this.cover);
}

class GalleryScreen extends StatefulWidget {
  final int initialCategoryIndex; // 0: الكل, 1: الصور, 2: الفيديوهات, 3: الألبومات, 4: المفضلة
  const GalleryScreen({super.key, this.initialCategoryIndex = 0});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  static const int _pageSize = 240;
  static const String _favKey = 'gallery_favorite_ids';

  late int _selectedCategory;
  int _gridColumns = 3;
  bool _isLoading = true;
  bool _hasPermission = false;
  bool _isLimited = false;
  bool _isExportingPdf = false;
  _GallerySortType _sortType = _GallerySortType.newest;

  // المصدر الرئيسي (كل الوسائط) بتحميل تدريجي
  AssetPathEntity? _allPath;
  StreamSubscription<AssetEntity>? _savedSub;
  /// أصول اتفحصت آخر دقيقتين — تفضل في القائمة حتى لو الفهرس لسه ما لحقش.
  final Map<String, DateTime> _recentSaves = <String, DateTime>{};
  List<AssetEntity> _allAssets = [];
  int _allTotal = 0;
  bool _loadingMore = false;
  int _imageTotal = 0;
  int _videoTotal = 0;

  // الألبومات
  List<_AlbumMeta> _albums = [];
  _AlbumMeta? _selectedAlbum;
  List<AssetEntity> _albumAssets = [];
  int _albumTotal = 0;

  // المفضلة
  Set<String> _favoriteIds = {};
  List<AssetEntity> _favAssets = [];

  // البحث
  bool _searching = false;
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  // التحديد
  bool _isSelectionMode = false;
  final Map<String, AssetEntity> _selected = {};

  // التمرير والقرص (pinch)
  final ScrollController _scroll = ScrollController();
  final Map<int, Offset> _pointers = {};
  double? _pinchStartDist;
  int _pinchStartCols = 3;
  bool _pinching = false;

  Timer? _changeDebounce;
  bool _disposed = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor => _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  static final List<String> _categories = ['الكل', 'الصور', 'الفيديوهات', 'الألبومات', 'المفضلة', 'لقطات الشاشة', 'تعديلات الثعلب'];
  static final List<Color> _categoryColors = [
    ThalabTheme.foxOrange,
    Color(0xFF1E7E6C),
    Color(0xFF7C3AED),
    Color(0xFF0F766E),
    Color(0xFFBE123C),
    Color(0xFF2563EB),
    ThalabTheme.foxOrange,
  ];
  static const List<IconData> _categoryIcons = [
    Icons.apps_rounded,
    Icons.photo_rounded,
    Icons.videocam_rounded,
    Icons.photo_album_rounded,
    Icons.favorite_rounded,
    Icons.screenshot_rounded,
    Icons.auto_fix_high_rounded,
  ];

  // ───────────────────────── دورة الحياة ─────────────────────────

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategoryIndex.clamp(0, _categories.length - 1);
    _scroll.addListener(_onScroll);
    _loadAssets();
    // أي تغيير في وسائط الجهاز (تصوير/حذف/حفظ من التطبيق) يحدّث المعرض بصمت
    PhotoManager.addChangeCallback(_onMediaChanged);
    MediaEvents.revision.addListener(_onRevision);
    _savedSub = MediaEvents.savedStream.listen(_onSavedAsset);
    PhotoManager.startChangeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _changeDebounce?.cancel();
    PhotoManager.removeChangeCallback(_onMediaChanged);
    MediaEvents.revision.removeListener(_onRevision);
    _savedSub?.cancel();
    PhotoManager.stopChangeNotify();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// أصل اتحفظ من محرر الصور أو استوديو الفيديو: يُدرَج في أول القائمة فورًا،
  /// ويُحتفظ به مؤقتًا لو لسه فهرس النظام ما شافهوش في إعادة التحميل.
  void _onSavedAsset(AssetEntity asset) {
    if (_disposed || !mounted) return;
    _recentSaves[asset.id] = DateTime.now();
    if (_allAssets.any((a) => a.id == asset.id)) return;
    setState(() {
      _allAssets = [asset, ..._allAssets];
      _allTotal += 1;
      if (asset.type == AssetType.image) _imageTotal += 1;
      if (asset.type == AssetType.video) _videoTotal += 1;
    });
  }

  /// إشعار داخلي من المحررين/العارض (حفظ، نقل، نسخ) — أسرع وأضمن من إشعارات النظام.
  void _onRevision() {
    _changeDebounce?.cancel();
    _changeDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!_disposed && mounted) _loadAssets(silent: true);
    });
  }

  void _onMediaChanged(MethodCall call) {
    _changeDebounce?.cancel();
    _changeDebounce = Timer(const Duration(milliseconds: 700), () {
      if (!_disposed && mounted) _loadAssets(silent: true);
    });
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels > pos.maxScrollExtent - 1400) _loadMore();
  }

  // ───────────────────────── التحميل ─────────────────────────

  Future<void> _loadAssets({bool silent = false}) async {
    if (!silent) {
      ThumbCache.instance.clearFailed();
      setState(() => _isLoading = true);
    }
    final prefs = await SharedPreferences.getInstance();
    final savedFavs = (prefs.getStringList(_favKey) ?? []).toSet();
    final savedCols = (prefs.getInt('gallery_grid_cols') ?? 3).clamp(2, 6).toInt();
    final savedSortIdx = prefs.getInt('gallery_sort_type') ?? 0;

    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.isAuth && !ps.hasAccess) {
      if (!mounted) return;
      setState(() {
        _favoriteIds = savedFavs;
        _gridColumns = savedCols;
        _sortType = _GallerySortType.values[savedSortIdx.clamp(0, _GallerySortType.values.length - 1)];
        _hasPermission = false;
        _isLoading = false;
      });
      return;
    }

    try {
      final filter = FilterOptionGroup(
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      );
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        filterOption: filter,
      );
      final allPath = paths.isEmpty
          ? null
          : paths.firstWhere((p) => p.isAll, orElse: () => paths.first);

      int total = 0;
      List<AssetEntity> loaded = [];
      if (allPath != null) {
        total = await allPath.assetCountAsync;
        final want = silent ? math.max(_allAssets.length, _pageSize) : _pageSize;
        final end = math.min(total, want);
        if (end > 0) loaded = await allPath.getAssetListRange(start: 0, end: end);
      }

      // لو الفهرس لسه ما شافش أصل اتحفظ دلوقتي، نحتفظ بيه في القائمة
      if (loaded.isNotEmpty || _recentSaves.isNotEmpty) {
        final ids = loaded.map((a) => a.id).toSet();
        final now = DateTime.now();
        _recentSaves.removeWhere(
            (_, t) => now.difference(t) > const Duration(minutes: 2));
        final keep = _allAssets
            .where((a) => _recentSaves.containsKey(a.id) && !ids.contains(a.id))
            .toList();
        if (keep.isNotEmpty) loaded = [...keep, ...loaded];
      }

      // عدّادات حقيقية لكل نوع (مش بس اللي اتحمّل)
      int imgs = 0, vids = 0;
      try {
        final ip = await PhotoManager.getAssetPathList(
            type: RequestType.image, onlyAll: true, filterOption: filter);
        if (ip.isNotEmpty) imgs = await ip.first.assetCountAsync;
        final vp = await PhotoManager.getAssetPathList(
            type: RequestType.video, onlyAll: true, filterOption: filter);
        if (vp.isNotEmpty) vids = await vp.first.assetCountAsync;
      } catch (e) {
        debugPrint('gallery counts: $e');
      }

      if (!mounted) return;
      setState(() {
        _favoriteIds = savedFavs;
        _gridColumns = savedCols;
        _sortType = _GallerySortType.values[savedSortIdx.clamp(0, _GallerySortType.values.length - 1)];
        _hasPermission = true;
        _isLimited = ps == PermissionState.limited;
        _allPath = allPath;
        _allAssets = loaded;
        _allTotal = total;
        _imageTotal = imgs;
        _videoTotal = vids;
        _isLoading = false;
      });

      // الألبومات: عدد + غلاف مرة واحدة (بدل FutureBuilder يتكرر مع كل إعادة بناء)
      final metas = <_AlbumMeta>[];
      for (final p in paths) {
        try {
          final c = await p.assetCountAsync;
          if (c == 0) continue;
          final first = await p.getAssetListRange(start: 0, end: 1);
          metas.add(_AlbumMeta(p, c, first.isEmpty ? null : first.first));
        } catch (e) {
          debugPrint('album meta: $e');
        }
      }
      metas.sort((a, b) {
        if (a.path.isAll != b.path.isAll) return a.path.isAll ? -1 : 1;
        return b.count.compareTo(a.count);
      });

      if (!mounted) return;
      setState(() {
        _albums = metas;
        if (_selectedAlbum != null) {
          final still = metas.where((m) => m.path.id == _selectedAlbum!.path.id);
          _selectedAlbum = still.isEmpty ? null : still.first;
        }
      });
      if (_selectedAlbum != null) await _reloadAlbum(silent: true);
      await _loadFavAssets();
    } catch (e) {
      debugPrint('gallery load failed: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    final inAlbum = _selectedCategory == 3 && _selectedAlbum != null;
    final path = inAlbum ? _selectedAlbum!.path : _allPath;
    final have = inAlbum ? _albumAssets.length : _allAssets.length;
    final total = inAlbum ? _albumTotal : _allTotal;
    if (path == null || have >= total) return;
    _loadingMore = true;
    try {
      final end = math.min(total, have + _pageSize);
      final more = await path.getAssetListRange(start: have, end: end);
      if (!mounted) return;
      setState(() {
        final target = inAlbum ? _albumAssets : _allAssets;
        final known = target.map((e) => e.id).toSet();
        target.addAll(more.where((e) => !known.contains(e.id)));
      });
    } catch (e) {
      debugPrint('loadMore: $e');
    } finally {
      _loadingMore = false;
    }
  }

  /// للبحث والترتيب بالاسم نحتاج كل العناصر في الذاكرة.
  Future<void> _loadEverything() async {
    final inAlbum = _selectedCategory == 3 && _selectedAlbum != null;
    var guard = 0;
    while (mounted && guard++ < 80) {
      final have = inAlbum ? _albumAssets.length : _allAssets.length;
      final total = inAlbum ? _albumTotal : _allTotal;
      if (have >= total || _loadingMore) break;
      await _loadMore();
    }
  }

  Future<void> _openAlbum(_AlbumMeta meta) async {
    setState(() {
      _selectedAlbum = meta;
      _isLoading = true;
    });
    await _reloadAlbum();
    if (mounted) setState(() => _isLoading = false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _reloadAlbum({bool silent = false}) async {
    final meta = _selectedAlbum;
    if (meta == null) return;
    final total = await meta.path.assetCountAsync;
    final want = silent ? math.max(_albumAssets.length, _pageSize) : _pageSize;
    final end = math.min(total, want);
    final list = end > 0
        ? await meta.path.getAssetListRange(start: 0, end: end)
        : <AssetEntity>[];
    if (!mounted) return;
    setState(() {
      _albumAssets = list;
      _albumTotal = total;
    });
  }

  Future<void> _loadFavAssets() async {
    final ids = _favoriteIds.toList();
    final byId = {for (final a in _allAssets) a.id: a};
    final out = <AssetEntity>[];
    final missing = <String>[];
    for (final id in ids) {
      final a = byId[id];
      if (a != null) {
        out.add(a);
        continue;
      }
      try {
        final fetched = await AssetEntity.fromId(id);
        if (fetched != null) {
          out.add(fetched);
        } else {
          missing.add(id); // الملف اتحذف من الجهاز
        }
      } catch (_) {
        missing.add(id);
      }
    }
    if (!mounted) return;
    if (missing.isNotEmpty) {
      _favoriteIds.removeAll(missing);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_favKey, _favoriteIds.toList());
    }
    setState(() => _favAssets = out);
  }

  Future<void> _saveFavs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, _favoriteIds.toList());
  }

  // ───────────────────────── القوائم المعروضة ─────────────────────────

  bool get _inAlbumView => _selectedCategory == 3 && _selectedAlbum != null;
  bool get _flatSort =>
      _sortType == _GallerySortType.nameAsc || _sortType == _GallerySortType.nameDesc;

  List<AssetEntity> get _displayedAssets {
    List<AssetEntity> base;
    if (_inAlbumView) {
      base = List<AssetEntity>.from(_albumAssets);
    } else {
      switch (_selectedCategory) {
        case 1:
          base = _allAssets.where((a) => a.type == AssetType.image).toList();
          break;
        case 2:
          base = _allAssets.where((a) => a.type == AssetType.video).toList();
          break;
        case 4:
          base = List<AssetEntity>.from(_favAssets);
          break;
        case 5:
          base = _allAssets.where((a) {
            final t = (a.title ?? '').toLowerCase();
            return t.contains('screenshot') || t.contains('screen_shot') || t.contains('لقطة');
          }).toList();
          break;
        case 6:
          base = _allAssets.where((a) => (a.title ?? '').startsWith('Thalab_')).toList();
          break;
        default:
          base = List<AssetEntity>.from(_allAssets);
      }
    }
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      base = base.where((a) => (a.title ?? '').toLowerCase().contains(q)).toList();
    }
    switch (_sortType) {
      case _GallerySortType.newest:
        base.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
        break;
      case _GallerySortType.oldest:
        base.sort((a, b) => a.createDateTime.compareTo(b.createDateTime));
        break;
      case _GallerySortType.nameAsc:
        base.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        break;
      case _GallerySortType.nameDesc:
        base.sort((a, b) => (b.title ?? '').toLowerCase().compareTo((a.title ?? '').toLowerCase()));
        break;
    }
    return base;
  }

  // ───────────────────────── التحديد والإجراءات ─────────────────────────

  void _toggleSelection(AssetEntity a) {
    Haptics.selectionClick();
    setState(() {
      if (_selected.containsKey(a.id)) {
        _selected.remove(a.id);
        if (_selected.isEmpty) _isSelectionMode = false;
      } else {
        _selected[a.id] = a;
        _isSelectionMode = true;
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _isSelectionMode = false;
      _selected.clear();
    });
  }

  void _selectAll(List<AssetEntity> list) {
    setState(() {
      final allSelected = list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
      if (allSelected) {
        for (final a in list) {
          _selected.remove(a.id);
        }
        if (_selected.isEmpty) _isSelectionMode = false;
      } else {
        for (final a in list) {
          _selected[a.id] = a;
        }
        _isSelectionMode = true;
      }
    });
    Haptics.selectionClick();
  }

  void _toggleDay(List<AssetEntity> list, List<int> indices) {
    final items = indices.map((i) => list[i]).toList();
    final all = items.every((a) => _selected.containsKey(a.id));
    setState(() {
      if (all) {
        for (final a in items) {
          _selected.remove(a.id);
        }
        if (_selected.isEmpty) _isSelectionMode = false;
      } else {
        for (final a in items) {
          _selected[a.id] = a;
        }
        _isSelectionMode = true;
      }
    });
    Haptics.selectionClick();
  }

  bool get _onlyImagesSelected =>
      _selected.isNotEmpty && _selected.values.every((a) => a.type == AssetType.image);

  bool get _allSelectedAreFav =>
      _selected.isNotEmpty && _selected.keys.every(_favoriteIds.contains);

  void _snack(String msg, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), action: action, duration: const Duration(seconds: 3)));
  }

  Future<void> _toggleFavoriteSelected() async {
    final removing = _allSelectedAreFav;
    final n = _selected.length;
    setState(() {
      if (removing) {
        _favoriteIds.removeAll(_selected.keys);
      } else {
        _favoriteIds.addAll(_selected.keys);
      }
      _isSelectionMode = false;
      _selected.clear();
    });
    await _saveFavs();
    await _loadFavAssets();
    _snack(removing ? 'أُزيل $n من المفضلة' : 'أُضيف $n إلى المفضلة');
  }

  Future<void> _shareSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    _snack('جاري تجهيز الملفات للمشاركة...');
    final files = <XFile>[];
    for (final a in items) {
      final f = await a.originFile ?? await a.file;
      if (f != null) files.add(XFile(f.path));
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (files.isEmpty) {
      _snack('تعذّر تجهيز الملفات للمشاركة');
      return;
    }
    await Share.shareXFiles(files);
    _clearSelection();
  }

  Future<void> _deleteSelected() async {
    final ids = _selected.keys.toList();
    if (ids.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('حذف من الجهاز؟', style: TextStyle(fontWeight: FontWeight.w900)),
        content: Text(
          ids.length == 1
              ? 'سيتم حذف هذا العنصر نهائيًا من جهازك.'
              : 'سيتم حذف ${ids.length} عنصرًا نهائيًا من جهازك.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    List<String> deleted = [];
    try {
      deleted = await PhotoManager.editor.deleteWithIds(ids);
    } catch (e) {
      _snack('تعذّر الحذف: $e');
      return;
    }
    if (!mounted) return;
    if (deleted.isEmpty) {
      _snack('لم يتم حذف أي عنصر');
      return;
    }
    setState(() {
      _allAssets.removeWhere((a) => deleted.contains(a.id));
      _albumAssets.removeWhere((a) => deleted.contains(a.id));
      _favAssets.removeWhere((a) => deleted.contains(a.id));
      _favoriteIds.removeAll(deleted);
      _allTotal = math.max(0, _allTotal - deleted.length);
      _isSelectionMode = false;
      _selected.clear();
    });
    await _saveFavs();
    _snack('تم حذف ${deleted.length} من الجهاز');
    _loadAssets(silent: true);
  }

  Future<void> _exportSelectedImagesToPdf() async {
    if (_isExportingPdf) return;
    final selected = _selected.values.where((a) => a.type == AssetType.image).toList()
      ..sort((a, b) => a.createDateTime.compareTo(b.createDateTime));
    if (selected.isEmpty) return;
    const maxPdfImages = 60;
    if (selected.length > maxPdfImages) {
      _snack('الحد الأقصى 60 صورة في ملف PDF واحد، قلّل التحديد وأعد المحاولة');
      return;
    }

    setState(() => _isExportingPdf = true);
    try {
      final pdf = pw.Document();
      for (final asset in selected) {
        const maxSide = 2000;
        final w = asset.orientatedWidth;
        final h = asset.orientatedHeight;
        final longest = w > h ? w : h;
        final scale = longest > maxSide ? maxSide / longest : 1.0;
        final tw = (w * scale).round().clamp(1, maxSide).toInt();
        final th = (h * scale).round().clamp(1, maxSide).toInt();
        final bytes = await asset.thumbnailDataWithSize(ThumbnailSize(tw, th), quality: 85);
        if (bytes != null) {
          final image = pw.MemoryImage(bytes);
          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(16),
              build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
            ),
          );
        }
      }

      final saved = await savePdfToDevice(
        'Thalab_Images_${DateTime.now().millisecondsSinceEpoch}.pdf',
        await pdf.save(),
      );
      final file = saved.file;

      if (mounted) {
        _clearSelection();
        _snack(
          saved.inDownloads
              ? 'تم حفظ ملف PDF في: ${file.path}'
              : 'تم حفظ ملف PDF في مجلد التطبيق — اضغط "مشاركة" لحفظه في مكان تاني',
          action: SnackBarAction(
            label: 'مشاركة',
            textColor: ThalabTheme.foxOrange,
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        );
      }
    } catch (e) {
      _snack('تعذر إنشاء ملف PDF: $e');
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _openViewer(List<AssetEntity> list, int initialIndex) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MediaViewerScreen(assets: list, initialIndex: initialIndex),
      ),
    );
    // تحديث بصمت: بدون سبينر ولا قفز في التمرير
    if (mounted) await _loadAssets(silent: true);
  }

  // ───────────────────────── البحث / الأعمدة ─────────────────────────

  void _startSearch() {
    setState(() => _searching = true);
    _loadEverything();
  }

  void _stopSearch() {
    setState(() {
      _searching = false;
      _query = '';
      _searchCtrl.clear();
    });
  }

  Future<void> _setColumns(int n) async {
    final v = n.clamp(2, 6).toInt();
    if (v == _gridColumns) return;
    setState(() => _gridColumns = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_grid_cols', v);
  }

  double _pinchDistance() {
    final pts = _pointers.values.toList();
    return (pts[0] - pts[1]).distance;
  }

  void _onPointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _pinchStartDist = _pinchDistance();
      _pinchStartCols = _gridColumns;
      setState(() => _pinching = true);
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2 && _pinchStartDist != null && _pinchStartDist! > 10) {
      final ratio = _pinchDistance() / _pinchStartDist!;
      final target = (_pinchStartCols / ratio).round().clamp(2, 6).toInt();
      if (target != _gridColumns) {
        Haptics.selectionClick();
        setState(() => _gridColumns = target);
      }
    }
  }

  void _onPointerEnd(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2 && _pinching) {
      _pinchStartDist = null;
      setState(() => _pinching = false);
      _setColumns(_gridColumns);
    }
  }

  // ───────────────────────── البناء ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final list = (_selectedCategory == 3 && _selectedAlbum == null) ? <AssetEntity>[] : _displayedAssets;
    final canPopNow = !(_isSelectionMode || _searching || _inAlbumView);
    TabBackGuard.mark(1, !canPopNow);

    return PopScope(
      canPop: canPopNow,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isSelectionMode) {
          _clearSelection();
        } else if (_searching) {
          _stopSearch();
        } else if (_inAlbumView) {
          setState(() => _selectedAlbum = null);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(list),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: ThalabTheme.foxOrange))
            : !_hasPermission
                ? _buildPermissionPlaceholder()
                : _buildBody(list),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(List<AssetEntity> list) {
    if (_isSelectionMode) {
      final allSel = list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
      return AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: _clearSelection),
        title: Text('محدد (${_selected.length})'),
        actions: [
          IconButton(
            tooltip: allSel ? 'إلغاء تحديد الكل' : 'تحديد الكل',
            icon: Icon(allSel ? Icons.deselect_rounded : Icons.select_all_rounded,
                color: ThalabTheme.foxOrange),
            onPressed: () => _selectAll(list),
          ),
          if (_onlyImagesSelected)
            IconButton(
              tooltip: 'تحويل إلى PDF',
              icon: _isExportingPdf
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: ThalabTheme.foxOrange))
                  : Icon(Icons.picture_as_pdf_rounded, color: ThalabTheme.foxOrange),
              onPressed: _isExportingPdf ? null : _exportSelectedImagesToPdf,
            ),
          IconButton(
            tooltip: _allSelectedAreFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            icon: Icon(
                _allSelectedAreFav ? Icons.favorite_border_rounded : Icons.favorite_rounded,
                color: Colors.redAccent),
            onPressed: _toggleFavoriteSelected,
          ),
          IconButton(
            tooltip: 'مشاركة المحدد',
            icon: Icon(Icons.share_rounded, color: ThalabTheme.foxOrange),
            onPressed: _shareSelected,
          ),
          IconButton(
            tooltip: 'حذف المحدد',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
            onPressed: _deleteSelected,
          ),
        ],
      );
    }

    if (_searching) {
      return AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _stopSearch),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'ابحث باسم الملف...',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() {
                _query = '';
                _searchCtrl.clear();
              }),
            ),
        ],
      );
    }

    return AppBar(
      backgroundColor: Colors.transparent,
      leading: _inAlbumView
          ? IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => setState(() => _selectedAlbum = null),
            )
          : null,
      title: Text(_inAlbumView ? _albumTitle(_selectedAlbum!) : 'المعرض الذكي'),
      actions: [
        IconButton(
          tooltip: 'بحث',
          icon: Icon(Icons.search_rounded, color: ThalabTheme.foxOrange),
          onPressed: _startSearch,
        ),
        PopupMenuButton<_GallerySortType>(
          tooltip: 'ترتيب الوسائط',
          icon: Icon(Icons.sort_rounded, color: ThalabTheme.foxOrange),
          color: _cardBg,
          initialValue: _sortType,
          onSelected: (val) async {
            setState(() => _sortType = val);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('gallery_sort_type', val.index);
            if (val == _GallerySortType.nameAsc || val == _GallerySortType.nameDesc) {
              _loadEverything(); // الترتيب بالاسم يحتاج كل العناصر
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: _GallerySortType.newest, child: Text('الأحدث أولاً')),
            PopupMenuItem(value: _GallerySortType.oldest, child: Text('الأقدم أولاً')),
            PopupMenuItem(value: _GallerySortType.nameAsc, child: Text('الاسم أبجدياً (أ - ي)')),
            PopupMenuItem(value: _GallerySortType.nameDesc, child: Text('الاسم أبجدياً (ي - أ)')),
          ],
        ),
        PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, color: ThalabTheme.foxOrange),
          color: _cardBg,
          onSelected: (v) {
            if (v == 'cols') _setColumns(_gridColumns >= 5 ? 2 : _gridColumns + 1);
            if (v == 'refresh') _loadAssets();
            if (v == 'select') {
              setState(() => _isSelectionMode = true);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'select',
              child: Row(children: [Icon(Icons.checklist_rounded, size: 20), SizedBox(width: 10), Text('تحديد')]),
            ),
            PopupMenuItem(
              value: 'cols',
              child: Row(children: [
                const Icon(Icons.grid_view_rounded, size: 20),
                const SizedBox(width: 10),
                Text('حجم المصغّرات ($_gridColumns)'),
              ]),
            ),
            const PopupMenuItem(
              value: 'refresh',
              child: Row(children: [Icon(Icons.refresh_rounded, size: 20), SizedBox(width: 10), Text('تحديث المعرض')]),
            ),
          ],
        ),
      ],
    );
  }

  String _albumTitle(_AlbumMeta m) => m.path.isAll ? 'كل الوسائط' : m.path.name;

  Widget _buildBody(List<AssetEntity> list) {
    final showAlbums = _selectedCategory == 3 && _selectedAlbum == null;
    // لو المحتوى المفلتر (فيديوهات/بحث...) أقصر من الشاشة نكمّل التحميل تلقائيًا
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || showAlbums || _loadingMore || !_hasMoreToLoad) return;
      if (_scroll.hasClients && _scroll.position.maxScrollExtent < 700) _loadMore();
    });
    final groups = (!showAlbums && list.isNotEmpty && !_flatSort) ? _groupByDay(list) : <_DayGroup>[];

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: RefreshIndicator(
        color: ThalabTheme.foxOrange,
        onRefresh: () => _loadAssets(silent: true),
        child: Scrollbar(
          controller: _scroll,
          interactive: true,
          child: CustomScrollView(
            controller: _scroll,
            physics: _pinching
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (_isLimited) SliverToBoxAdapter(child: _limitedBanner()),
              if (!_inAlbumView && !_searching) SliverToBoxAdapter(child: _statsCard()),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedBarDelegate(
                  height: 58,
                  background: _isDark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground,
                  child: _categoryBar(),
                ),
              ),
              if (showAlbums)
                _albumsSliver()
              else if (list.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _emptyState())
              else if (_flatSort)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                  sliver: _gridSliver(list, List<int>.generate(list.length, (i) => i)),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      for (final g in groups) ...[
                        SliverToBoxAdapter(child: _dayHeader(g, list)),
                        _gridSliver(list, g.indices),
                      ],
                    ],
                  ),
                ),
              if (_loadingMore || (!showAlbums && _hasMoreToLoad))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 120),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: ThalabTheme.foxOrange),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _hasMoreToLoad {
    if (_selectedCategory == 4) return false;
    if (_inAlbumView) return _albumAssets.length < _albumTotal;
    return _allAssets.length < _allTotal;
  }

  Widget _limitedBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('الوصول للوسائط محدود — بعض صورك غير ظاهرة.',
                style: TextStyle(fontSize: 12.5, height: 1.4)),
          ),
          TextButton(
            onPressed: () async {
              await PhotoManager.presentLimited();
              _loadAssets(silent: true);
            },
            child: const Text('إدارة', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _statsCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [ThalabTheme.foxOrange.withValues(alpha: _isDark ? 0.22 : 0.12), _cardBg],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            const FoxMascot(size: 46, mood: FoxMood.camera),
            _MiniStatChip(
              icon: Icons.photo_rounded,
              label: 'الصور',
              count: '$_imageTotal',
              onTap: () => _goCategory(1),
            ),
            Container(width: 1, height: 22, color: _borderColor),
            _MiniStatChip(
              icon: Icons.videocam_rounded,
              label: 'الفيديو',
              count: '$_videoTotal',
              onTap: () => _goCategory(2),
            ),
            Container(width: 1, height: 22, color: _borderColor),
            _MiniStatChip(
              icon: Icons.favorite_rounded,
              label: 'المفضلة',
              count: '${_favoriteIds.length}',
              onTap: () => _goCategory(4),
            ),
          ],
        ),
      ),
    );
  }

  void _goCategory(int idx) {
    setState(() {
      _selectedCategory = idx;
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (idx == 4) _loadFavAssets();
  }

  Widget _categoryBar() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      scrollDirection: Axis.horizontal,
      itemCount: _categories.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, idx) {
        final selected = _selectedCategory == idx;
        final color = _categoryColors[idx];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _goCategory(idx),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(colors: [color, color.withValues(alpha: 0.7)])
                  : null,
              color: selected ? null : _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: selected ? Colors.transparent : _borderColor),
              boxShadow: selected
                  ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_categoryIcons[idx], size: 18, color: selected ? Colors.white : color),
                const SizedBox(width: 6),
                Text(
                  _categories[idx],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                    color: selected ? Colors.white : _textColor,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _emptyState() {
    String msg;
    if (_query.trim().isNotEmpty) {
      msg = 'لا نتائج للبحث "${_query.trim()}"';
    } else if (_selectedCategory == 5) {
      msg = 'لا توجد لقطات شاشة ضمن الوسائط المحمّلة';
    } else if (_selectedCategory == 6) {
      msg = 'ستظهر هنا الصور والفيديوهات التي تعدّلها بالثعلب ✨';
    } else if (_selectedCategory == 4) {
      msg = 'لا توجد صور أو فيديوهات في المفضلة بعد 💛\nاضغط النجمة داخل أي صورة لإضافتها';
    } else {
      msg = 'لا توجد وسائط في هذا القسم';
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FoxMascot(size: 96, mood: FoxMood.sleepy),
            const SizedBox(height: 14),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: TextStyle(color: thalabMuted(context), fontSize: 14, height: 1.6, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionPlaceholder() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const FoxMascot(size: 120, mood: FoxMood.camera),
            const SizedBox(height: 16),
            const Text('السماح بالوصول إلى الصور والفيديوهات',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'لعرض صورك وفيديوهاتك وتنظيم الألبومات وتحريرها مباشرة داخل تطبيق الثعلب، يرجى منح صلاحية الوصول للوسائط.',
              textAlign: TextAlign.center,
              style: TextStyle(color: thalabMuted(context), fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () async {
                final ps = await PhotoManager.requestPermissionExtend();
                if (!ps.isAuth && !ps.hasAccess) await PhotoManager.openSetting();
                _loadAssets();
              },
              icon: const Icon(Icons.lock_open_rounded),
              label: const Text('منح الصلاحية الآن', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  /// صيغة عربية صحيحة للعدد: عنصر / عنصران / 3 عناصر / 11 عنصراً
  String _countAr(int n) {
    if (n == 0) return 'فارغ';
    if (n == 1) return 'عنصر واحد';
    if (n == 2) return 'عنصران';
    if (n >= 3 && n <= 10) return '$n عناصر';
    return '$n عنصراً';
  }

  Widget _albumsSliver() {
    if (_albums.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _emptyState());
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.92,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final meta = _albums[index];
            return FadeSlideIn(
              delay: Duration(milliseconds: (index % 8) * 45),
              child: PressableScale(
                onTap: () => _openAlbum(meta),
                child: Container(
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(21)),
                          child: meta.cover == null
                              ? Container(
                                  color: _borderColor.withValues(alpha: 0.3),
                                  child: Icon(Icons.folder_rounded, size: 42, color: ThalabTheme.foxOrange),
                                )
                              : AssetThumb(asset: meta.cover!, size: 360),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _albumTitle(meta),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _countAr(meta.count),
                                style: TextStyle(
                                    color: ThalabTheme.foxOrange, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
          childCount: _albums.length,
        ),
      ),
    );
  }

  List<_DayGroup> _groupByDay(List<AssetEntity> list) {
    final groups = <_DayGroup>[];
    String? lastKey;
    for (var i = 0; i < list.length; i++) {
      final d = list[i].createDateTime;
      final key = '${d.year}-${d.month}-${d.day}';
      if (key != lastKey) {
        groups.add(_DayGroup(_dayLabel(d), <int>[]));
        lastKey = key;
      }
      groups.last.indices.add(i);
    }
    return groups;
  }

  Widget _gridSliver(List<AssetEntity> list, List<int> indices) {
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _gridColumns,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, j) => _mediaTile(list, indices[j]),
        childCount: indices.length,
      ),
    );
  }

  Widget _dayHeader(_DayGroup g, List<AssetEntity> list) {
    final allSel = _isSelectionMode && g.indices.every((i) => _selected.containsKey(list[i].id));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _toggleDay(list, g.indices),
      onTap: _isSelectionMode ? () => _toggleDay(list, g.indices) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Row(
          children: [
            Text(g.label, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${g.indices.length}',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ThalabTheme.foxOrange)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 1.2, color: ThalabTheme.foxOrange.withValues(alpha: 0.2))),
            if (_isSelectionMode) ...[
              const SizedBox(width: 8),
              Icon(
                allSel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: allSel ? ThalabTheme.foxOrange : thalabMuted(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = (today.difference(day).inHours / 24).round();
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    if (diff == 2) return 'أول أمس';
    if (diff < 7) return 'منذ $diff أيام';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _formatDuration(int seconds) {
    final h = seconds ~/ 3600;
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _mediaTile(List<AssetEntity> list, int index) {
    final asset = list[index];
    final isVideo = asset.type == AssetType.video;
    final isFav = _favoriteIds.contains(asset.id);
    final isSelected = _selected.containsKey(asset.id);
    // مصغّرة أكبر لما الأعمدة قليلة
    final thumbSize = _gridColumns <= 2 ? 480 : (_gridColumns == 3 ? 340 : 240);

    return PressableScale(
      pressedScale: 0.94,
      haptic: false,
      onLongPress: () => _toggleSelection(asset),
      onTap: () {
        if (_isSelectionMode) {
          _toggleSelection(asset);
        } else {
          _openViewer(list, index);
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedScale(
              scale: isSelected ? 0.86 : 1.0,
              duration: const Duration(milliseconds: 150),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isSelected ? 10 : 0),
                child: AssetThumb(asset: asset, size: thumbSize),
              ),
            ),
            if (isVideo)
              PositionedDirectional(
                bottom: 5,
                end: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 13),
                      const SizedBox(width: 2),
                      Text(
                        _formatDuration(asset.duration),
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            if (isFav && !isSelected)
              const PositionedDirectional(
                top: 5,
                start: 5,
                child: Icon(Icons.favorite_rounded, color: Colors.redAccent, size: 16,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 4)]),
              ),
            if (_isSelectionMode)
              PositionedDirectional(
                top: 5,
                end: 5,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? ThalabTheme.foxOrange : Colors.black26,
                    border: Border.all(color: Colors.white, width: 1.6),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.check_rounded, size: 14, color: isSelected ? Colors.white : Colors.transparent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Color background;
  final Widget child;
  _PinnedBarDelegate({required this.height, required this.background, required this.child});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: overlapsContent ? background.withValues(alpha: 0.96) : Colors.transparent,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedBarDelegate old) =>
      old.child != child || old.background != background || old.height != height;
}

class _MiniStatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String count;
  final VoidCallback onTap;

  const _MiniStatChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: ThalabTheme.foxOrange),
                const SizedBox(width: 4),
                Text(count, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              ],
            ),
            Text(label, style: TextStyle(fontSize: 11, color: thalabMuted(context))),
          ],
        ),
      ),
    );
  }
}
