import 'dart:async';

import '../../core/pdf_export.dart';

import 'dart:io';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/labelled_switch.dart';
import '../../core/screen_awake.dart';

import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/locale_format.dart';
import '../../l10n/app_localizations.dart';
import 'media_file_info.dart';
import 'safe_share_prepare.dart';
import 'video_studio_logic.dart';
import 'viewer_decode_logic.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../music/music_controller.dart';
import 'media_events.dart';
import 'gallery_trash.dart';
import 'media_thumb_cache.dart';
import 'photo_editor_screen.dart';
import 'system_volume.dart';
import 'video_playback_logic.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/transitions.dart';

part 'pro_video_studio.dart';
part 'media_viewer_actions.dart';
part 'media_viewer_chrome.dart';
part 'media_viewer_zoom_page.dart';
part 'media_viewer_video_page.dart';
part 'media_viewer_crop_frame.dart';
part 'pro_video_studio_widgets.dart';
part 'pro_video_studio_views.dart';
part 'media_viewer_transfer_part.dart';
part 'media_viewer_video_options_part.dart';

class MediaViewerScreen extends StatefulWidget {
  final List<AssetEntity> assets;
  final int initialIndex;

  const MediaViewerScreen({
    super.key,
    required this.assets,
    required this.initialIndex,
  });

  @override
  State<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends State<MediaViewerScreen>
    with WidgetsBindingObserver {
  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
  late PageController _pageController;
  late List<AssetEntity> _items;
  late int _currentIndex;
  bool _chromeVisible = true;
  Timer? _chromeTimer;
  bool _videoPlaying = false;

  /// فاتح ورقة إعدادات الفيديو الحالي لترس الشريط العلوي:
  /// تسجّله صفحة الفيديو النشطة وحدها وتسحبه عند مغادرتها،
  /// فلا يفتح الترس خيارات فيديو غير المعروض.
  VoidCallback? _videoSettingsOpener;
  String? _videoSettingsAssetId;

  void _registerVideoSettings(String assetId, VoidCallback? opener) {
    // التسجيل يصل أثناء بناء/تفكيك الصفحات: يُرحَّل لما بعد
    // الإطار حتى لا يقع setState وسط البناء، وحارس الرقم يمنع
    // سحبًا متأخرًا من صفحة سابقة من مسح تسجيل الحالية.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (opener == null) {
        if (_videoSettingsAssetId != assetId) return;
        setState(() {
          _videoSettingsOpener = null;
          _videoSettingsAssetId = null;
        });
      } else if (_videoSettingsAssetId != assetId ||
          _videoSettingsOpener == null) {
        setState(() {
          _videoSettingsOpener = opener;
          _videoSettingsAssetId = assetId;
        });
      }
    });
  }

  bool _menuSuspendingVideo = false;
  bool _isScreenLocked = false;

  /// الصفحة الحالية مكبّرة (صورة أو فيديو): تمرير الصفحات يقف
  /// حتى يحرّك المستخدم الجزء المكبّر لا الصفحة التالية.
  bool _pageZoomed = false;

  /// عملية قائمة/فعل جارية: يمنع إعادة الدخول (نقر مزدوج يفتح
  /// ورقتين أو نسختين) ويُظهر مؤشرًا فوريًا.
  bool _busy = false;

  /// عدّاد تعليق الفيديو: أي ورقة/حوار/شاشة فوق العارض توقف الصوت
  /// حتى لا يتداخل مع الاستوديو أو تطبيق آخر، ثم يستأنف بنيّة المستخدم.
  int _suspendCount = 0;
  bool get _videoSuspended => _suspendCount > 0;

  Future<T> _withVideoSuspended<T>(Future<T> Function() body) async {
    if (mounted) _refresh(() => _suspendCount++);
    try {
      return await body();
    } finally {
      if (mounted && _suspendCount > 0) _refresh(() => _suspendCount--);
    }
  }

  /// إظهار الكروم العلوي وعناصر التشغيل فقط؛ الصف السفلي ثابت
  /// دائمًا في الفيديو والصور ولا يدخل في الإخفاء التلقائي.
  void _showChrome({bool scheduleHide = true}) {
    _chromeTimer?.cancel();
    if (!_chromeVisible && mounted) _refresh(() => _chromeVisible = true);
    if (scheduleHide) _scheduleChromeHide();
  }

  void _scheduleChromeHide() {
    _chromeTimer?.cancel();
    if (!_videoPlaying || _isScreenLocked || _slideshow || _busy) return;
    _chromeTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted && _videoPlaying && !_isScreenLocked && !_slideshow) {
        _refresh(() => _chromeVisible = false);
      }
    });
  }

  void _onPageZoomChanged(bool zoomed) {
    if (zoomed != _pageZoomed && mounted) {
      setState(() => _pageZoomed = zoomed);
    }
  }

  void _onVideoPlayingChanged(bool playing) {
    if (_videoPlaying == playing) return;
    _videoPlaying = playing;
    if (playing) {
      _scheduleChromeHide();
    } else {
      _chromeTimer?.cancel();
      if (!_chromeVisible && mounted) _refresh(() => _chromeVisible = true);
    }
  }

  void _setMenuSuspendingVideo(bool suspend) {
    if (_menuSuspendingVideo == suspend) return;
    _menuSuspendingVideo = suspend;
    _refresh(() => _suspendCount += suspend ? 1 : -1);
    if (suspend) {
      _chromeTimer?.cancel();
    } else {
      _scheduleChromeHide();
    }
  }

  /// يشغّل فعلًا واحدًا في كل مرة مع مؤشر فوري، ويبتلع أي خطأ
  /// برسالة موطّنة عامة بدل تسريب نص الاستثناء للمستخدم.
  Future<void> _runGuarded(Future<void> Function() body) async {
    if (_busy) return;
    _refresh(() => _busy = true);
    try {
      await body();
    } catch (e) {
      debugPrint('viewer action: $e');
      if (mounted) {
        _toast(AppLocalizations.of(context).galleryViewerTransferFailed);
      }
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  int _safeIndex(int i) {
    if (_items.isEmpty) return 0;
    return i.clamp(0, _items.length - 1).toInt();
  }

  Set<String> _favoriteIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _items = List<AssetEntity>.from(widget.assets);
    _currentIndex = _safeIndex(widget.initialIndex);
    _pageController = PageController(initialPage: _currentIndex);
    _loadFavorites();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // العرض الشرائحي وحده يحتاج إيقافًا: الفيديو له مراقبه في
    // صفحته، وباقي العارض بلا مؤقتات دورية.
    if (state == AppLifecycleState.resumed) {
      _resumeSlideshow();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _suspendSlideshow();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    _slideTimer?.cancel();
    _chromeTimer?.cancel();
    if (_slideshow) ScreenAwake.apply(false);
    _pageController.dispose();
    super.dispose();
  }

  /// يتغير بعد كل تعديل فيتجدد عرض الصفحة الحالية (صورة أو فيديو) بالنسخة الجديدة.
  int _reloadToken = 0;

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('gallery_favorite_ids') ?? [];
    if (mounted) {
      setState(() => _favoriteIds = saved.toSet());
    }
    // تنظيف معرّفات مفضلة ميتة (حُذف أصلها أو نُقل فتغيّر معرّفه):
    // تبقى القائمة صادقة ولا تتراكم للأبد.
    try {
      final alive = <String>{};
      for (final id in saved) {
        if (await AssetEntity.fromId(id) != null) alive.add(id);
      }
      if (alive.length != saved.length) {
        await prefs.setStringList('gallery_favorite_ids', alive.toList());
        if (mounted) setState(() => _favoriteIds = alive);
      }
    } catch (e) {
      debugPrint('viewer favorites prune: $e');
    }
  }

  /// ورقة مشاركة بخيارين صريحين: الأصل كما هو (قد يحمل موقعًا
  /// وبيانات جهاز في EXIF)، أو نسخة آمنة معاد ترميزها بلا بيانات
  /// وصفية (صور فقط — الفيديو والصور المتحركة لا يمكن نزع بياناتهما
  /// بالاعتماديات الحالية فلا ندّعي عكس ذلك).

  /// نسخة آمنة: إعادة ترميز في عزل (isolate) بلا EXIF/موقع، تُكتب
  /// مؤقتًا وتُحذف بعد إغلاق ورقة المشاركة. عند أي فشل لا نرجع
  /// للأصل صامتًا — فالمستخدم اختار الأمان تحديدًا.

  // ───────────────────────── أدوات مساعدة ─────────────────────────
  static const MethodChannel _toolsChannel = MethodChannel(
    'com.au7md.thalab_app/media_tools',
  );

  bool _slideshow = false;
  Timer? _slideTimer;

  // أسماء الشهور و«ص/م» من ARB المشترك (LocaleFormat/commonAm/Pm)
  // لا مصفوفة شهور خاصة بالعارض.

  // ───── نسخ / نقل إلى ألبوم ─────

  // ───────────────────────── الواجهة ─────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Scaffold(backgroundColor: ThalabPalette.night);
    }
    final currentAsset = _items[_currentIndex];
    final isFav = _favoriteIds.contains(currentAsset.id);
    final showChrome = _chromeVisible && !_isScreenLocked && !_slideshow;
    // ثابت أحمد: الصف السفلي كما هو في الفيديو والصور، لا يختفي
    // مع الكروم؛ يختفي فقط مع قفل اللمس أو عرض الشرائح.
    final showBottomBar = !_isScreenLocked && !_slideshow;

    return Scaffold(
      backgroundColor: ThalabPalette.night,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            physics: (_isScreenLocked || _pageZoomed)
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
            itemCount: _items.length,
            onPageChanged: (idx) {
              setState(() {
                _currentIndex = idx;
                _pageZoomed = false;
                _videoPlaying = false;
              });
              _showChrome();
            },
            itemBuilder: (context, index) {
              final asset = _items[index];
              if (asset.type == AssetType.video) {
                return _CinematicVideoPage(
                  key: ValueKey('${asset.id}_$_reloadToken'),
                  asset: asset,
                  isActivePage: index == _currentIndex,
                  suspended: _videoSuspended || _slideshow,
                  chromeVisible: showChrome,
                  isLocked: _isScreenLocked,
                  hasPrevious: index > 0,
                  hasNext: index + 1 < _items.length,
                  onToggleChrome: _onPageTap,
                  onShowChrome: _showChrome,
                  onPlayingChanged: _onVideoPlayingChanged,
                  onToggleLock: () => setState(() {
                    _isScreenLocked = !_isScreenLocked;
                    if (_isScreenLocked) _chromeTimer?.cancel();
                  }),
                  onPrevious: _goToPrevious,
                  onNext: _goToNext,
                  onZoomChanged: _onPageZoomChanged,
                  onRegisterSettingsOpener: _registerVideoSettings,
                );
              }
              return _ZoomablePhotoPage(
                key: ValueKey('${asset.id}_$_reloadToken'),
                asset: asset,
                isActivePage: index == _currentIndex,
                onToggleChrome: _onPageTap,
                onZoomChanged: _onPageZoomChanged,
              );
            },
          ),
          // تلاشي الأشرطة بدل ظهورها القاطع، وفوري عند تقليل الحركة.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !showChrome,
              child: AnimatedOpacity(
                opacity: showChrome ? 1 : 0,
                duration: ThalabMotion.effective(
                  context,
                  const Duration(milliseconds: 220),
                ),
                curve: ThalabMotion.micro,
                child: ExcludeSemantics(
                  excluding: !showChrome,
                  child: _topBar(currentAsset),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !showBottomBar,
              child: AnimatedOpacity(
                opacity: showBottomBar ? 1 : 0,
                duration: ThalabMotion.effective(
                  context,
                  const Duration(milliseconds: 220),
                ),
                curve: ThalabMotion.micro,
                child: ExcludeSemantics(
                  excluding: !showBottomBar,
                  child: _bottomBar(currentAsset, isFav),
                ),
              ),
            ),
          ),
          if (_busy)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white12),
                  ),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: ThalabPalette.accent(context),
                    ),
                  ),
                ),
              ),
            ),
          if (_isScreenLocked)
            Positioned(
              bottom: 104 + MediaQuery.of(context).padding.bottom,
              left: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: AppLocalizations.of(context).galleryViewerUnlock,
                child: GestureDetector(
                  onLongPress: () {
                    Haptics.selectionClick();
                    setState(() => _isScreenLocked = false);
                    _showChrome();
                  },
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: ThalabPalette.accent(context),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            color: ThalabPalette.accent(context),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppLocalizations.of(context).galleryViewerUnlock,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AlbumChoice {
  final String name;
  final String dir;
  final int count;

  /// ألبوم الملف الحالي نفسه: يُعرض معطّلًا لا وجهةً للنقل/النسخ.
  final bool isCurrent;

  /// كيان الألبوم لفحص تصادم أسماء الملفات قبل النسخ إليه.
  final AssetPathEntity? path;
  const _AlbumChoice(
    this.name,
    this.dir,
    this.count, {
    this.isCurrent = false,
    this.path,
  });
}

// =========================================================================
// صفحة عرض الصورة بالتكبير السلس
// =========================================================================

// =========================================================================
// مشغل الفيديو السينمائي المتكامل
// =========================================================================

// =========================================================================
// إطار القص التفاعلي ذو الـ 8 مقابض
// =========================================================================

// =========================================================================
// استوديو تحرير الفيديو المتكامل
// =========================================================================
