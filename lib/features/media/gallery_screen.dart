import 'dart:async';
import 'dart:io' show Directory, File, Platform;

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
import 'package:path_provider/path_provider.dart';

import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/haptics.dart';
import '../../core/tab_back_guard.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'gallery_album_meta_load.dart';
import 'gallery_filter.dart';
import 'gallery_grid.dart';
import 'gallery_grouping.dart';
import 'gallery_trash.dart';
import 'gallery_trash_screen.dart';
import 'gallery_collage_screen.dart';
import 'gallery_dup_verify.dart';
import 'gallery_dupes.dart';
import 'gallery_organize.dart';
import 'gallery_permission_resume.dart';
import 'gallery_paging.dart';
import 'gallery_refresh_diff.dart';
import 'media_file_info.dart';
import 'safe_share_prepare.dart';
import 'media_events.dart';
import 'media_thumb_cache.dart';
import 'media_viewer_screen.dart';
import '../../core/transitions.dart';

// تقسيم مرحلة 4 دفعة 2: حالات فارغة/إذن + ألبومات عادية +
// شبكة الوسائط ورأس الشريط المثبّت وشريحة الإحصاء — نقل حرفي بلا
// تغيير سلوك (part من نفس المكتبة، فالخصوصيات كما هي).
part 'gallery_screen_sections.dart';
part 'gallery_screen_selection.dart';
part 'gallery_screen_sheets.dart';
part 'gallery_screen_appbar.dart';
part 'gallery_screen_organize.dart';
part 'gallery_screen_load.dart';
part 'gallery_screen_data.dart';
part 'gallery_screen_chrome.dart';

class GalleryScreen extends StatefulWidget {
  final int initialCategoryIndex; // 0: الكل, 1: الصور, 2: الفيديوهات, 3: الألبومات, 4: المفضلة
  const GalleryScreen({super.key, this.initialCategoryIndex = 0});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen>
    with WidgetsBindingObserver {
  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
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
  int _allLoadedFromPath = 0;
  bool _loadingMore = false;
  int _imageTotal = 0;
  int _videoTotal = 0;

  // الألبومات
  List<AlbumMeta> _albums = [];
  AlbumMeta? _selectedAlbum;
  List<AssetEntity> _albumAssets = [];
  int _albumTotal = 0;
  int _albumLoadedFromPath = 0;

  // المفضلة
  Set<String> _favoriteIds = {};
  List<AssetEntity> _favAssets = [];

  // الوسوم (تنظيم المستخدم؛ مفتاح جهازي مستبعد من النسخة الاحتياطية —
  // القرار موثّق في gallery_organize.dart)
  GalleryTags _tags = GalleryTags.empty;
  String? _selectedTag; // null = كل الموسوم

  // البحث
  bool _searching = false;
  String _query = '';
  GalleryFilter _filter = const GalleryFilter();
  final TextEditingController _searchCtrl = TextEditingController();

  // ذاكرة حسابات البناء الثقيلة (قائمة معروضة/مكررات/تجميع/
  // مواضع شبكة): إعادة البناء لأي سبب صغير (تحديد عنصر، تحميل
  // المزيد) كانت تعيد فلترة وفرز وتجميع المكتبة كلها. المفاتيح
  // هوية القوائم المصدر + بصمتها (طول وأول/آخر معرّف، فالحذف
  // الموضعي removeWhere يغيّرها) + كل مدخل عرض آخر، فلا نتيجة
  // بائتة: أي تغيير فعلي يغيّر المفتاح ويعيد الحساب.
  Object? _displayedKey;
  List<AssetEntity>? _displayedCache;
  Object? _dupKey;
  List<GalleryDuplicateGroup>? _dupCache;
  Object? _groupsKey;
  List<GalleryDateGroup> _groupsCache = const [];
  final Map<int, (Object, List<AssetEntity>, int, Map<String, int>)> _posCache =
      {};

  (int, String, String) _fingerprint(List<AssetEntity> list) => (
    list.length,
    list.isEmpty ? '' : list.first.id,
    list.isEmpty ? '' : list.last.id,
  );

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

  // GAL-18: أحجام جُلبت بمسح الحجم الاختياري (ذاكرة فقط كالأدلة؛
  // صفر = سُئل ولم يُعرف فلا يُعاد سؤاله كل ضغطة). نسخة البيانات
  // تُبطل ذاكرتي المجموعات والقائمة المعروضة عند كل دفعة جديدة،
  // فالمجموعة المؤكدة بالعينة تظهر فور اكتمال تحققها.
  final Map<String, int> _dupSizes = {};
  int _dupDataVersion = 0;
  bool _verifyingDups = false;
  int _verifyDone = 0;
  int _verifyTotal = 0;
  int _verifyToken = 0;

  /// مقبض isolate التحقق الجاري (GAL-19): إلغاؤه قتل فعلي
  /// للعمل، لا راية تنتظر انتهاء قراءة عالقة.
  GalleryDupVerifier? _dupVerifier;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => ThalabPalette.card(context);
  Color get _borderColor => ThalabPalette.border(context);
  Color get _textColor => ThalabPalette.text(context);

  // عدد الفئات ثابت (0-6 أساسية، 7-9 وسوم/ذكريات/مكررات)؛
  // أسماؤها من ARB.
  static const int _categoryCount = 10;
  // getter لا static final: لونا التمييز يتبعان اختيار المستخدم
  // الحالي بدل تجميد أول قيمة قُرئت.
  List<Color> get _categoryColors => [
    ThalabPalette.accent(context),
    ThalabPalette.sageDeep,
    ThalabPalette.accentReadable(context),
    ThalabPalette.sageDeep,
    ThalabPalette.accentReadable(context),
    ThalabPalette.sageDeep,
    ThalabPalette.accent(context),
    ThalabPalette.goldDeep,
    ThalabPalette.goldDeep,
    ThalabPalette.sageDeep,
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
  ];

  // ───────────────────────── دورة الحياة ─────────────────────────

  @override
  void initState() {
    super.initState();
    // فهرس فئة قديم خارج النطاق (مدخل محذوف) يرجع لـ«الكل»
    // بدل فتح فئة أخرى بالخطأ.
    _selectedCategory = widget.initialCategoryIndex >= _categoryCount
        ? 0
        : widget.initialCategoryIndex.clamp(0, _categoryCount - 1);
    _scroll.addListener(_onScroll);
    // GAL-02: منح الإذن من إعدادات النظام يحدث والتطبيق في
    // الخلفية؛ إعادة الفحص عند العودة (resumed) وحدها تُظهر
    // المعرض دون إغلاقه وإعادة فتحه.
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
    if (state != AppLifecycleState.resumed || _disposed || !mounted) return;
    switch (galleryResumeAction(
      hasPermission: _hasPermission,
      isLimited: _isLimited,
      isLoading: _isLoading,
    )) {
      case GalleryResumeAction.reload:
        _loadAssets();
      case GalleryResumeAction.silentReload:
        _loadAssets(silent: true);
      case GalleryResumeAction.none:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    _verifyToken++; // إلغاء أي تحقق جارٍ عند إغلاق الشاشة
    _dupVerifier?.cancel(); // قتل isolate التحقق فورًا (GAL-19)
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

  /// إشعار داخلي من المحررين/العارض (حفظ، نقل، نسخ) — أسرع وأضمن من إشعارات النظام.

  // ───────────────────────── التحميل ─────────────────────────

  /// للبحث والترتيب بالاسم نحتاج كل العناصر في الذاكرة.

  /// ترجمة أصل لبيانات وصفية بلا موقع/مسار (الخصوصية بالبناء).

  /// ورقة وسوم التحديد: شرائح تبديل للوسوم الموجودة + إدخال جديد.
  /// التبديل فوري الحفظ؛ لا زر تأكيد يضيع عمل المستخدم إن أغلق الورقة.

  // ───────────────────────── القوائم المعروضة ─────────────────────────

  bool get _inAlbumView => _selectedCategory == 3 && _selectedAlbum != null;

  /// الترتيب غير الزمني لا يُجمَّع بالأيام.
  bool get _flatSort =>
      _sortType != GallerySort.newest && _sortType != GallerySort.oldest;

  /// مجموعات المكررات تُحسب مرة واحدة في build وتُمرَّر للعرض
  /// والرأس والأقسام، بدل إعادة حسابها في كلٍّ منها.
  List<GalleryDuplicateGroup> _duplicateGroups() {
    final key = (_allAssets, _fingerprint(_allAssets), _dupDataVersion);
    final cached = _dupCache;
    if (cached != null && key == _dupKey) return cached;
    final metas = _allAssets.map(_assetMetaOf).toList();
    // GAL-18: الوصفية المحتملة كما هي، وفوقها مرشحو الحجم بعد
    // تأكيدهم ببصمة العينة فقط — مرشح حجم لم يتحقق لا يُعرض.
    final groups = mergeGalleryDuplicateGroups(
      descriptive: findGalleryDuplicates(metas),
      confirmedSize: confirmedGallerySizeDuplicates(
        findGalleryDuplicateCandidatesBySize(metas),
        _dupEvidence,
      ),
    );
    _dupKey = key;
    _dupCache = groups;
    return groups;
  }

  List<AssetEntity> _displayedAssets(List<GalleryDuplicateGroup> dupGroups) {
    final now = DateTime.now();
    final key = (
      _selectedCategory,
      _selectedAlbum?.path.id,
      _searching,
      _query,
      _filter,
      _sortType,
      _selectedTag,
      _tags,
      _allAssets,
      _fingerprint(_allAssets),
      _albumAssets,
      _fingerprint(_albumAssets),
      _favAssets,
      _fingerprint(_favAssets),
      // المفضلة تؤثر فقط في فلتر «المفضلة فقط» أثناء البحث.
      (_searching && _filter.favoritesOnly) ? Object.hashAll(_favoriteIds) : 0,
      now.year,
      now.month,
      now.day,
      // GAL-18: مجموعات مكررات تأكدت بالمسح تغيّر قائمة الفئة 9
      // ولو لم تتغير الأصول نفسها.
      _selectedCategory == 9 ? _dupDataVersion : 0,
    );
    final cached = _displayedCache;
    if (cached != null && key == _displayedKey) return cached;
    final computed = _computeDisplayedAssets(dupGroups);
    _displayedKey = key;
    _displayedCache = computed;
    return computed;
  }

  List<AssetEntity> _computeDisplayedAssets(
    List<GalleryDuplicateGroup> dupGroups,
  ) {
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
          final ids = _selectedTag == null
              ? null
              : _tags.assetIdsForTag(_selectedTag!);
          base = _allAssets
              .where(
                (a) => ids == null
                    ? _tags.tagsFor(a.id).isNotEmpty
                    : ids.contains(a.id),
              )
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
          base = dupGroups
              .expand((g) => g.items)
              .map((m) => byId[m.id])
              .whereType<AssetEntity>()
              .toList();
          break;
        default:
          base = List<AssetEntity>.from(_allAssets);
      }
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
    // مطابقة الوسم بديل عن مطابقة نص البحث فقط: تمر بنفس فلاتر
    // النوع/الفترة/الاتجاه/المفضلة، وتندمج في نفس ترتيب الشبكة
    // بدل إلحاقها في الآخر بلا فلترة ولا ترتيب.
    final tagMatched = applyGallery(
      base
          .where(
            (a) =>
                !seen.contains(a.id) &&
                _tags.tagsFor(a.id).any((t) => galleryTagKey(t).contains(q)),
          )
          .toList(),
      _metaOf,
      filter: _filter,
      sort: _sortType,
    );
    final merged = [...result, ...tagMatched];
    final metas = {for (final a in merged) a.id: _metaOf(a)};
    merged.sort(
      (a, b) => compareGallery(_sortType, metas[a.id]!, metas[b.id]!),
    );
    return merged;
  }

  // ───────────────────────── التحديد والإجراءات ─────────────────────────

  bool get _onlyImagesSelected =>
      _selected.isNotEmpty &&
      _selected.values.every((a) => a.type == AssetType.image);

  bool get _allSelectedAreFav =>
      _selected.isNotEmpty && _selected.keys.every(_favoriteIds.contains);

  /// حذف المحدد: نقل لسلة نظام أندرويد (قابل للاستعادة) أو حذف نهائي
  /// صريح. لا يُعلن نجاح إلا لما أعاده النظام فعلًا؛ الباقي يبقى محددًا
  /// ويُقال عدده، ورفض موافقة النظام لا يُقدَّم كحذف.

  /// إزالة ما نجح فعلًا من القوائم والمفضلة والتحديد؛ الباقي يبقى محددًا
  /// ليقرر المستخدم إعادة المحاولة أو الإلغاء بنفسه.

  // ───────────────────────── البحث / الأعمدة ─────────────────────────

  /// عنوان مجموعة زمنية: النوع من منطق التجميع النقي، والنص كله
  /// من l10n (أسماء الشهور/الأيام من ARB المشترك).

  // ───────────────────────── البناء ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final dupGroups = _selectedCategory == 9
        ? _duplicateGroups()
        : const <GalleryDuplicateGroup>[];
    final list = (_selectedCategory == 3 && _selectedAlbum == null)
        ? <AssetEntity>[]
        : _displayedAssets(dupGroups);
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
        backgroundColor: ThalabPalette.background(context),
        appBar: _buildAppBar(list),
        body: _isLoading
            ? Center(
                child: CircularProgressIndicator(
                  color: ThalabPalette.accent(context),
                ),
              )
            : !_hasPermission
            ? _buildPermissionPlaceholder()
            : _buildBody(list, dupGroups),
      ),
    );
  }

  bool get _hasMoreToLoad {
    if (_selectedCategory == 4) return false;
    // 7-9 تُحمَّل كاملة عند الدخول؛ مؤشر «المزيد» هنا كان سيكذب.
    if (_selectedCategory >= 7 && !_inAlbumView) {
      return _allLoadedFromPath < _allTotal;
    }
    if (_inAlbumView) return _albumLoadedFromPath < _albumTotal;
    return _allLoadedFromPath < _allTotal;
  }

  /// رأس أقسام التنظيم: شرائح الوسوم (7)، عنوان الذكريات (8)،
  /// عدد المكررات وحدود كشفها الصادقة (9).

  /// زر التحقق الاختياري + تقدمه وإلغاؤه + تقدير ما يتحرر.
  /// التحقق يقرأ المرشحات فقط وبضغطة صريحة؛ لا قراءة عند فتح القسم.

  /// تحقق اختياري من المرشحات فقط: حجم دقيق + بصمة عينة
  /// (أول/وسط/آخر 64KiB) لكل أصل لم يُقرأ بعد. تسلسلي قابل للإلغاء
  /// حتى لا نضغط القرص، وما قُرئ يبقى معروضًا عند الإلغاء.

  /// قراءة دليل أصل واحد؛ null عند أي تعذر (لا ملف/حجم صفر/خطأ قراءة)
  /// فيُعرض «لا حكم» بدل تخمين. لا يُقرأ من الملف إلا نطاقات العينة.

  /// تحديد الزائد المقترح لمجموعة — تحديد فقط، لا حذف: الحذف يبقى
  /// بزر المستخدم وحوار السلة/النهائي الحاليين.

  /// أقسام الذكريات (بالسنة) أو المكررات (بالمجموعة) فوق الشبكة نفسها:
  /// التحديد والعارض يعملان بمؤشرات القائمة المعروضة كما هما.

  /// رأس مجموعة مكررات: سبب الاشتباه، المقترح إبقاؤه وسببه، حكم
  /// التحقق إن وجد، وزر تحديد الزائد (معطّل عند ثبوت الاختلاف).

  void _goCategory(int idx) {
    setState(() {
      _selectedCategory = idx;
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (idx == 4) _loadFavAssets();
    // الوسوم/الذكريات/المكررات تحتاج المكتبة كلها لا أول صفحة فقط،
    // وإلا بدت النتائج ناقصة بصمت (نفس قرار البحث).
    if (idx >= 7) _loadEverything();
  }

  Widget _categoryBar() {
    return ListView.separated(
      // الحشوة الرأسية 5 + شريحة 48 = ارتفاع الشريط المثبّت (58)
      // كما هو، لكن هدف اللمس نفسه يبلغ الحد الأدنى 48.
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      scrollDirection: Axis.horizontal,
      itemCount: _categoryCount,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, idx) {
        final selected = _selectedCategory == idx;
        final color = _categoryColors[idx];
        final label = _categoryLabel(AppLocalizations.of(context), idx);
        // مقدمة الشريحة المحددة: أبيض أو أسود أيهما أعلى تباينًا
        // فوق لون الفئة الصلب — الأعلى منهما ≥4.58:1 دائمًا،
        // بخلاف الأبيض فوق تدرّج مخفف (كان يهبط تحت 3.5:1).
        final onSelected = color.computeLuminance() > 0.179
            ? Colors.black
            : Colors.white;
        return Semantics(
          button: true,
          selected: selected,
          label: label,
          onTap: () => _goCategory(idx),
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _goCategory(idx),
              child: AnimatedContainer(
                duration: ThalabMotion.effective(context, ThalabMotion.press),
                constraints: const BoxConstraints(minHeight: ThalabTouch.min),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected ? color : _cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: selected ? Colors.transparent : _borderColor,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _categoryIcons[idx],
                      size: 18,
                      color: selected
                          ? onSelected
                          : thalabReadableOnSurface(color, isDark: _isDark),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: selected
                            ? FontWeight.w900
                            : FontWeight.w700,
                        color: selected ? onSelected : _textColor,
                      ),
                    ),
                  ],
                ),
              ),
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
          color: selected ? ThalabPalette.onAccent(context) : _textColor,
        ),
        selectedColor: ThalabPalette.accent(context),
        backgroundColor: _cardBg,
        side: BorderSide(color: selected ? Colors.transparent : _borderColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.pill),
        ),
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
      padding: const EdgeInsets.fromLTRB(
        ThalabSpacing.xxxl,
        ThalabSpacing.xs,
        ThalabSpacing.xxxl,
        ThalabSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                chip(
                  l10n.galleryFilterAll,
                  _filter.type == GalleryTypeFilter.all,
                  () =>
                      _setFilter(_filter.copyWith(type: GalleryTypeFilter.all)),
                ),
                chip(
                  l10n.galleryFilterImages,
                  _filter.type == GalleryTypeFilter.image,
                  () => _setFilter(
                    _filter.copyWith(type: GalleryTypeFilter.image),
                  ),
                ),
                chip(
                  l10n.galleryFilterVideos,
                  _filter.type == GalleryTypeFilter.video,
                  () => _setFilter(
                    _filter.copyWith(type: GalleryTypeFilter.video),
                  ),
                ),
                chip(
                  l10n.galleryFilterToday,
                  _filter.period == GalleryPeriodFilter.today,
                  () => _setFilter(
                    _filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.today),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterLastWeek,
                  _filter.period == GalleryPeriodFilter.lastWeek,
                  () => _setFilter(
                    _filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.lastWeek),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterThisMonth,
                  _filter.period == GalleryPeriodFilter.thisMonth,
                  () => _setFilter(
                    _filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.thisMonth),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterThisYear,
                  _filter.period == GalleryPeriodFilter.thisYear,
                  () => _setFilter(
                    _filter.copyWith(
                      period: togglePeriod(GalleryPeriodFilter.thisYear),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterPortrait,
                  _filter.orientation == GalleryOrientationFilter.portrait,
                  () => _setFilter(
                    _filter.copyWith(
                      orientation: toggleOrientation(
                        GalleryOrientationFilter.portrait,
                      ),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterLandscape,
                  _filter.orientation == GalleryOrientationFilter.landscape,
                  () => _setFilter(
                    _filter.copyWith(
                      orientation: toggleOrientation(
                        GalleryOrientationFilter.landscape,
                      ),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterSquare,
                  _filter.orientation == GalleryOrientationFilter.square,
                  () => _setFilter(
                    _filter.copyWith(
                      orientation: toggleOrientation(
                        GalleryOrientationFilter.square,
                      ),
                    ),
                  ),
                ),
                chip(
                  l10n.galleryFilterFavorites,
                  _filter.favoritesOnly,
                  () => _setFilter(
                    _filter.copyWith(favoritesOnly: !_filter.favoritesOnly),
                  ),
                ),
                if (_filter.isActive)
                  chip(
                    l10n.galleryFilterClear,
                    false,
                    () => _setFilter(const GalleryFilter()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ThalabSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.gallerySearchResults(resultCount),
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                fontWeight: ThalabType.semibold,
                color: thalabMuted(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
