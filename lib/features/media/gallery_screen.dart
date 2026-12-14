import 'dart:async';
import 'dart:io' show File, Platform;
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
import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/haptics.dart';
import '../../core/tab_back_guard.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'gallery_filter.dart';
import 'gallery_grid.dart';
import 'gallery_grouping.dart';
import 'gallery_trash.dart';
import 'gallery_trash_screen.dart';
import 'gallery_collage_screen.dart';
import 'gallery_compare.dart';
import 'gallery_compare_screen.dart';
import 'gallery_dupes.dart';
import 'gallery_organize.dart';
import 'gallery_private_album.dart';
import 'gallery_smart_album_sheet.dart';
import 'gallery_smart_albums.dart';
import 'media_file_info.dart';
import 'media_events.dart';
import 'media_thumb_cache.dart';
import 'media_viewer_screen.dart';
import 'photo_stories_screen.dart';

class GalleryScreen extends StatefulWidget {
  final int
      initialCategoryIndex; // 0: الكل, 1: الصور, 2: الفيديوهات, 3: الألبومات, 4: المفضلة, 12: ألبومي الخاص

  /// حقن للاختبار: بديل مصادقة بوابة «ألبومي الخاص» الحقيقية.
  final Future<bool> Function()? privateAuthOverride;
  const GalleryScreen({
    super.key,
    this.initialCategoryIndex = 0,
    this.privateAuthOverride,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen>
    with WidgetsBindingObserver {
  static const int _pageSize = 240;
  static const String _favKey = 'gallery_favorite_ids';

  late int _selectedCategory;
  int _gridColumns = 3;
  bool _isLoading = true;
  bool _hasPermission = false;
  bool _isLimited = false;
  bool _isExportingPdf = false;
  GallerySort _sortType = GallerySort.newest;
  GalleryGrouping _grouping = GalleryGrouping.day;
  GalleryAlbumSort _albumSort = GalleryAlbumSort.countDesc;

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
  List<AlbumMeta> _albums = [];
  AlbumMeta? _selectedAlbum;
  List<AssetEntity> _albumAssets = [];
  int _albumTotal = 0;

  // المفضلة
  Set<String> _favoriteIds = {};
  List<AssetEntity> _favAssets = [];

  // الوسوم (تنظيم المستخدم؛ مفتاح جهازي مستبعد من النسخة الاحتياطية —
  // القرار موثّق في gallery_organize.dart)
  GalleryTags _tags = GalleryTags.empty;
  String? _selectedTag; // null = كل الموسوم

  // الألبومات الذكية (G1): قواعد صريحة محفوظة، عضويتها تُحسب من
  // المكتبة المحمّلة عند العرض. قرار النسخة الاحتياطية موثّق في
  // gallery_smart_albums.dart (القواعد تدخل، الوسائط/المعرّفات لا).
  SmartAlbums _smartAlbums = SmartAlbums.empty;
  String? _selectedSmartAlbumId;

  // «ألبومي الخاص» (G5): إخفاء داخل التطبيق خلف بوابة بصمة/رمز
  // جهاز، لا تشفير — القرار والصدق في gallery_private_album.dart.
  // المخفي يخرج من كل عرض عام (شبكة/بحث/مفضلة/وسوم/ذكريات/
  // مكررات/ألبومات ذكية/أغلفة) ولا يظهر إلا في فئته بعد الفتح،
  // ويُقفل عند مغادرة الفئة أو خروج التطبيق للخلفية.
  PrivateAlbumData _private = PrivateAlbumData.empty;
  Set<String> _privateAlbumMembers = {};
  List<AssetEntity> _privateAssets = [];
  Map<String, String> _privateAlbumNames = {};
  bool _privateUnlocked = false;
  bool _privateAuthBusy = false;

  bool get _inPrivateCategory => _selectedCategory == 12;
  Set<String> get _hiddenIds => {..._private.assetIds, ..._privateAlbumMembers};
  bool _isHidden(String id) => isPrivateHidden(
        id,
        assetIds: _private.assetIds,
        albumMemberIds: _privateAlbumMembers,
      );

  // البحث
  bool _searching = false;
  String _query = '';
  GalleryFilter _filter = const GalleryFilter();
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

  // تحقق المكررات الاختياري: أدلة ذاكرة فقط (حجم + بصمة عينة)،
  // لا تُحفظ ولا تدخل نسخة احتياطية، وتُنسى بإغلاق الشاشة.
  final Map<String, GalleryDupEvidence> _dupEvidence = {};
  final Set<String> _dupUnreadable = {};
  bool _verifyingDups = false;
  int _verifyDone = 0;
  int _verifyTotal = 0;
  int _verifyToken = 0;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  // عدد الفئات ثابت (0-6 أساسية، 7-10 وسوم/ذكريات/مكررات/ذكية،
  // 11 قصصي G3 تفتح شاشتها ولا تفلتر الشبكة، 12 ألبومي الخاص G5
  // المقفل ببوابة الجهاز)؛ أسماؤها من ARB.
  static const int _categoryCount = 13;
  static final List<Color> _categoryColors = [
    ThalabTheme.foxOrange,
    Color(0xFF1E7E6C),
    Color(0xFF7C3AED),
    Color(0xFF0F766E),
    Color(0xFFBE123C),
    Color(0xFF2563EB),
    ThalabTheme.foxOrange,
    Color(0xFFB45309),
    Color(0xFFDB2777),
    Color(0xFF475569),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFF475569),
  ];
  static const List<IconData> _categoryIcons = [
    Icons.apps_rounded,
    Icons.photo_rounded,
    Icons.videocam_rounded,
    Icons.photo_album_rounded,
    Icons.favorite_rounded,
    Icons.screenshot_rounded,
    Icons.auto_fix_high_rounded,
    Icons.sell_rounded,
    Icons.history_rounded,
    Icons.content_copy_rounded,
    Icons.auto_awesome_rounded,
    Icons.slideshow_rounded,
    Icons.lock_rounded,
  ];

  String _categoryLabel(AppLocalizations l10n, int idx) => switch (idx) {
        1 => l10n.galleryCategoryPhotos,
        2 => l10n.galleryCategoryVideos,
        3 => l10n.galleryCategoryAlbums,
        4 => l10n.galleryCategoryFavorites,
        5 => l10n.galleryCategoryScreenshots,
        6 => l10n.galleryCategoryThalabEdits,
        7 => l10n.galleryTagsCategory,
        8 => l10n.galleryMemoriesCategory,
        9 => l10n.galleryDuplicatesCategory,
        10 => l10n.gallerySmartCategory,
        11 => l10n.storiesTitle,
        12 => l10n.privateAlbumTitle,
        _ => l10n.commonAll,
      };

  // ───────────────────────── دورة الحياة ─────────────────────────

  @override
  void initState() {
    super.initState();
    _selectedCategory =
        widget.initialCategoryIndex.clamp(0, _categoryCount - 1);
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addObserver(this);
    _loadAssets();
    // أي تغيير في وسائط الجهاز (تصوير/حذف/حفظ من التطبيق) يحدّث المعرض بصمت
    PhotoManager.addChangeCallback(_onMediaChanged);
    MediaEvents.revision.addListener(_onRevision);
    _savedSub = MediaEvents.savedStream.listen(_onSavedAsset);
    PhotoManager.startChangeNotify();
  }

  @override
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // خروج التطبيق للخلفية يقفل «ألبومي الخاص» فورًا: العودة
    // تحتاج بصمة/رمزًا من جديد، فلا يبقى مفتوحًا لمن يمسك الهاتف.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (_privateUnlocked && mounted) {
        setState(() {
          _privateUnlocked = false;
          _isSelectionMode = false;
          _selected.clear();
        });
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _verifyToken++; // إلغاء أي تحقق جارٍ عند إغلاق الشاشة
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
    final savedTags = GalleryTags.decode(prefs.getString(galleryTagsPrefsKey));
    final savedSmartAlbums =
        SmartAlbums.decode(prefs.getString(gallerySmartAlbumsPrefsKey));
    final savedPrivate = PrivateAlbumStore.decode(
      prefs.getStringList(PrivateAlbumStore.assetIdsKey),
      prefs.getStringList(PrivateAlbumStore.albumIdsKey),
    );
    final savedCols =
        (prefs.getInt('gallery_grid_cols') ?? 3).clamp(2, 6).toInt();
    final savedSortIdx = prefs.getInt('gallery_sort_type') ?? 0;
    final savedGrouping = GalleryGrouping.values[
        (prefs.getInt('gallery_grouping') ?? 0)
            .clamp(0, GalleryGrouping.values.length - 1)];
    final savedAlbumSort = GalleryAlbumSort.values[
        (prefs.getInt('gallery_album_sort') ?? 0)
            .clamp(0, GalleryAlbumSort.values.length - 1)];

    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.isAuth && !ps.hasAccess) {
      if (!mounted) return;
      setState(() {
        _favoriteIds = savedFavs;
        _tags = savedTags;
        _smartAlbums = savedSmartAlbums;
        _private = savedPrivate;
        _gridColumns = savedCols;
        _sortType = GallerySort
            .values[savedSortIdx.clamp(0, GallerySort.values.length - 1)];
        _grouping = savedGrouping;
        _albumSort = savedAlbumSort;
        _hasPermission = false;
        _isLoading = false;
      });
      return;
    }

    try {
      final filter = FilterOptionGroup(
        orders: [
          const OrderOption(type: OrderOptionType.createDate, asc: false)
        ],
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
        final want =
            silent ? math.max(_allAssets.length, _pageSize) : _pageSize;
        final end = math.min(total, want);
        if (end > 0) {
          loaded = await allPath.getAssetListRange(start: 0, end: end);
        }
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
        _tags = savedTags;
        _smartAlbums = savedSmartAlbums;
        _private = savedPrivate;
        _gridColumns = savedCols;
        _sortType = GallerySort
            .values[savedSortIdx.clamp(0, GallerySort.values.length - 1)];
        _grouping = savedGrouping;
        _albumSort = savedAlbumSort;
        _hasPermission = true;
        _isLimited = ps == PermissionState.limited;
        _allPath = allPath;
        _allAssets = loaded;
        _allTotal = total;
        _imageTotal = imgs;
        _videoTotal = vids;
        _isLoading = false;
      });

      // عضوية الألبومات المخفية كاملة تُحسب الآن فتشمل ما أُضيف
      // إليها بعد إخفائها؛ والألبوم المخفي نفسه لا يظهر في القائمة.
      final privateMembers = <String>{};
      final privateNames = <String, String>{};
      for (final path in paths) {
        if (!savedPrivate.albumIds.contains(path.id) || path.isAll) {
          continue;
        }
        privateNames[path.id] = path.name;
        try {
          final count = await path.assetCountAsync;
          if (count > 0) {
            final members =
                await path.getAssetListRange(start: 0, end: count);
            privateMembers.addAll(members.map((a) => a.id));
          }
        } catch (e) {
          debugPrint('private album members: $e');
        }
      }
      final hiddenNow = {...savedPrivate.assetIds, ...privateMembers};

      // الألبومات: عدد + غلاف مرة واحدة (بدل FutureBuilder يتكرر مع كل إعادة بناء)
      // الغلاف أول عنصر غير مخفي: غلاف مخفي كان سيسرّب صورته.
      final metas = <AlbumMeta>[];
      for (final p in paths) {
        if (savedPrivate.albumIds.contains(p.id) && !p.isAll) continue;
        try {
          final c = await p.assetCountAsync;
          if (c == 0) continue;
          final first = await p.getAssetListRange(
            start: 0,
            end: math.min(c, hiddenNow.isEmpty ? 1 : 30),
          );
          final cover = first.where((a) => !hiddenNow.contains(a.id));
          metas.add(AlbumMeta(p, c, cover.isEmpty ? null : cover.first));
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
        _privateAlbumMembers = privateMembers;
        _privateAlbumNames = privateNames;
        _albums = metas;
        if (_selectedAlbum != null) {
          final still =
              metas.where((m) => m.path.id == _selectedAlbum!.path.id);
          _selectedAlbum = still.isEmpty ? null : still.first;
        }
      });
      if (_selectedSmartAlbumId != null &&
          _smartAlbums.byId(_selectedSmartAlbumId) == null) {
        _selectedSmartAlbumId = null;
      }
      if (_selectedAlbum != null) await _reloadAlbum(silent: true);
      await _loadFavAssets();
      await _loadPrivateAssets();
      // «ألبومي الخاص» يُحلّ بمعرّفاته فقط؛ تحميل المكتبة كلها
      // عنده بلا حاجة ويوسّع ما في الذاكرة بلا داعٍ.
      if (_selectedCategory >= 7 && !_inPrivateCategory) {
        _loadEverything();
      }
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

  Future<void> _openAlbum(AlbumMeta meta) async {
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

  // ───────────────────────── ألبومي الخاص (G5) ─────────────────────────

  /// حلّ عناصر الألبوم الخاص بمعرّفاتها (فردي + عضوية ألبومات
  /// مخفية) وتنقية معرّفات ملفات حُذفت من الجهاز من القائمة
  /// الفردية، كتنقية المفضلة. لا تُعرض النتيجة إلا بعد الفتح.
  Future<void> _loadPrivateAssets() async {
    final ids = _hiddenIds.toList();
    if (ids.isEmpty) {
      if (mounted) setState(() => _privateAssets = []);
      return;
    }
    final byId = {for (final a in _allAssets) a.id: a};
    final out = <AssetEntity>[];
    final missingIndividual = <String>[];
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
        } else if (_private.assetIds.contains(id)) {
          missingIndividual.add(id);
        }
      } catch (_) {
        if (_private.assetIds.contains(id)) missingIndividual.add(id);
      }
    }
    out.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    if (!mounted) return;
    if (missingIndividual.isNotEmpty) {
      _private = _private.copyWith(
        assetIds: {..._private.assetIds}..removeAll(missingIndividual),
      );
      await PrivateAlbumStore.save(_private);
    }
    if (mounted) setState(() => _privateAssets = out);
  }

  Future<void> _unlockPrivate() async {
    if (_privateAuthBusy) return;
    final l10n = AppLocalizations.of(context);
    _privateAuthBusy = true;
    final available = widget.privateAuthOverride != null ||
        await privateAlbumGateAvailable();
    if (!available) {
      _privateAuthBusy = false;
      if (mounted) _snack(l10n.privateAlbumGateUnavailable);
      return;
    }
    final ok = await authenticatePrivateAlbum(
      reason: l10n.privateAlbumAuthReason,
      override: widget.privateAuthOverride,
    );
    _privateAuthBusy = false;
    if (!mounted) return;
    if (ok) {
      Haptics.selectionClick();
      setState(() => _privateUnlocked = true);
      await _loadPrivateAssets();
    } else {
      _snack(l10n.privateAlbumUnlockFailed);
    }
  }

  void _lockPrivate() {
    setState(() {
      _privateUnlocked = false;
      _isSelectionMode = false;
      _selected.clear();
    });
    Haptics.selectionClick();
  }

  /// بوابة قبل أي إخفاء: بلا بصمة/رمز جهاز لا إخفاء، حتى لا
  /// يُحبس ما أُخفي بلا وسيلة فتح.
  Future<bool> _privateGateReady() async {
    if (widget.privateAuthOverride != null) return true;
    if (await privateAlbumGateAvailable()) return true;
    if (mounted) {
      _snack(AppLocalizations.of(context).privateAlbumGateUnavailable);
    }
    return false;
  }

  Future<bool> _confirmHide(String actionLabel) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.privateAlbumHideConfirmTitle),
        content: Text(l10n.privateAlbumHideConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  Future<void> _hideSelected() async {
    if (_selected.isEmpty) return;
    if (!await _privateGateReady() || !mounted) return;
    final l10n = AppLocalizations.of(context);
    if (!await _confirmHide(l10n.privateAlbumHideAction)) return;
    final ids = _selected.keys.toSet();
    _private = _private.copyWith(assetIds: {..._private.assetIds, ...ids});
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    setState(() {
      _isSelectionMode = false;
      _selected.clear();
    });
    await _loadPrivateAssets();
    if (mounted) _snack(l10n.privateAlbumHiddenCount(ids.length));
  }

  Future<void> _unhideSelected() async {
    if (_selected.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ids = _selected.keys.toSet();
    _private = _private.copyWith(
      assetIds: {..._private.assetIds}..removeAll(ids),
    );
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    final stillHidden = ids.where(_privateAlbumMembers.contains).length;
    setState(() {
      _isSelectionMode = false;
      _selected.clear();
    });
    await _loadPrivateAssets();
    if (!mounted) return;
    _snack(stillHidden > 0
        ? l10n.privateAlbumStillHiddenByAlbum
        : l10n.privateAlbumUnhiddenCount(ids.length));
  }

  Future<void> _hideAlbum(AlbumMeta meta) async {
    if (meta.path.isAll) return;
    if (!await _privateGateReady() || !mounted) return;
    final l10n = AppLocalizations.of(context);
    if (!await _confirmHide(l10n.privateAlbumHideAlbum)) return;
    _private = _private.copyWith(
      albumIds: {..._private.albumIds, meta.path.id},
    );
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    setState(() {
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    await _loadAssets(silent: true);
    if (mounted) {
      _snack(l10n.privateAlbumAlbumHidden(galleryAlbumTitle(l10n, meta)));
    }
  }

  Future<void> _unhideAlbum(String albumId) async {
    final l10n = AppLocalizations.of(context);
    final name = _privateAlbumNames[albumId] ?? '';
    _private = _private.copyWith(
      albumIds: {..._private.albumIds}..remove(albumId),
    );
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    await _loadAssets(silent: true);
    if (mounted) _snack(l10n.privateAlbumAlbumUnhidden(name));
  }

  /// ترجمة أصل لبيانات وصفية بلا موقع/مسار (الخصوصية بالبناء).
  GalleryAssetMeta _assetMetaOf(AssetEntity a) => GalleryAssetMeta(
        id: a.id,
        title: a.title ?? '',
        isVideo: a.type == AssetType.video,
        created: a.createDateTime,
        width: a.orientatedWidth,
        height: a.orientatedHeight,
        durationSeconds: a.type == AssetType.video ? a.duration : 0,
      );

  Future<void> _saveTags() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(galleryTagsPrefsKey, _tags.encode());
  }

  // ───────────────────────── الألبومات الذكية (G1) ─────────────────────────

  SmartAlbumRule? get _selectedSmartAlbum =>
      _selectedCategory == 10 ? _smartAlbums.byId(_selectedSmartAlbumId) : null;

  bool get _inSmartAlbumView => _selectedSmartAlbum != null;

  /// ترجمة أصل لقواعد الألبوم الذكي: وجود موقع فقط بلا إحداثيات.
  /// أندرويد 10+ يحجب موقع MediaStore من القوائم أصلًا، فغيابه هناك
  /// «غير معروف» لا «بدون موقع»؛ على iOS غيابه يعني فعلًا لا موقع.
  /// لا نقرأ EXIF كل ملف لملء الفراغ: بطيء ويمس موقعًا لا نحتاجه.
  SmartAlbumAssetMeta _smartMetaOf(AssetEntity a) => SmartAlbumAssetMeta(
        media: GalleryMediaMeta(
          title: a.title ?? '',
          folder: a.relativePath ?? '',
          isVideo: a.type == AssetType.video,
          created: a.createDateTime,
          width: a.orientatedWidth,
          height: a.orientatedHeight,
          durationSeconds: a.duration,
          isFavorite: _favoriteIds.contains(a.id),
        ),
        tags: _tags.tagsFor(a.id),
        hasLocation: a.latLng != null
            ? true
            : (Platform.isIOS || Platform.isMacOS ? false : null),
      );

  /// أعضاء الألبوم الذكي بلا المخفي: غلافه وعدده من هذه القائمة،
  /// فدخول مخفي فيها كان سيسرّب صورته وعددًا يشمله.
  List<AssetEntity> _smartMembers(SmartAlbumRule rule) => smartAlbumMembers(
        rule,
        _allAssets.where((a) => !_isHidden(a.id)).toList(),
        _smartMetaOf,
      );

  Future<void> _saveSmartAlbums() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(gallerySmartAlbumsPrefsKey, _smartAlbums.encode());
  }

  Future<void> _createOrEditSmartAlbum([SmartAlbumRule? existing]) async {
    // المعاينة والعضوية يحتاجان المكتبة كلها لا أول صفحة.
    await _loadEverything();
    if (!mounted) return;
    // بيانات المعاينة تُبنى مرة واحدة؛ كل ضغطة في الورقة تعيد
    // المطابقة فقط لا ترجمة المكتبة كلها من جديد.
    final metas = _allAssets.map(_smartMetaOf).toList();
    final saved = await showSmartAlbumEditor(
      context,
      existing: existing,
      loadedCount: metas.length,
      countMatches: (draft) => smartAlbumMembers(draft, metas, (m) => m).length,
    );
    if (saved == null || !mounted) return;
    final next = _smartAlbums.upsert(saved);
    if (identical(next, _smartAlbums) && existing == null) return;
    setState(() {
      _smartAlbums = next;
      _selectedCategory = 10;
      _selectedSmartAlbumId = saved.id;
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    await _saveSmartAlbums();
    if (mounted) _snack(AppLocalizations.of(context).gallerySmartSaved);
  }

  Future<void> _deleteSmartAlbum(SmartAlbumRule rule) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.gallerySmartDeleteTitle,
            style: const TextStyle(fontWeight: FontWeight.w900)),
        content: Text(l10n.gallerySmartDeleteBody(rule.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _smartAlbums = _smartAlbums.remove(rule.id);
      if (_selectedSmartAlbumId == rule.id) _selectedSmartAlbumId = null;
    });
    await _saveSmartAlbums();
    _snack(l10n.gallerySmartDeleted(rule.name));
  }

  void _openSmartAlbum(SmartAlbumRule rule) {
    setState(() {
      _selectedCategory = 10;
      _selectedSmartAlbumId = rule.id;
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _loadEverything();
  }

  /// ورقة وسوم التحديد: شرائح تبديل للوسوم الموجودة + إدخال جديد.
  /// التبديل فوري الحفظ؛ لا زر تأكيد يضيع عمل المستخدم إن أغلق الورقة.
  Future<void> _showTagsSheet() async {
    final ids = _selected.keys.toList();
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          Future<void> apply(GalleryTags next) async {
            setState(() => _tags = next);
            setSheet(() {});
            await _saveTags();
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              ThalabSpacing.xxxl,
              ThalabSpacing.xxl,
              ThalabSpacing.xxxl,
              MediaQuery.of(sheetCtx).viewInsets.bottom + ThalabSpacing.xxxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.galleryTagsSheetTitle('${ids.length}'),
                    style: const TextStyle(
                        fontSize: ThalabType.title,
                        fontWeight: ThalabType.heavy),
                  ),
                ),
                const SizedBox(height: ThalabSpacing.xl),
                if (_tags.allTags.isEmpty)
                  Text(l10n.galleryTagsEmptySheet,
                      style: TextStyle(color: thalabMuted(sheetCtx)))
                else
                  Wrap(
                    spacing: ThalabSpacing.md,
                    runSpacing: ThalabSpacing.md,
                    children: [
                      for (final entry in _tags.allTags)
                        Semantics(
                          label: l10n.galleryTagChipSemantics(
                              entry.tag, '${entry.count}'),
                          child: FilterChip(
                            label: Text(entry.tag),
                            selected: _tags.allHaveTag(ids, entry.tag),
                            onSelected: (on) => apply(on
                                ? _tags.addTags(ids, [entry.tag])
                                : _tags.removeTag(ids, entry.tag)),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: ThalabSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        textInputAction: TextInputAction.done,
                        maxLength: galleryTagMaxLength * 3,
                        decoration: InputDecoration(
                          hintText: l10n.galleryTagsHint,
                          counterText: '',
                          prefixIcon: const Icon(Icons.sell_rounded),
                        ),
                        onSubmitted: (_) async {
                          final parsed = parseGalleryTagsInput(ctrl.text);
                          if (parsed.isEmpty) return;
                          ctrl.clear();
                          await apply(_tags.addTags(ids, parsed));
                        },
                      ),
                    ),
                    const SizedBox(width: ThalabSpacing.md),
                    FilledButton(
                      onPressed: () async {
                        final parsed = parseGalleryTagsInput(ctrl.text);
                        if (parsed.isEmpty) return;
                        ctrl.clear();
                        await apply(_tags.addTags(ids, parsed));
                      },
                      child: Text(l10n.galleryTagsAdd),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    ctrl.dispose();
    if (mounted) _snack(l10n.galleryTagsSaved);
  }

  // ───────────────────────── القوائم المعروضة ─────────────────────────

  bool get _inAlbumView => _selectedCategory == 3 && _selectedAlbum != null;

  /// الترتيب غير الزمني لا يُجمَّع بالأيام.
  bool get _flatSort =>
      _sortType != GallerySort.newest && _sortType != GallerySort.oldest;

  GalleryMediaMeta _metaOf(AssetEntity a) => GalleryMediaMeta(
        title: a.title ?? '',
        folder: (a.relativePath?.isNotEmpty ?? false)
            ? a.relativePath!
            : (_inAlbumView ? _selectedAlbum!.path.name : ''),
        isVideo: a.type == AssetType.video,
        created: a.createDateTime,
        width: a.orientatedWidth,
        height: a.orientatedHeight,
        durationSeconds: a.duration,
        isFavorite: _favoriteIds.contains(a.id),
      );

  List<AssetEntity> get _displayedAssets {
    List<AssetEntity> base;
    if (_inPrivateCategory) {
      // «ألبومي الخاص» مقفلًا لا يعرض شيئًا أبدًا، ومفتوحًا يعرض
      // المخفي وحده (بحثه داخل القسم بعد الفتح فقط).
      base = _privateUnlocked
          ? List<AssetEntity>.from(_privateAssets)
          : <AssetEntity>[];
    } else if (_inAlbumView) {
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
            return t.contains('screenshot') ||
                t.contains('screen_shot') ||
                t.contains('لقطة');
          }).toList();
          break;
        case 6:
          base = _allAssets
              .where((a) => (a.title ?? '').startsWith('Thalab_'))
              .toList();
          break;
        case 7:
          final ids =
              _selectedTag == null ? null : _tags.assetIdsForTag(_selectedTag!);
          base = _allAssets
              .where((a) => ids == null
                  ? _tags.tagsFor(a.id).isNotEmpty
                  : ids.contains(a.id))
              .toList();
          break;
        case 8:
          // ترتيب الذكريات مقصود (الأقرب سنة أولًا) لا يفرضه ترتيب الشبكة
          final byId = {for (final a in _allAssets) a.id: a};
          base = galleryMemoriesOnThisDay(
            _allAssets.map(_assetMetaOf).toList(),
            today: DateTime.now(),
          ).map((m) => byId[m.id]).whereType<AssetEntity>().toList();
          break;
        case 9:
          // ترتيب المجموعات مقصود (الأكبر أولًا، وداخلها الأقدم أولًا)
          final byId = {for (final a in _allAssets) a.id: a};
          base = findGalleryDuplicates(
            _allAssets
                .where((a) => !_isHidden(a.id))
                .map(_assetMetaOf)
                .toList(),
          )
              .expand((g) => g.items)
              .map((m) => byId[m.id])
              .whereType<AssetEntity>()
              .toList();
          break;
        case 10:
          final rule = _selectedSmartAlbum;
          base = rule == null ? <AssetEntity>[] : _smartMembers(rule);
          break;
        default:
          base = List<AssetEntity>.from(_allAssets);
      }
    }
    // المخفي يخرج من كل عرض عام قبل البحث والترتيب والوسوم:
    // شبكة وبحث ومفضلة ووسوم وذكريات ومكررات وألبومات ذكية
    // وألبوم عادي — قرار واحد هنا يحكمها كلها.
    if (!_inPrivateCategory && _hiddenIds.isNotEmpty) {
      base = base.where((a) => !_isHidden(a.id)).toList();
    }
    // الذكريات/المكررات بلا بحث: ترتيبها المنسّق هو العرض نفسه،
    // وفرض ترتيب الشبكة كان يبعثر المجموعات والسنوات.
    if (!_searching && (_selectedCategory == 8 || _selectedCategory == 9)) {
      return base;
    }
    // البحث أبعد من اسم الملف: مجلد/شهر/نوع/أبعاد/مفضلة + فلاتر سريعة،
    // ووسوم المستخدم تطابق أيضًا حتى لو لم يطابق اسم الملف.
    final result = applyGallery(
      base,
      _metaOf,
      query: _searching ? _query : '',
      filter: _searching ? _filter : const GalleryFilter(),
      sort: _sortType,
    );
    if (!_searching || _query.trim().isEmpty) return result;
    final q = galleryTagKey(_query.trim());
    final seen = result.map((a) => a.id).toSet();
    return [
      ...result,
      ...base.where((a) =>
          !seen.contains(a.id) &&
          _tags.tagsFor(a.id).any((t) => galleryTagKey(t).contains(q))),
    ];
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
      final allSelected =
          list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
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
      _selected.isNotEmpty &&
      _selected.values.every((a) => a.type == AssetType.image);

  bool get _allSelectedAreFav =>
      _selected.isNotEmpty && _selected.keys.every(_favoriteIds.contains);

  void _snack(String msg, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(msg),
          action: action,
          duration: const Duration(seconds: 3)));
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
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    _snack(removing
        ? l10n.galleryFavRemovedCount(n)
        : l10n.galleryFavAddedCount(n));
  }

  Future<void> _shareSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    _snack(l10n.gallerySharePreparing);
    final files = <XFile>[];
    for (final a in items) {
      try {
        final f = await a.originFile ?? await a.file;
        if (f != null) files.add(XFile(f.path));
      } catch (e) {
        debugPrint('share prepare ${a.id}: $e');
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (files.isEmpty) {
      _snack(l10n.galleryShareFailed);
      return;
    }
    try {
      await Share.shareXFiles(files);
    } catch (e) {
      _snack('${l10n.galleryShareFailed}: $e');
      return;
    }
    if (files.length < items.length) {
      _snack(l10n.gallerySharePartial(files.length, items.length));
    }
    _clearSelection();
  }

  /// حذف المحدد: نقل لسلة نظام أندرويد (قابل للاستعادة) أو حذف نهائي
  /// صريح. لا يُعلن نجاح إلا لما أعاده النظام فعلًا؛ الباقي يبقى محددًا
  /// ويُقال عدده، ورفض موافقة النظام لا يُقدَّم كحذف.
  Future<void> _deleteSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.galleryDeleteOptionsTitle(items.length),
            style: const TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (Platform.isAndroid) ...[
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, 'trash'),
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l10n.galleryMoveToTrash),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 14),
                child: Text(l10n.galleryMoveToTrashHint,
                    style: TextStyle(
                        color: thalabMuted(ctx), fontSize: 12.5, height: 1.5)),
              ),
            ],
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, 'forever'),
              icon: const Icon(Icons.delete_forever_rounded,
                  color: Colors.redAccent),
              label: Text(l10n.galleryTrashDeleteForever,
                  style: const TextStyle(color: Colors.redAccent)),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(l10n.galleryDeleteForeverHint,
                  style: TextStyle(
                      color: thalabMuted(ctx), fontSize: 12.5, height: 1.5)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'trash') {
      await _moveSelectedToTrash(items);
    } else {
      await _deleteSelectedForever(items);
    }
  }

  Future<List<String>> _moveSelectedToTrash(List<AssetEntity> items) async {
    final l10n = AppLocalizations.of(context);
    List<String> trashed;
    try {
      trashed = await PhotoManager.editor.android.moveToTrash(items);
    } catch (e) {
      debugPrint('moveToTrash: $e');
      _snack(l10n.galleryTrashUnsupported);
      return const <String>[];
    }
    if (!mounted) return const <String>[];
    final outcome = bulkOutcome(items.map((a) => a.id).toList(), trashed);
    if (outcome.noneDone) {
      _snack(l10n.galleryTrashedNone);
      return const <String>[];
    }
    // نسجل فقط ما نقله النظام فعلًا، وإلا صارت الاستعادة وهمًا.
    final now = DateTime.now();
    await const GalleryTrashStore().add(items
        .where((a) => outcome.doneIds.contains(a.id))
        .map((a) => TrashRecord.fromAsset(a, now))
        .toList());
    // مصغّرات المنقولات للسلة لا تبقى في كاش الذاكرة/القرص.
    for (final id in outcome.doneIds) {
      ThumbCache.instance.invalidate(id);
    }
    _tags = _tags.forgetAssets(outcome.doneIds);
    await _saveTags();
    _applyRemovedFromGallery(outcome);
    _snack(outcome.allDone
        ? l10n.galleryTrashedDone(outcome.done)
        : l10n.galleryTrashedPartial(outcome.done, outcome.remaining));
    _loadAssets(silent: true);
    return outcome.doneIds;
  }

  /// «قارن وصفِّ» (G2) من التحديد المتعدد — ويعمل من فئة
  /// المكررات بنفس الطريق لأن تحديدها هو التحديد نفسه. النقل
  /// للسلة يمر بمسار المعرض القائم حصرًا.
  Future<void> _openCompareCull() async {
    final l10n = AppLocalizations.of(context);
    final assets = _selected.values
        .where((a) => a.type == AssetType.image)
        .toList();
    if (assets.length < 2) return;
    if (assets.length > cullSessionCap) {
      _snack(l10n.galleryCompareTooMany(cullSessionCap));
    }
    await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => GalleryCompareScreen(
          assets: assets,
          onTrash: _moveSelectedToTrash,
        ),
      ),
    );
    if (mounted) _clearSelection();
  }

  Future<void> _deleteSelectedForever(List<AssetEntity> items) async {
    final l10n = AppLocalizations.of(context);
    List<String> deleted;
    try {
      deleted = await PhotoManager.editor
          .deleteWithIds(items.map((a) => a.id).toList());
    } catch (e) {
      _snack('${l10n.galleryDeletedNone} ($e)');
      return;
    }
    if (!mounted) return;
    final outcome = bulkOutcome(items.map((a) => a.id).toList(), deleted);
    if (outcome.noneDone) {
      _snack(l10n.galleryDeletedNone);
      return;
    }
    _applyRemovedFromGallery(outcome);
    _snack(outcome.allDone
        ? l10n.galleryDeletedDone(outcome.done)
        : l10n.galleryDeletedPartial(outcome.done, outcome.remaining));
    _loadAssets(silent: true);
  }

  /// إزالة ما نجح فعلًا من القوائم والمفضلة والتحديد؛ الباقي يبقى محددًا
  /// ليقرر المستخدم إعادة المحاولة أو الإلغاء بنفسه.
  void _applyRemovedFromGallery(BulkOutcome outcome) {
    final done = outcome.doneIds.toSet();
    setState(() {
      _allAssets.removeWhere((a) => done.contains(a.id));
      _albumAssets.removeWhere((a) => done.contains(a.id));
      _favAssets.removeWhere((a) => done.contains(a.id));
      _favoriteIds.removeAll(done);
      _allTotal = math.max(0, _allTotal - outcome.done);
      _selected.removeWhere((id, _) => done.contains(id));
      if (_selected.isEmpty) _isSelectionMode = false;
    });
    _saveFavs();
  }

  Future<void> _exportSelectedImagesToPdf() async {
    if (_isExportingPdf) return;
    final selected = _selected.values
        .where((a) => a.type == AssetType.image)
        .toList()
      ..sort((a, b) => a.createDateTime.compareTo(b.createDateTime));
    if (selected.isEmpty) return;
    const maxPdfImages = 60;
    final l10n = AppLocalizations.of(context);
    if (selected.length > maxPdfImages) {
      _snack(l10n.galleryPdfMaxImages(maxPdfImages));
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
        final bytes = await asset.thumbnailDataWithSize(ThumbnailSize(tw, th),
            quality: 85);
        if (bytes != null) {
          final image = pw.MemoryImage(bytes);
          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(16),
              build: (_) =>
                  pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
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
              ? l10n.galleryPdfSavedTo(file.path)
              : l10n.galleryPdfSavedAppFolder,
          action: SnackBarAction(
            label: l10n.commonShare,
            textColor: ThalabTheme.foxOrange,
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        );
      }
    } catch (e) {
      _snack(l10n.galleryPdfCreateFailed('$e'));
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _openViewer(List<AssetEntity> list, int initialIndex) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MediaViewerScreen(assets: list, initialIndex: initialIndex),
      ),
    );
    // تحديث بصمت: بدون سبينر ولا قفز في التمرير
    if (mounted) await _loadAssets(silent: true);
  }

  // ───────────────────────── البحث / الأعمدة ─────────────────────────

  void _startSearch() {
    setState(() => _searching = true);
    // بحث «ألبومي الخاص» المفتوح داخل عناصره المحلولة فقط.
    if (!_inPrivateCategory) _loadEverything();
  }

  void _stopSearch() {
    setState(() {
      _searching = false;
      _query = '';
      _filter = const GalleryFilter();
      _searchCtrl.clear();
    });
  }

  void _setFilter(GalleryFilter f) {
    Haptics.selectionClick();
    setState(() => _filter = f);
    if (f.isActive) _loadEverything(); // الفلترة تحتاج كل العناصر
  }

  Future<void> _setColumns(int n) async {
    final v = n.clamp(2, 6).toInt();
    if (v == _gridColumns) return;
    setState(() => _gridColumns = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_grid_cols', v);
  }

  Future<void> _setGrouping(GalleryGrouping v) async {
    if (v == _grouping) return;
    setState(() => _grouping = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_grouping', v.index);
  }

  Future<void> _setAlbumSort(GalleryAlbumSort v) async {
    if (v == _albumSort) return;
    setState(() => _albumSort = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_album_sort', v.index);
  }

  /// عنوان مجموعة زمنية: النوع من منطق التجميع النقي، والنص كله
  /// من l10n (أسماء الشهور/الأيام من ARB المشترك).
  String _groupLabel(GalleryDateGroup g) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    return switch (g.kind) {
      GalleryGroupKind.today => l10n.galleryDateToday,
      GalleryGroupKind.yesterday => l10n.galleryDateYesterday,
      GalleryGroupKind.dayBeforeYesterday => l10n.galleryDateDayBeforeYesterday,
      GalleryGroupKind.recentWeekday =>
        '${galleryWeekdayName(l10n, g.anchor)} '
            '${galleryDayMonthLabel(l10n, g.anchor, now: now)}',
      GalleryGroupKind.date =>
        galleryDayMonthLabel(l10n, g.anchor, now: now),
      GalleryGroupKind.thisMonth => l10n.galleryDateThisMonth,
      GalleryGroupKind.lastMonth => l10n.galleryDateLastMonth,
      GalleryGroupKind.month =>
        galleryMonthYearLabel(l10n, g.anchor),
    };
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
    if (_pointers.length == 2 &&
        _pinchStartDist != null &&
        _pinchStartDist! > 10) {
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
    final list = ((_selectedCategory == 3 && _selectedAlbum == null) ||
            (_selectedCategory == 10 && _selectedSmartAlbum == null))
        ? <AssetEntity>[]
        : _displayedAssets;
    final canPopNow =
        !(_isSelectionMode || _searching || _inAlbumView || _inSmartAlbumView);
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
        } else if (_inSmartAlbumView) {
          setState(() => _selectedSmartAlbumId = null);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(list),
        body: _isLoading
            ? Center(
                child: CircularProgressIndicator(color: ThalabTheme.foxOrange))
            : !_hasPermission
                ? _buildPermissionPlaceholder()
                : _buildBody(list),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    if (_isSelectionMode) {
      final allSel =
          list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
      return AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: l10n.gallerySelectionClear,
          icon: const Icon(Icons.close_rounded),
          onPressed: _clearSelection,
        ),
        title: Text(l10n.gallerySelectedCount(_selected.length)),
        actions: [
          IconButton(
            tooltip: allSel ? l10n.galleryDeselectAll : l10n.gallerySelectAll,
            icon: Icon(
                allSel ? Icons.deselect_rounded : Icons.select_all_rounded,
                color: ThalabTheme.foxOrange),
            onPressed: () => _selectAll(list),
          ),
          if (_onlyImagesSelected &&
              _selected.length >= 2 &&
              _selected.length <= 9)
            IconButton(
              tooltip: AppLocalizations.of(context).collageAction,
              icon: Icon(Icons.dashboard_rounded,
                  color: ThalabTheme.foxOrange),
              onPressed: () async {
                final assets = _selected.values.toList();
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GalleryCollageScreen(assets: assets),
                  ),
                );
                if (mounted) _clearSelection();
              },
            ),
          if (_onlyImagesSelected && _selected.length >= 2)
            IconButton(
              tooltip: l10n.galleryCompareAction,
              icon: Icon(Icons.compare_rounded,
                  color: ThalabTheme.foxOrange),
              onPressed: _openCompareCull,
            ),
          if (_onlyImagesSelected)
            IconButton(
              tooltip: l10n.galleryConvertToPdf,
              icon: _isExportingPdf
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: ThalabTheme.foxOrange))
                  : Icon(Icons.picture_as_pdf_rounded,
                      color: ThalabTheme.foxOrange),
              onPressed: _isExportingPdf ? null : _exportSelectedImagesToPdf,
            ),
          IconButton(
            tooltip: _allSelectedAreFav
                  ? l10n.galleryViewerFavoriteRemove
                  : l10n.galleryViewerFavoriteAdd,
            icon: Icon(
                _allSelectedAreFav
                    ? Icons.favorite_border_rounded
                    : Icons.favorite_rounded,
                color: Colors.redAccent),
            onPressed: _toggleFavoriteSelected,
          ),
          if (_inPrivateCategory)
            IconButton(
              tooltip: l10n.privateAlbumUnhideAction,
              icon: Icon(Icons.visibility_rounded,
                  color: ThalabTheme.foxOrange),
              onPressed: _unhideSelected,
            )
          else
            IconButton(
              tooltip: l10n.privateAlbumHideAction,
              icon: Icon(Icons.visibility_off_rounded,
                  color: ThalabTheme.foxOrange),
              onPressed: _hideSelected,
            ),
          IconButton(
            tooltip: AppLocalizations.of(context).galleryTagsAction,
            icon: Icon(Icons.sell_rounded, color: ThalabTheme.foxOrange),
            onPressed: _showTagsSheet,
          ),
          IconButton(
            tooltip: l10n.galleryShareSelected,
            icon: Icon(Icons.share_rounded, color: ThalabTheme.foxOrange),
            onPressed: _shareSelected,
          ),
          IconButton(
            tooltip: l10n.galleryDeleteSelected,
            icon: const Icon(Icons.delete_outline_rounded,
                color: Colors.redAccent),
            onPressed: _deleteSelected,
          ),
        ],
      );
    }

    if (_searching) {
      return AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: l10n.gallerySearchEnd,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _stopSearch,
        ),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.gallerySearchHint,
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
              tooltip: l10n.gallerySearchClear,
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
      leading: (_inAlbumView || _inSmartAlbumView)
          ? IconButton(
              tooltip: l10n.commonBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => setState(() {
                _selectedAlbum = null;
                _selectedSmartAlbumId = null;
              }),
            )
          : null,
      title: Text(_inAlbumView
          ? galleryAlbumTitle(l10n, _selectedAlbum!)
          : _inSmartAlbumView
              ? _selectedSmartAlbum!.name
              : _inPrivateCategory
                  ? l10n.privateAlbumTitle
                  : l10n.gallerySmartTitle),
      actions: [
        if (_inAlbumView && !_selectedAlbum!.path.isAll)
          IconButton(
            tooltip: l10n.privateAlbumHideAlbum,
            icon: Icon(Icons.visibility_off_rounded,
                color: ThalabTheme.foxOrange),
            onPressed: () => _hideAlbum(_selectedAlbum!),
          ),
        if (!_inPrivateCategory || _privateUnlocked)
          IconButton(
            tooltip: l10n.commonSearch,
            icon: Icon(Icons.search_rounded, color: ThalabTheme.foxOrange),
            onPressed: _startSearch,
          ),
        PopupMenuButton<GallerySort>(
          tooltip: l10n.gallerySortTooltip,
          icon: Icon(Icons.sort_rounded, color: ThalabTheme.foxOrange),
          color: _cardBg,
          initialValue: _sortType,
          onSelected: (val) async {
            setState(() => _sortType = val);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('gallery_sort_type', val.index);
            if (val != GallerySort.newest && val != GallerySort.oldest) {
              _loadEverything(); // الترتيب غير الزمني يحتاج كل العناصر
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
                value: GallerySort.newest, child: Text(l10n.gallerySortNewest)),
            PopupMenuItem(
                value: GallerySort.oldest, child: Text(l10n.gallerySortOldest)),
            PopupMenuItem(
                value: GallerySort.nameAsc,
                child: Text(l10n.gallerySortNameAsc)),
            PopupMenuItem(
                value: GallerySort.nameDesc,
                child: Text(l10n.gallerySortNameDesc)),
            PopupMenuItem(
                value: GallerySort.largest,
                child: Text(l10n.gallerySortLargest)),
            PopupMenuItem(
                value: GallerySort.longest,
                child: Text(l10n.gallerySortLongest)),
          ],
        ),
        PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, color: ThalabTheme.foxOrange),
          color: _cardBg,
          onSelected: (v) {
            if (v == 'cols') {
              _setColumns(_gridColumns >= 5 ? 2 : _gridColumns + 1);
            }
            if (v == 'refresh') _loadAssets();
            if (v == 'select') {
              setState(() => _isSelectionMode = true);
            }
            if (v.startsWith('group_')) {
              _setGrouping(GalleryGrouping.values[int.parse(v.substring(6))]);
            }
            if (v.startsWith('album_sort_')) {
              _setAlbumSort(
                  GalleryAlbumSort.values[int.parse(v.substring(11))]);
            }
            if (v == 'trash') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GalleryTrashScreen()),
              ).then((_) {
                if (mounted) _loadAssets(silent: true);
              });
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'select',
              child: Row(children: [
                const Icon(Icons.checklist_rounded, size: 20),
                const SizedBox(width: 10),
                Text(l10n.galleryMenuSelect)
              ]),
            ),
            PopupMenuItem(
              value: 'cols',
              child: Row(children: [
                const Icon(Icons.grid_view_rounded, size: 20),
                const SizedBox(width: 10),
                Text(l10n.galleryMenuThumbSize(_gridColumns)),
              ]),
            ),
            PopupMenuItem(
              value: 'trash',
              child: Row(children: [
                const Icon(Icons.delete_outline_rounded, size: 20),
                const SizedBox(width: 10),
                Text(AppLocalizations.of(context).galleryTrashTitle),
              ]),
            ),
            PopupMenuItem(
              value: 'refresh',
              child: Row(children: [
                const Icon(Icons.refresh_rounded, size: 20),
                const SizedBox(width: 10),
                Text(l10n.galleryMenuRefresh)
              ]),
            ),
            const PopupMenuDivider(),
            for (final g in GalleryGrouping.values)
              PopupMenuItem(
                value: 'group_${g.index}',
                child: Row(children: [
                  Icon(
                    _grouping == g
                        ? Icons.check_rounded
                        : Icons.calendar_view_month_rounded,
                    size: 20,
                    color: _grouping == g ? ThalabTheme.foxOrange : null,
                  ),
                  const SizedBox(width: 10),
                  Text(switch (g) {
                    GalleryGrouping.day =>
                      AppLocalizations.of(context).galleryGroupByDay,
                    GalleryGrouping.month =>
                      AppLocalizations.of(context).galleryGroupByMonth,
                    GalleryGrouping.none =>
                      AppLocalizations.of(context).galleryGroupNone,
                  }),
                ]),
              ),
            if (_selectedCategory == 3 && _selectedAlbum == null) ...[
              const PopupMenuDivider(),
              for (final a in GalleryAlbumSort.values)
                PopupMenuItem(
                  value: 'album_sort_${a.index}',
                  child: Row(children: [
                    Icon(
                      _albumSort == a
                          ? Icons.check_rounded
                          : Icons.photo_album_rounded,
                      size: 20,
                      color: _albumSort == a ? ThalabTheme.foxOrange : null,
                    ),
                    const SizedBox(width: 10),
                    Text(switch (a) {
                      GalleryAlbumSort.countDesc =>
                        AppLocalizations.of(context).galleryAlbumSortCount,
                      GalleryAlbumSort.nameAsc =>
                        AppLocalizations.of(context).galleryAlbumSortName,
                      GalleryAlbumSort.recentFirst =>
                        AppLocalizations.of(context).galleryAlbumSortRecent,
                    }),
                  ]),
                ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildBody(List<AssetEntity> list) {
    final showAlbums = _selectedCategory == 3 && _selectedAlbum == null;
    final showSmartAlbums =
        _selectedCategory == 10 && _selectedSmartAlbum == null;
    // لو المحتوى المفلتر (فيديوهات/بحث...) أقصر من الشاشة نكمّل التحميل تلقائيًا
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          showAlbums ||
          showSmartAlbums ||
          _loadingMore ||
          !_hasMoreToLoad) {
        return;
      }
      if (_scroll.hasClients && _scroll.position.maxScrollExtent < 700) {
        _loadMore();
      }
    });
    // التجميع الزمني لا معنى له مع ترتيب الاسم، ولا عند اختيار «بدون تجميع»
    final grouped = !showAlbums &&
        !showSmartAlbums &&
        list.isNotEmpty &&
        !_flatSort &&
        _grouping != GalleryGrouping.none &&
        _selectedCategory != 8 &&
        _selectedCategory != 9;
    // أقسام الذكريات بالسنة / المكررات بالمجموعة (بلا بحث؛ البحث شبكة مسطحة)
    final sectioned = !showAlbums &&
        !showSmartAlbums &&
        !_searching &&
        list.isNotEmpty &&
        (_selectedCategory == 8 || _selectedCategory == 9);
    final groups = grouped
        ? groupGalleryIndices(
            list.map((a) => a.createDateTime).toList(),
            _grouping,
            now: DateTime.now(),
          )
        : const <GalleryDateGroup>[];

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
              if (!_inAlbumView &&
                  !_inSmartAlbumView &&
                  !_searching &&
                  !_inPrivateCategory)
                SliverToBoxAdapter(child: _statsCard()),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedBarDelegate(
                  height: 58,
                  background: _isDark
                      ? ThalabTheme.darkBackground
                      : ThalabTheme.creamBackground,
                  child: _categoryBar(),
                ),
              ),
              if (_searching && !showAlbums)
                SliverToBoxAdapter(child: _filterBar(list.length)),
              if (!_inAlbumView &&
                  !_searching &&
                  _selectedCategory >= 7 &&
                  !_inPrivateCategory &&
                  !showSmartAlbums)
                SliverToBoxAdapter(child: _organizeHeader(list)),
              if (_inPrivateCategory && _privateUnlocked && !_searching)
                SliverToBoxAdapter(child: _privateHeader()),
              if (_inPrivateCategory && !_privateUnlocked)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _privateLocked(),
                )
              else if (showAlbums)
                _albumsSliver()
              else if (showSmartAlbums)
                _smartAlbumsSliver()
              else if (list.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _emptyState())
              else if (sectioned)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  sliver: _organizeSectionsSliver(list),
                )
              else if (!grouped)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                  sliver: _gridSliver(
                      list, List<int>.generate(list.length, (i) => i)),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      for (final g in groups) ...[
                        SliverToBoxAdapter(
                          child: GalleryDayHeader(
                            group: DayGroup(_groupLabel(g), g.indices),
                            semanticLabel: AppLocalizations.of(context)
                                .galleryGroupHeaderSemantic(
                              _groupLabel(g),
                              galleryCountLabel(AppLocalizations.of(context),
                                  g.indices.length),
                            ),
                            allSelected: _isSelectionMode &&
                                g.indices.every(
                                    (i) => _selected.containsKey(list[i].id)),
                            selectionMode: _isSelectionMode,
                            onToggleDay: () => _toggleDay(list, g.indices),
                          ),
                        ),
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
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: ThalabTheme.foxOrange),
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
    if (_selectedCategory == 4 || _inPrivateCategory) return false;
    // 7-9 تُحمَّل كاملة عند الدخول؛ مؤشر «المزيد» هنا كان سيكذب.
    if (_selectedCategory >= 7 && !_inAlbumView) {
      return _allAssets.length < _allTotal;
    }
    if (_inAlbumView) return _albumAssets.length < _albumTotal;
    return _allAssets.length < _allTotal;
  }

  /// رأس أقسام التنظيم: شرائح الوسوم (7)، عنوان الذكريات (8)،
  /// عدد المكررات وحدود كشفها الصادقة (9).
  Widget _organizeHeader(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    if (_selectedCategory == 10) {
      final rule = _selectedSmartAlbum;
      if (rule == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                smartAlbumRuleSummary(l10n, rule),
                style: const TextStyle(
                    fontSize: ThalabType.bodyLg, fontWeight: ThalabType.heavy),
              ),
            ),
            const SizedBox(height: ThalabSpacing.xs),
            Text(l10n.gallerySmartHeaderNote,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5)),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _createOrEditSmartAlbum(rule),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(l10n.gallerySmartEditAction(rule.name)),
                ),
                TextButton.icon(
                  onPressed: () => _deleteSmartAlbum(rule),
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: Colors.redAccent),
                  label: Text(l10n.gallerySmartDeleteAction(rule.name),
                      style: const TextStyle(color: Colors.redAccent)),
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (_selectedCategory == 7) {
      final tags = _tags.allTags;
      if (tags.isEmpty) return const SizedBox.shrink();
      Widget chip(String label, bool selected, VoidCallback onTap,
              {String? semantics}) =>
          Semantics(
            label: semantics,
            button: true,
            selected: selected,
            child: AnimatedContainer(
              duration: ThalabMotion.effective(context, ThalabMotion.press),
              curve: ThalabMotion.enter,
              child: ChoiceChip(
                label: Text(label),
                selected: selected,
                onSelected: (_) => onTap(),
              ),
            ),
          );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
            ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
        child: Row(
          children: [
            chip(l10n.galleryTagsAll, _selectedTag == null,
                () => setState(() => _selectedTag = null)),
            for (final entry in tags) ...[
              const SizedBox(width: ThalabSpacing.md),
              // عدّاد الشريحة بلا المخفي: عدّ يشمله كان سيسرّب
              // وجود عناصر مخفية موسومة بهذا الوسم.
              chip(
                '${entry.tag} (${_tags.assetIdsForTag(entry.tag).where((id) => !_isHidden(id)).length})',
                _selectedTag != null &&
                    galleryTagKey(_selectedTag!) == galleryTagKey(entry.tag),
                () => setState(() => _selectedTag = entry.tag),
                semantics: l10n.galleryTagChipSemantics(
                  entry.tag,
                  '${_tags.assetIdsForTag(entry.tag).where((id) => !_isHidden(id)).length}',
                ),
              ),
            ],
          ],
        ),
      );
    }
    final String title;
    final String? note;
    if (_selectedCategory == 8) {
      title = l10n.galleryMemoriesHeader('${list.length}');
      note = list.isEmpty
          ? null
          : galleryDayMonthLabel(l10n, DateTime.now(), now: DateTime.now());
    } else {
      final groups =
          findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList());
      title =
          l10n.galleryDuplicatesHeader('${groups.length}', '${list.length}');
      note = l10n.galleryDuplicatesNote;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(title,
                style: const TextStyle(
                    fontSize: ThalabType.bodyLg, fontWeight: ThalabType.heavy)),
          ),
          if (note != null) ...[
            const SizedBox(height: ThalabSpacing.xs),
            Text(note,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5)),
          ],
          if (_selectedCategory == 9 && list.isNotEmpty)
            _dupVerifyControls(list),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    final l10n = AppLocalizations.of(context);
    return formatMediaBytes(bytes, [
      l10n.galleryViewerUnitByte,
      l10n.galleryViewerUnitKilobyte,
      l10n.galleryViewerUnitMegabyte,
      l10n.galleryViewerUnitGigabyte,
    ]);
  }

  String _yearsAgoLabel(int years) {
    final l10n = AppLocalizations.of(context);
    return switch (years) {
      1 => l10n.galleryMemoryYearsAgoOne,
      2 => l10n.galleryMemoryYearsAgoTwo,
      _ => l10n.galleryMemoryYearsAgoMany('$years'),
    };
  }

  /// زر التحقق الاختياري + تقدمه وإلغاؤه + تقدير ما يتحرر.
  /// التحقق يقرأ المرشحات فقط وبضغطة صريحة؛ لا قراءة عند فتح القسم.
  Widget _dupVerifyControls(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    final groups = findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList());
    final reclaimable = galleryDupReclaimableBytes(
      [
        for (final g in groups) galleryDupKeepPlan(g.items, _favoriteIds),
      ],
      _dupEvidence,
    );
    return Padding(
      padding: const EdgeInsets.only(top: ThalabSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            switchInCurve: ThalabMotion.enter,
            switchOutCurve: ThalabMotion.exit,
            child: _verifyingDups
                ? Row(
                    key: const ValueKey('verifying'),
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: ThalabSpacing.md),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.galleryDupVerifying(
                                '$_verifyDone', '$_verifyTotal'),
                            style: const TextStyle(
                                fontSize: ThalabType.bodySm,
                                fontWeight: ThalabType.semibold),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _verifyToken++,
                        child: Text(l10n.commonCancel),
                      ),
                    ],
                  )
                : Semantics(
                    key: const ValueKey('verify'),
                    button: true,
                    label: l10n.galleryDupVerify,
                    child: OutlinedButton.icon(
                      onPressed: _verifyDuplicates,
                      icon: const Icon(Icons.fact_check_rounded, size: 18),
                      label: Text(l10n.galleryDupVerify),
                    ),
                  ),
          ),
          if (reclaimable != null) ...[
            const SizedBox(height: ThalabSpacing.sm),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.galleryDupReclaimable(_formatBytes(reclaimable)),
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// تحقق اختياري من المرشحات فقط: حجم دقيق + بصمة عينة
  /// (أول/وسط/آخر 64KiB) لكل أصل لم يُقرأ بعد. تسلسلي قابل للإلغاء
  /// حتى لا نضغط القرص، وما قُرئ يبقى معروضًا عند الإلغاء.
  Future<void> _verifyDuplicates() async {
    if (_verifyingDups) return;
    final l10n = AppLocalizations.of(context);
    final byId = {for (final a in _allAssets) a.id: a};
    final candidates =
        findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList())
            .expand((g) => g.items)
            .map((m) => byId[m.id])
            .whereType<AssetEntity>()
            // ما تعذّرت قراءته سابقًا يُعاد محاولته بضغطة جديدة صريحة
            .where((a) => !_dupEvidence.containsKey(a.id))
            .toList();
    if (candidates.isEmpty) {
      _snack(l10n.galleryDupVerifyDone('${_dupEvidence.length}'));
      return;
    }
    final token = ++_verifyToken;
    setState(() {
      _dupUnreadable.removeAll(candidates.map((a) => a.id));
      _verifyingDups = true;
      _verifyDone = 0;
      _verifyTotal = candidates.length;
    });
    var done = 0;
    for (final asset in candidates) {
      if (_disposed || token != _verifyToken) break;
      final evidence = await _readDupEvidence(asset);
      if (_disposed || token != _verifyToken) break;
      done++;
      if (mounted) {
        setState(() {
          if (evidence != null) {
            _dupEvidence[asset.id] = evidence;
          } else {
            _dupUnreadable.add(asset.id);
          }
          _verifyDone = done;
        });
      }
    }
    if (_disposed || !mounted) return;
    final cancelled = token != _verifyToken;
    setState(() => _verifyingDups = false);
    _snack(cancelled
        ? l10n.galleryDupVerifyCancelled
        : l10n.galleryDupVerifyDone('$done'));
  }

  /// قراءة دليل أصل واحد؛ null عند أي تعذر (لا ملف/حجم صفر/خطأ قراءة)
  /// فيُعرض «لا حكم» بدل تخمين. لا يُقرأ من الملف إلا نطاقات العينة.
  Future<GalleryDupEvidence?> _readDupEvidence(AssetEntity asset) async {
    try {
      final File? file = await asset.originFile ?? await asset.file;
      if (file == null) return null;
      final size = await file.length();
      if (size <= 0) return null;
      final chunks = <List<int>>[];
      for (final (start, end) in galleryDupSampleRanges(size)) {
        final bytes = <int>[];
        await for (final part in file.openRead(start, end)) {
          bytes.addAll(part);
          if (bytes.length > end - start) break;
        }
        if (bytes.length != end - start) return null; // ملف تغيّر أثناء القراءة
        chunks.add(bytes);
      }
      return GalleryDupEvidence(size, galleryDupFingerprint(size, chunks));
    } catch (e) {
      debugPrint('dup evidence ${asset.id}: $e');
      return null;
    }
  }

  /// تحديد الزائد المقترح لمجموعة — تحديد فقط، لا حذف: الحذف يبقى
  /// بزر المستخدم وحوار السلة/النهائي الحاليين.
  void _selectDupExtras(GalleryDupKeepPlan plan) {
    final byId = {for (final a in _allAssets) a.id: a};
    final extras =
        plan.extraIds.map((id) => byId[id]).whereType<AssetEntity>().toList();
    if (extras.isEmpty) return;
    Haptics.selectionClick();
    setState(() {
      for (final a in extras) {
        _selected[a.id] = a;
      }
      _isSelectionMode = true;
    });
    _snack(AppLocalizations.of(context)
        .galleryDupExtrasSelected('${extras.length}'));
  }

  /// أقسام الذكريات (بالسنة) أو المكررات (بالمجموعة) فوق الشبكة نفسها:
  /// التحديد والعارض يعملان بمؤشرات القائمة المعروضة كما هما.
  Widget _organizeSectionsSliver(List<AssetEntity> list) {
    final indexById = {for (var i = 0; i < list.length; i++) list[i].id: i};
    List<int> indicesOf(Iterable<String> ids) =>
        ids.map((id) => indexById[id]).whereType<int>().toList();
    if (_selectedCategory == 8) {
      final sections = groupGalleryMemoriesByYear(
        galleryMemoriesOnThisDay(_allAssets.map(_assetMetaOf).toList(),
            today: DateTime.now()),
        today: DateTime.now(),
      );
      return SliverMainAxisGroup(
        slivers: [
          for (final section in sections) ...[
            SliverToBoxAdapter(child: _memorySectionHeader(section)),
            _gridSliver(list, indicesOf(section.items.map((m) => m.id))),
          ],
        ],
      );
    }
    final groups = findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList());
    return SliverMainAxisGroup(
      slivers: [
        for (final group in groups) ...[
          SliverToBoxAdapter(child: _dupGroupHeader(group)),
          _gridSliver(list, indicesOf(group.items.map((m) => m.id))),
        ],
      ],
    );
  }

  Widget _memorySectionHeader(GalleryMemorySection section) {
    final l10n = AppLocalizations.of(context);
    final label = '${_yearsAgoLabel(section.yearsAgo)} — '
        '${galleryDayMonthLabel(l10n, section.anchor, now: DateTime.now())}';
    return Semantics(
      header: true,
      label:
          l10n.galleryMemorySectionSemantic(label, '${section.items.length}'),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Row(
            children: [
              const Icon(Icons.history_rounded,
                  size: 18, color: Color(0xFFDB2777)),
              const SizedBox(width: ThalabSpacing.md),
              Text(label,
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: ThalabType.heavy)),
              const SizedBox(width: ThalabSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFDB2777).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${section.items.length}',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: ThalabType.bold,
                        color: Color(0xFFDB2777))),
              ),
              const SizedBox(width: ThalabSpacing.lg),
              Expanded(
                child: Container(
                  height: 1.2,
                  color: const Color(0xFFDB2777).withValues(alpha: 0.2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// رأس مجموعة مكررات: سبب الاشتباه، المقترح إبقاؤه وسببه، حكم
  /// التحقق إن وجد، وزر تحديد الزائد (معطّل عند ثبوت الاختلاف).
  Widget _dupGroupHeader(GalleryDuplicateGroup group) {
    final l10n = AppLocalizations.of(context);
    final plan = galleryDupKeepPlan(group.items, _favoriteIds);
    final keep = group.items.firstWhere((m) => m.id == plan.keepId);
    final verdict = assessGalleryDupGroup(
      group.items.map((m) => m.id).toList(),
      _dupEvidence,
      unreadableIds: _dupUnreadable,
    );
    final title = l10n.galleryDupGroupTitle('${group.items.length}');
    final reason = group.reason == GalleryDuplicateReason.sameNameAndDimensions
        ? l10n.galleryDupReasonName
        : l10n.galleryDupReasonMoment;
    final keepLabel = plan.keepIsFavorite
        ? l10n.galleryDupKeepFavorite(keep.title)
        : l10n.galleryDupKeepOldest(keep.title);
    final first = group.items.first;
    final dims = '${first.width}×${first.height}'
        '${first.isVideo ? ' • ${galleryFormatDuration(first.durationSeconds)}' : ''}';
    final (verdictText, verdictColor) = switch (verdict) {
      GalleryDupVerdict.sameSizeAndSample => (
          l10n.galleryDupVerdictSame,
          const Color(0xFF1E7E6C)
        ),
      GalleryDupVerdict.differentSize => (
          l10n.galleryDupVerdictDiffSize,
          const Color(0xFFB45309)
        ),
      GalleryDupVerdict.differentSample => (
          l10n.galleryDupVerdictDiffSample,
          const Color(0xFFB45309)
        ),
      GalleryDupVerdict.unreadable => (
          l10n.galleryDupVerdictUnreadable,
          thalabMuted(context)
        ),
      GalleryDupVerdict.unverified => (null, thalabMuted(context)),
    };
    final knownSizes = group.items
        .map((m) => _dupEvidence[m.id]?.sizeBytes)
        .whereType<int>()
        .toSet();
    final canSelectExtras = plan.extraIds.isNotEmpty &&
        verdict != GalleryDupVerdict.differentSize &&
        verdict != GalleryDupVerdict.differentSample;
    return Container(
      margin: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      padding: const EdgeInsets.all(ThalabSpacing.xl),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(ThalabRadius.md),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: l10n.galleryDupGroupSemantic(title, reason, keepLabel),
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.content_copy_rounded,
                          size: 18, color: Color(0xFF475569)),
                      const SizedBox(width: ThalabSpacing.md),
                      Expanded(
                        child: Text(title,
                            style: const TextStyle(
                                fontSize: ThalabType.bodyLg,
                                fontWeight: ThalabType.heavy)),
                      ),
                      Text(dims,
                          style: TextStyle(
                              color: thalabMuted(context),
                              fontSize: ThalabType.captionLg,
                              fontWeight: ThalabType.semibold)),
                    ],
                  ),
                  const SizedBox(height: ThalabSpacing.xs),
                  Text('$reason • $keepLabel',
                      style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: ThalabType.captionLg,
                          height: 1.5)),
                  if (knownSizes.length == 1)
                    Text(
                        l10n.galleryDupSizeEach(
                            _formatBytes(knownSizes.single)),
                        style: TextStyle(
                            color: thalabMuted(context),
                            fontSize: ThalabType.captionLg,
                            height: 1.5)),
                ],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            switchInCurve: ThalabMotion.enter,
            switchOutCurve: ThalabMotion.exit,
            child: verdictText == null
                ? const SizedBox.shrink(key: ValueKey('no-verdict'))
                : Padding(
                    key: ValueKey(verdict),
                    padding: const EdgeInsets.only(top: ThalabSpacing.sm),
                    child: Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          Icon(
                            verdict == GalleryDupVerdict.sameSizeAndSample
                                ? Icons.check_circle_rounded
                                : Icons.info_rounded,
                            size: 16,
                            color: verdictColor,
                          ),
                          const SizedBox(width: ThalabSpacing.sm),
                          Expanded(
                            child: Text(verdictText,
                                style: TextStyle(
                                    color: verdictColor,
                                    fontSize: ThalabType.captionLg,
                                    fontWeight: ThalabType.semibold,
                                    height: 1.5)),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          if (plan.extraIds.isNotEmpty) ...[
            const SizedBox(height: ThalabSpacing.md),
            Semantics(
              button: true,
              enabled: canSelectExtras,
              label: l10n.galleryDupSelectExtras('${plan.extraIds.length}'),
              child: FilledButton.tonalIcon(
                onPressed:
                    canSelectExtras ? () => _selectDupExtras(plan) : null,
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: Text(
                    l10n.galleryDupSelectExtras('${plan.extraIds.length}')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _limitedBanner() {
    final l10n = AppLocalizations.of(context);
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
          Expanded(
            child: Text(l10n.galleryLimitedAccess,
                style: const TextStyle(fontSize: 12.5, height: 1.4)),
          ),
          TextButton(
            onPressed: () async {
              await PhotoManager.presentLimited();
              _loadAssets(silent: true);
            },
            child: Text(l10n.galleryManageAccess,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _statsCard() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              ThalabTheme.foxOrange.withValues(alpha: _isDark ? 0.22 : 0.12),
              _cardBg
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border:
              Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            const FoxMascot(size: 46, mood: FoxMood.camera),
            _MiniStatChip(
              icon: Icons.photo_rounded,
              label: l10n.galleryCategoryPhotos,
              count: '${_imageTotal - _privateAssets.where((a) => a.type == AssetType.image).length}',
              onTap: () => _goCategory(1),
            ),
            Container(width: 1, height: 22, color: _borderColor),
            _MiniStatChip(
              icon: Icons.videocam_rounded,
              label: l10n.galleryStatVideo,
              count: '${_videoTotal - _privateAssets.where((a) => a.type == AssetType.video).length}',
              onTap: () => _goCategory(2),
            ),
            Container(width: 1, height: 22, color: _borderColor),
            _MiniStatChip(
              icon: Icons.favorite_rounded,
              label: l10n.galleryCategoryFavorites,
              count: '${_favoriteIds.where((id) => !_isHidden(id)).length}',
              onTap: () => _goCategory(4),
            ),
          ],
        ),
      ),
    );
  }

  void _goCategory(int idx) {
    // قصصي (G3) شاشة مستقلة لا فلتر شبكة: تفتح فوق المعرض
    // وتبقى الفئة الحالية كما هي عند الرجوع.
    if (idx == 11) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PhotoStoriesScreen()),
      );
      return;
    }
    setState(() {
      // مغادرة «ألبومي الخاص» تقفله: العودة تحتاج بصمة/رمزًا.
      if (idx != 12) _privateUnlocked = false;
      _selectedCategory = idx;
      _selectedAlbum = null;
      if (idx == 10) _selectedSmartAlbumId = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (idx == 4) _loadFavAssets();
    if (idx == 12) _loadPrivateAssets();
    // الوسوم/الذكريات/المكررات تحتاج المكتبة كلها لا أول صفحة فقط،
    // وإلا بدت النتائج ناقصة بصمت (نفس قرار البحث).
    if (idx >= 7 && idx != 12) _loadEverything();
    // عدّادات/أغلفة الألبومات الذكية بجانب العادية تحتاج المكتبة كلها،
    // وإلا بدت ناقصة (الشارة «+» تبقى صادقة أثناء التحميل).
    if (idx == 3 && !_smartAlbums.isEmpty) _loadEverything();
  }

  Widget _categoryBar() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      scrollDirection: Axis.horizontal,
      itemCount: _categoryCount,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, idx) {
        final selected = _selectedCategory == idx;
        final color = _categoryColors[idx];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _goCategory(idx),
          child: AnimatedContainer(
            duration: ThalabMotion.effective(context, ThalabMotion.press),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: [color, color.withValues(alpha: 0.7)])
                  : null,
              color: selected ? null : _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: selected ? Colors.transparent : _borderColor),
              boxShadow: selected
                  ? [
                      BoxShadow(
                          color: color.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3))
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_categoryIcons[idx],
                    size: 18, color: selected ? Colors.white : color),
                const SizedBox(width: 6),
                Text(
                  _categoryLabel(AppLocalizations.of(context), idx),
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

  /// شرائح فلترة سريعة أثناء البحث: نوع/فترة/اتجاه/مفضلة + عدد النتائج.
  Widget _filterBar(int resultCount) {
    final l10n = AppLocalizations.of(context);
    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsetsDirectional.only(end: ThalabSpacing.md),
          child: ChoiceChip(
            label: Text(label),
            selected: selected,
            showCheckmark: false,
            labelStyle: TextStyle(
              fontSize: ThalabType.bodySm,
              fontWeight: ThalabType.bold,
              color: selected ? ThalabTheme.onAccent : _textColor,
            ),
            selectedColor: ThalabTheme.foxOrange,
            backgroundColor: _cardBg,
            side:
                BorderSide(color: selected ? Colors.transparent : _borderColor),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.pill)),
            onSelected: (_) => onTap(),
          ),
        );
    // ضغطة ثانية على شريحة فترة/اتجاه مفعّلة تلغيها
    GalleryPeriodFilter togglePeriod(GalleryPeriodFilter v) =>
        _filter.period == v ? GalleryPeriodFilter.all : v;
    GalleryOrientationFilter toggleOrientation(GalleryOrientationFilter v) =>
        _filter.orientation == v ? GalleryOrientationFilter.all : v;
    return AnimatedContainer(
      duration: ThalabMotion.effective(context, ThalabMotion.navItem),
      curve: ThalabMotion.enter,
      padding: const EdgeInsets.fromLTRB(ThalabSpacing.xxxl, ThalabSpacing.xs,
          ThalabSpacing.xxxl, ThalabSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              chip(
                  l10n.galleryFilterAll,
                  _filter.type == GalleryTypeFilter.all,
                  () => _setFilter(
                      _filter.copyWith(type: GalleryTypeFilter.all))),
              chip(
                  l10n.galleryFilterImages,
                  _filter.type == GalleryTypeFilter.image,
                  () => _setFilter(
                      _filter.copyWith(type: GalleryTypeFilter.image))),
              chip(
                  l10n.galleryFilterVideos,
                  _filter.type == GalleryTypeFilter.video,
                  () => _setFilter(
                      _filter.copyWith(type: GalleryTypeFilter.video))),
              chip(
                  l10n.galleryFilterToday,
                  _filter.period == GalleryPeriodFilter.today,
                  () => _setFilter(_filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.today)))),
              chip(
                  l10n.galleryFilterLastWeek,
                  _filter.period == GalleryPeriodFilter.lastWeek,
                  () => _setFilter(_filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.lastWeek)))),
              chip(
                  l10n.galleryFilterThisMonth,
                  _filter.period == GalleryPeriodFilter.thisMonth,
                  () => _setFilter(_filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.thisMonth)))),
              chip(
                  l10n.galleryFilterThisYear,
                  _filter.period == GalleryPeriodFilter.thisYear,
                  () => _setFilter(_filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.thisYear)))),
              chip(
                  l10n.galleryFilterPortrait,
                  _filter.orientation == GalleryOrientationFilter.portrait,
                  () => _setFilter(_filter.copyWith(
                      orientation: toggleOrientation(
                          GalleryOrientationFilter.portrait)))),
              chip(
                  l10n.galleryFilterLandscape,
                  _filter.orientation == GalleryOrientationFilter.landscape,
                  () => _setFilter(_filter.copyWith(
                      orientation: toggleOrientation(
                          GalleryOrientationFilter.landscape)))),
              chip(
                  l10n.galleryFilterSquare,
                  _filter.orientation == GalleryOrientationFilter.square,
                  () => _setFilter(_filter.copyWith(
                      orientation:
                          toggleOrientation(GalleryOrientationFilter.square)))),
              chip(
                  l10n.galleryFilterFavorites,
                  _filter.favoritesOnly,
                  () => _setFilter(
                      _filter.copyWith(favoritesOnly: !_filter.favoritesOnly))),
              if (_filter.isActive)
                chip(l10n.galleryFilterClear, false,
                    () => _setFilter(const GalleryFilter())),
            ]),
          ),
          const SizedBox(height: ThalabSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.gallerySearchResults(resultCount),
              style: TextStyle(
                  fontSize: ThalabType.captionLg,
                  fontWeight: ThalabType.semibold,
                  color: thalabMuted(context)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    final l10n = AppLocalizations.of(context);
    String msg;
    if (_searching && (_query.trim().isNotEmpty || _filter.isActive)) {
      msg = AppLocalizations.of(context).gallerySearchNoResults;
    } else if (_selectedCategory == 5) {
      msg = l10n.galleryEmptyScreenshots;
    } else if (_selectedCategory == 6) {
      msg = l10n.galleryEmptyThalabEdits;
    } else if (_selectedCategory == 4) {
      msg = l10n.galleryEmptyFavorites;
    } else if (_selectedCategory == 7) {
      msg = _selectedTag == null
          ? l10n.galleryTagsEmpty
          : l10n.galleryTagsEmptyForTag(_selectedTag!);
    } else if (_selectedCategory == 8) {
      msg = AppLocalizations.of(context).galleryMemoriesEmpty;
    } else if (_selectedCategory == 9) {
      msg = AppLocalizations.of(context).galleryDuplicatesEmpty;
    } else if (_selectedCategory == 10) {
      final l10n = AppLocalizations.of(context);
      final rule = _selectedSmartAlbum;
      msg = rule == null
          ? l10n.gallerySmartEmpty
          : l10n.gallerySmartAlbumEmpty(rule.name);
    } else if (_inPrivateCategory) {
      msg = '${l10n.privateAlbumEmptyTitle}\n${l10n.privateAlbumEmptyBody}';
    } else {
      msg = l10n.galleryEmptySection;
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
              style: TextStyle(
                  color: thalabMuted(context),
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionPlaceholder() {
    final l10n = AppLocalizations.of(context);
    // حالة موحدة قابلة للتمرير بدل عمود ثابت يفيض شاشة صغيرة/خطًا مكبرًا.
    return FoxEmptyState(
      mood: FoxMood.camera,
      title: l10n.galleryPermissionTitle,
      subtitle: l10n.galleryPermissionBody,
      action: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: ThalabTheme.foxOrange,
          foregroundColor: ThalabTheme.onAccent,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: () async {
          final ps = await PhotoManager.requestPermissionExtend();
          if (!ps.isAuth && !ps.hasAccess) {
            await PhotoManager.openSetting();
          }
          _loadAssets();
        },
        icon: const Icon(Icons.lock_open_rounded),
        label: Text(l10n.galleryPermissionGrant,
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  /// بطاقة ألبوم ذكي: غلاف أول عضو مطابق، شارة «ذكي»، عدد الأعضاء
  /// في المحمّل (بـ«+» إن لم تكتمل المكتبة)، وملخص القواعد نفسه.
  /// أزرار التحرير/الحذف خارج منطقة الفتح دلاليًا حتى يصلها قارئ
  /// الشاشة زرًّا زرًّا.
  Widget _smartAlbumCard(SmartAlbumRule rule, int index) {
    final l10n = AppLocalizations.of(context);
    final members = _smartMembers(rule);
    final partial = _allAssets.length < _allTotal;
    final countLabel = partial
        ? l10n.gallerySmartCountPartial('${members.length}')
        : galleryCountLabel(l10n, members.length);
    final summary = smartAlbumRuleSummary(l10n, rule);
    return FadeSlideIn(
      delay: Duration(milliseconds: (index % 8) * 45),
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
              child: PressableScale(
                semanticLabel: l10n.gallerySmartCardSemantic(
                    rule.name, countLabel, summary),
                onTap: () => _openSmartAlbum(rule),
                onLongPress: () => _createOrEditSmartAlbum(rule),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(21)),
                        child: members.isEmpty
                            ? Container(
                                color: _borderColor.withValues(alpha: 0.3),
                                child: Icon(Icons.auto_awesome_rounded,
                                    size: 42, color: ThalabTheme.foxOrange),
                              )
                            : AssetThumb(asset: members.first, size: 360),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  rule.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C3AED)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.auto_awesome_rounded,
                                        size: 12, color: Color(0xFF7C3AED)),
                                    const SizedBox(width: 3),
                                    Text(l10n.gallerySmartBadge,
                                        style: const TextStyle(
                                            color: Color(0xFF7C3AED),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(countLabel,
                              style: TextStyle(
                                  color: ThalabTheme.foxOrange,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(
                            summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: thalabMuted(context),
                                fontSize: 10.5,
                                height: 1.4,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _createOrEditSmartAlbum(rule),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: Text(l10n.gallerySmartEditAction(rule.name),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                IconButton(
                  tooltip: l10n.gallerySmartDeleteAction(rule.name),
                  onPressed: () => _deleteSmartAlbum(rule),
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.redAccent),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _smartAlbumsGridSliver() {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) =>
              _smartAlbumCard(_smartAlbums.albums[index], index),
          childCount: _smartAlbums.length,
        ),
      ),
    );
  }

  /// فئة الألبومات الذكية: شرح صادق، زر إنشاء، وبطاقات الألبومات.
  Widget _smartAlbumsSliver() {
    final l10n = AppLocalizations.of(context);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.gallerySmartSectionTitle,
                      style: const TextStyle(
                          fontSize: ThalabType.bodyLg,
                          fontWeight: ThalabType.heavy)),
                ),
                const SizedBox(height: ThalabSpacing.xs),
                Text(l10n.gallerySmartHeaderNote,
                    style: TextStyle(
                        color: thalabMuted(context),
                        fontSize: ThalabType.captionLg,
                        height: 1.5)),
                const SizedBox(height: ThalabSpacing.md),
                FilledButton.icon(
                  onPressed: () => _createOrEditSmartAlbum(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.gallerySmartCreate),
                ),
                if (_smartAlbums.isEmpty) ...[
                  const SizedBox(height: ThalabSpacing.huge),
                  Text(l10n.gallerySmartEmpty,
                      style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: ThalabType.body,
                          height: 1.6,
                          fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ),
        if (!_smartAlbums.isEmpty) _smartAlbumsGridSliver(),
        const SliverToBoxAdapter(child: SizedBox(height: 112)),
      ],
    );
  }

  /// شاشة قفل «ألبومي الخاص»: لا مصغّرات ولا أعداد ولا أسماء
  /// ملفات قبل المصادقة — أيقونة ونص صادق وزر فتح فقط.
  Widget _privateLocked() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 110),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_rounded,
              size: 64,
              color: ThalabTheme.foxOrange,
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                l10n.privateAlbumLockedTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.privateAlbumLockedBody,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: thalabMuted(context),
                fontSize: 14,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: ThalabTheme.onAccent,
                minimumSize: const Size(0, 52),
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
              onPressed: _privateAuthBusy ? null : _unlockPrivate,
              icon: const Icon(Icons.fingerprint_rounded),
              label: Text(l10n.privateAlbumUnlock),
            ),
          ],
        ),
      ),
    );
  }

  /// رأس «ألبومي الخاص» مفتوحًا: صدق الإخفاء، قفل فوري، وقائمة
  /// الألبومات المخفية كاملة بإظهار كلٍّ منها.
  Widget _privateHeader() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.visibility_off_rounded, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.privateAlbumHonestNote,
                  style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _lockPrivate,
                icon: const Icon(Icons.lock_rounded, size: 18),
                label: Text(l10n.privateAlbumLockNow),
              ),
            ],
          ),
          if (_private.albumIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Semantics(
              header: true,
              child: Text(
                l10n.privateAlbumHiddenAlbumsTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final albumId in _private.albumIds)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_album_rounded),
                title: Text(_privateAlbumNames[albumId] ?? albumId),
                trailing: TextButton(
                  onPressed: () => _unhideAlbum(albumId),
                  child: Text(l10n.privateAlbumUnhideAlbum),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// الألبومات العادية، وقبلها الألبومات الذكية بشارتها (G1: تظهر
  /// بجانب الألبومات العادية لا في جزيرة منفصلة).
  Widget _albumsSliver() {
    if (_albums.isEmpty && _smartAlbums.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _emptyState());
    }
    final l10n = AppLocalizations.of(context);
    return SliverMainAxisGroup(
      slivers: [
        if (!_smartAlbums.isEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
              child: Semantics(
                header: true,
                child: Text(l10n.gallerySmartSectionTitle,
                    style: const TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy)),
              ),
            ),
          ),
          _smartAlbumsGridSliver(),
        ],
        if (_albums.isNotEmpty) _regularAlbumsSliver(),
      ],
    );
  }

  Widget _regularAlbumsSliver() {
    // ترتيب العرض فقط؛ _albums تبقى كما حُمّلت حتى لا يضيع الغلاف/العدد
    final order = sortedAlbumIndices(
      _albums
          .map((m) => GalleryAlbumSortKey(
                name: galleryAlbumTitle(AppLocalizations.of(context), m),
                isAll: m.path.isAll,
                count: m.count,
                latest: m.cover?.createDateTime,
              ))
          .toList(),
      _albumSort,
    );
    final albums = order.map((i) => _albums[i]).toList();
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
            final meta = albums[index];
            return FadeSlideIn(
              delay: Duration(milliseconds: (index % 8) * 45),
              child: PressableScale(
                semanticLabel:
                    AppLocalizations.of(context).galleryAlbumCardSemantic(
                  galleryAlbumTitle(AppLocalizations.of(context), meta),
                  galleryCountLabel(AppLocalizations.of(context), meta.count),
                ),
                onTap: () => _openAlbum(meta),
                onLongPress:
                    meta.path.isAll ? null : () => _hideAlbum(meta),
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
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(21)),
                          child: meta.cover == null
                              ? Container(
                                  color: _borderColor.withValues(alpha: 0.3),
                                  child: Icon(Icons.folder_rounded,
                                      size: 42, color: ThalabTheme.foxOrange),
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
                              galleryAlbumTitle(
                                  AppLocalizations.of(context), meta),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: ThalabTheme.foxOrange
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                galleryCountLabel(
                                    AppLocalizations.of(context), meta.count),
                                style: TextStyle(
                                    color: ThalabTheme.foxOrange,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (meta.cover != null) ...[
                              const SizedBox(height: 5),
                              Text(
                                AppLocalizations.of(context).galleryAlbumLatest(
                                  galleryDayMonthLabel(
                                    AppLocalizations.of(context),
                                    meta.cover!.createDateTime,
                                    now: DateTime.now(),
                                  ),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: thalabMuted(context),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
          childCount: albums.length,
        ),
      ),
    );
  }

  Widget _gridSliver(List<AssetEntity> list, List<int> indices) {
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _gridColumns,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, j) => GalleryMediaTile(
          asset: list[indices[j]],
          isFav: _favoriteIds.contains(list[indices[j]].id),
          isSelected: _selected.containsKey(list[indices[j]].id),
          selectionMode: _isSelectionMode,
          columns: _gridColumns,
          onToggle: _toggleSelection,
          onOpen: () => _openViewer(list, indices[j]),
        ),
        childCount: indices.length,
      ),
    );
  }
}

class _PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Color background;
  final Widget child;
  _PinnedBarDelegate(
      {required this.height, required this.background, required this.child});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: overlapsContent
          ? background.withValues(alpha: 0.96)
          : Colors.transparent,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedBarDelegate old) =>
      old.child != child ||
      old.background != background ||
      old.height != height;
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
                Text(count,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900)),
              ],
            ),
            Text(label,
                style: TextStyle(fontSize: 11, color: thalabMuted(context))),
          ],
        ),
      ),
    );
  }
}
