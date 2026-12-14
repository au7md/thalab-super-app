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

// تقسيم مرحلة 4 دفعة 2: حالات فارغة/إذن + ألبومات عادية وذكية +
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

  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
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
  // getter لا static final: لونا التمييز يتبعان اختيار المستخدم
  // الحالي بدل تجميد أول قيمة قُرئت.
  static List<Color> get _categoryColors => [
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

  /// إشعار داخلي من المحررين/العارض (حفظ، نقل، نسخ) — أسرع وأضمن من إشعارات النظام.



  // ───────────────────────── التحميل ─────────────────────────



  /// للبحث والترتيب بالاسم نحتاج كل العناصر في الذاكرة.





  // ───────────────────────── ألبومي الخاص (G5) ─────────────────────────

  /// حلّ عناصر الألبوم الخاص بمعرّفاتها (فردي + عضوية ألبومات
  /// مخفية) وتنقية معرّفات ملفات حُذفت من الجهاز من القائمة
  /// الفردية، كتنقية المفضلة. لا تُعرض النتيجة إلا بعد الفتح.



  /// بوابة قبل أي إخفاء: بلا بصمة/رمز جهاز لا إخفاء، حتى لا
  /// يُحبس ما أُخفي بلا وسيلة فتح.






  /// ترجمة أصل لبيانات وصفية بلا موقع/مسار (الخصوصية بالبناء).


  // ───────────────────────── الألبومات الذكية (G1) ─────────────────────────

  SmartAlbumRule? get _selectedSmartAlbum =>
      _selectedCategory == 10 ? _smartAlbums.byId(_selectedSmartAlbumId) : null;

  bool get _inSmartAlbumView => _selectedSmartAlbum != null;

  /// ترجمة أصل لقواعد الألبوم الذكي: وجود موقع فقط بلا إحداثيات.
  /// أندرويد 10+ يحجب موقع MediaStore من القوائم أصلًا، فغيابه هناك
  /// «غير معروف» لا «بدون موقع»؛ على iOS غيابه يعني فعلًا لا موقع.
  /// لا نقرأ EXIF كل ملف لملء الفراغ: بطيء ويمس موقعًا لا نحتاجه.

  /// أعضاء الألبوم الذكي بلا المخفي: غلافه وعدده من هذه القائمة،
  /// فدخول مخفي فيها كان سيسرّب صورته وعددًا يشمله.





  /// ورقة وسوم التحديد: شرائح تبديل للوسوم الموجودة + إدخال جديد.
  /// التبديل فوري الحفظ؛ لا زر تأكيد يضيع عمل المستخدم إن أغلق الورقة.

  // ───────────────────────── القوائم المعروضة ─────────────────────────

  bool get _inAlbumView => _selectedCategory == 3 && _selectedAlbum != null;

  /// الترتيب غير الزمني لا يُجمَّع بالأيام.
  bool get _flatSort =>
      _sortType != GallerySort.newest && _sortType != GallerySort.oldest;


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





  bool get _onlyImagesSelected =>
      _selected.isNotEmpty &&
      _selected.values.every((a) => a.type == AssetType.image);

  bool get _allSelectedAreFav =>
      _selected.isNotEmpty && _selected.keys.every(_favoriteIds.contains);




  /// حذف المحدد: نقل لسلة نظام أندرويد (قابل للاستعادة) أو حذف نهائي
  /// صريح. لا يُعلن نجاح إلا لما أعاده النظام فعلًا؛ الباقي يبقى محددًا
  /// ويُقال عدده، ورفض موافقة النظام لا يُقدَّم كحذف.


  /// «قارن وصفِّ» (G2) من التحديد المتعدد — ويعمل من فئة
  /// المكررات بنفس الطريق لأن تحديدها هو التحديد نفسه. النقل
  /// للسلة يمر بمسار المعرض القائم حصرًا.


  /// إزالة ما نجح فعلًا من القوائم والمفضلة والتحديد؛ الباقي يبقى محددًا
  /// ليقرر المستخدم إعادة المحاولة أو الإلغاء بنفسه.



  // ───────────────────────── البحث / الأعمدة ─────────────────────────







  /// عنوان مجموعة زمنية: النوع من منطق التجميع النقي، والنص كله
  /// من l10n (أسماء الشهور/الأيام من ARB المشترك).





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
        final onSelected =
            color.computeLuminance() > 0.179 ? Colors.black : Colors.white;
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
                constraints:
                    const BoxConstraints(minHeight: ThalabTouch.min),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected ? color : _cardBg,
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
                        size: 18,
                        color: selected
                            ? onSelected
                            : thalabReadableOnSurface(color,
                                isDark: _isDark)),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w900 : FontWeight.w700,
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

}