import 'dart:async';
import '../../core/pdf_export.dart';
import 'dart:io';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/haptics.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart' show compute;
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/locale_format.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import 'media_file_info.dart';
import 'video_studio_logic.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../music/music_controller.dart';
import 'gallery_private_album.dart';
import 'media_events.dart';
import 'photo_editor_screen.dart';
import 'gallery_sunny.dart';

part 'pro_video_studio.dart';
part 'media_viewer_actions.dart';
part 'media_viewer_chrome.dart';
part 'media_viewer_zoom_page.dart';
part 'media_viewer_video_page.dart';
part 'media_viewer_crop_frame.dart';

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

class _MediaViewerScreenState extends State<MediaViewerScreen> {

  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
  late PageController _pageController;
  late List<AssetEntity> _items;
  late int _currentIndex;
  bool _chromeVisible = true;
  bool _isScreenLocked = false;
  bool _photoZoomed = false;

  int _safeIndex(int i) {
    if (_items.isEmpty) return 0;
    return i.clamp(0, _items.length - 1).toInt();
  }
  Set<String> _favoriteIds = {};

  @override
  void initState() {
    super.initState();
    _items = List<AssetEntity>.from(widget.assets);
    _currentIndex = _safeIndex(widget.initialIndex);
    _pageController = PageController(initialPage: _currentIndex);
    _loadFavorites();
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    _slideTimer?.cancel();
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
  }

  /// ورقة مشاركة بخيارين صريحين: الأصل كما هو (قد يحمل موقعًا
  /// وبيانات جهاز في EXIF)، أو نسخة آمنة معاد ترميزها بلا بيانات
  /// وصفية (صور فقط — الفيديو والصور المتحركة لا يمكن نزع بياناتهما
  /// بالاعتماديات الحالية فلا ندّعي عكس ذلك).

  /// نسخة آمنة: إعادة ترميز في عزل (isolate) بلا EXIF/موقع، تُكتب
  /// مؤقتًا وتُحذف بعد إغلاق ورقة المشاركة. عند أي فشل لا نرجع
  /// للأصل صامتًا — فالمستخدم اختار الأمان تحديدًا.

  // ───────────────────────── أدوات مساعدة ─────────────────────────
  static const MethodChannel _toolsChannel = MethodChannel('com.au7md.thalab_app/media_tools');

  bool _slideshow = false;
  Timer? _slideTimer;

  // أسماء الشهور و«ص/م» من ARB المشترك (LocaleFormat/commonAm/Pm)
  // لا مصفوفة شهور خاصة بالعارض.

  // ───── نسخ / نقل إلى ألبوم ─────

  // ───────────────────────── الواجهة ─────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Scaffold(backgroundColor: GallerySunny.night);
    }
    final currentAsset = _items[_currentIndex];
    final isFav = _favoriteIds.contains(currentAsset.id);
    final showChrome = _chromeVisible && !_isScreenLocked && !_slideshow;

    return Scaffold(
      backgroundColor: GallerySunny.night,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            physics: (_isScreenLocked || _photoZoomed)
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
            itemCount: _items.length,
            onPageChanged: (idx) => setState(() {
              _currentIndex = idx;
              _photoZoomed = false;
            }),
            itemBuilder: (context, index) {
              final asset = _items[index];
              if (asset.type == AssetType.video) {
                return _CinematicVideoPage(
                  key: ValueKey('${asset.id}_$_reloadToken'),
                  asset: asset,
                  isActivePage: index == _currentIndex,
                  chromeVisible: showChrome,
                  isLocked: _isScreenLocked,
                  hasPrevious: index > 0,
                  hasNext: index + 1 < _items.length,
                  onToggleChrome: _onPageTap,
                  onToggleLock: () => setState(() => _isScreenLocked = !_isScreenLocked),
                  onPrevious: _goToPrevious,
                  onNext: _goToNext,
                  onOpenEditor: () => _openEditor(asset),
                );
              }
              return _ZoomablePhotoPage(
                key: ValueKey('${asset.id}_$_reloadToken'),
                asset: asset,
                onToggleChrome: _onPageTap,
                onZoomChanged: (z) {
                  if (z != _photoZoomed) setState(() => _photoZoomed = z);
                },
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
                    context, const Duration(milliseconds: 220)),
                curve: ThalabMotion.micro,
                child: ExcludeSemantics(
                    excluding: !showChrome, child: _topBar(currentAsset)),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !showChrome,
              child: AnimatedOpacity(
                opacity: showChrome ? 1 : 0,
                duration: ThalabMotion.effective(
                    context, const Duration(milliseconds: 220)),
                curve: ThalabMotion.micro,
                child: ExcludeSemantics(
                    excluding: !showChrome,
                    child: _bottomBar(currentAsset, isFav)),
              ),
            ),
          ),
          if (_isScreenLocked)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 18,
              child: Semantics(
                button: true,
                label: AppLocalizations.of(context).galleryViewerUnlock,
                child: GestureDetector(
                  onTap: () => setState(() => _isScreenLocked = false),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: GallerySunny.orange),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded,
                            color: GallerySunny.orange, size: 18),
                        const SizedBox(width: 6),
                        Text(AppLocalizations.of(context).galleryViewerUnlock,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12)),
                      ],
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
  const _AlbumChoice(this.name, this.dir, this.count);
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

