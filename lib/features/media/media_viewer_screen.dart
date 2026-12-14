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

part 'pro_video_studio.dart';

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

  Future<void> _toggleFavorite(AssetEntity asset) async {
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      if (_favoriteIds.contains(asset.id)) {
        _favoriteIds.remove(asset.id);
      } else {
        _favoriteIds.add(asset.id);
      }
    });
    await prefs.setStringList('gallery_favorite_ids', _favoriteIds.toList());
  }

  /// ورقة مشاركة بخيارين صريحين: الأصل كما هو (قد يحمل موقعًا
  /// وبيانات جهاز في EXIF)، أو نسخة آمنة معاد ترميزها بلا بيانات
  /// وصفية (صور فقط — الفيديو والصور المتحركة لا يمكن نزع بياناتهما
  /// بالاعتماديات الحالية فلا ندّعي عكس ذلك).
  Future<void> _shareCurrent(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    final isGif = !isVideo && isAnimatedImageName(asset.title);
    final safeAvailable = !isVideo && !isGif;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Semantics(
                  header: true,
                  child: Text(l10n.galleryViewerShare,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF333333),
                  child: Icon(Icons.share_outlined, color: Colors.white70),
                ),
                title: Text(l10n.galleryViewerShareOriginal,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                subtitle: Text(l10n.galleryViewerShareOriginalSub,
                    style: const TextStyle(color: Colors.white54)),
                onTap: () => Navigator.pop(ctx, 'original'),
              ),
              ListTile(
                enabled: safeAvailable,
                leading: CircleAvatar(
                  backgroundColor: safeAvailable
                      ? ThalabTheme.foxOrange
                      : const Color(0xFF2A2A2A),
                  child: Icon(Icons.shield_outlined,
                      color:
                          safeAvailable ? ThalabTheme.onAccent : Colors.white54),
                ),
                title: Text(l10n.galleryViewerShareSafe,
                    style: TextStyle(
                        color: safeAvailable ? Colors.white : Colors.white54,
                        fontWeight: FontWeight.w700)),
                subtitle: Text(
                  isVideo
                      ? l10n.galleryViewerShareSafeUnavailableVideo
                      : isGif
                          ? l10n.galleryViewerShareSafeUnavailableGif
                          : l10n.galleryViewerShareSafeSub,
                  style: const TextStyle(color: Colors.white54),
                ),
                onTap: safeAvailable ? () => Navigator.pop(ctx, 'safe') : null,
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == 'original') {
      await _shareOriginal(asset);
    } else if (choice == 'safe') {
      await _shareSafe(asset);
    }
  }

  Future<void> _shareOriginal(AssetEntity asset) async {
    final file = await asset.originFile ?? await asset.file;
    if (file != null) {
      await Share.shareXFiles([XFile(file.path)]);
    } else if (mounted) {
      _toast(AppLocalizations.of(context).galleryViewerShareFailed);
    }
  }

  /// نسخة آمنة: إعادة ترميز في عزل (isolate) بلا EXIF/موقع، تُكتب
  /// مؤقتًا وتُحذف بعد إغلاق ورقة المشاركة. عند أي فشل لا نرجع
  /// للأصل صامتًا — فالمستخدم اختار الأمان تحديدًا.
  Future<void> _shareSafe(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    _toast(l10n.galleryViewerSharePreparing);
    File? temp;
    try {
      final bytes = await asset.originBytes;
      if (bytes == null) throw StateError('no origin bytes');
      final safe = await compute(stripImageMetadataIsolate, bytes);
      if (safe == null) throw StateError('strip failed');
      final dir = await getTemporaryDirectory();
      temp =
          File('${dir.path}/${safeShareFileName(asset.title, safe.extension)}');
      await temp.writeAsBytes(safe.bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Share.shareXFiles(
        [XFile(temp.path, mimeType: safe.mimeType)],
      );
    } catch (e) {
      debugPrint('viewer safe share: $e');
      if (mounted) _toast(l10n.galleryViewerShareSafeFailed);
    } finally {
      try {
        if (temp != null && await temp.exists()) await temp.delete();
      } catch (_) {}
    }
  }
  Future<void> _deleteCurrent(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.galleryViewerDeleteTitle,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w900)),
        content: Text(
          isVideo
              ? l10n.galleryViewerDeleteVideoBody
              : l10n.galleryViewerDeletePhotoBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete,
                style: const TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    List<String> deleted = [];
    try {
      deleted = await PhotoManager.editor.deleteWithIds([asset.id]);
    } catch (e) {
      debugPrint('viewer delete: $e');
    }
    if (!mounted) return;
    if (deleted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.galleryViewerDeleteFailed)),
      );
      return;
    }
    final i = _items.indexWhere((a) => a.id == asset.id);
    if (i < 0) return;
    if (_items.length == 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _items.removeAt(i);
      if (_currentIndex >= _items.length) _currentIndex = _items.length - 1;
      _favoriteIds.remove(asset.id);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('gallery_favorite_ids', _favoriteIds.toList());
  }

  void _goToNext() {
    if (_currentIndex + 1 < _items.length) {
      _pageController.nextPage(
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 280)),
        curve: ThalabMotion.enter,
      );
    }
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 280)),
        curve: ThalabMotion.enter,
      );
    }
  }

  Future<void> _showMediaDetails(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    // الأصل لا نسخة الكاش: الحجم والمسار المعروضان يجب أن يخصّا
    // الملف الحقيقي على الجهاز.
    final file = await asset.originFile ?? await asset.file;
    final sizeBytes =
        file != null && await file.exists() ? await file.length() : null;
    // كشف موقع EXIF من ترويسة JPEG فقط (أول 256KB) دون فكّ الصورة.
    var hasGps = false;
    if (!isVideo && file != null) {
      try {
        final head = await file
            .openRead(0, 262144)
            .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
        hasGps = jpegHasGps(Uint8List.fromList(head));
      } catch (e) {
        debugPrint('viewer gps check: $e');
      }
    }
    if (!mounted) return;

    String dateTimeLabel(DateTime d) => '${_dateLabel(d)} • ${_timeLabel(d)}';
    final w = asset.orientatedWidth;
    final h = asset.orientatedHeight;
    final aspect = aspectRatioLabel(w, h);
    final mp = megapixelsLabel(w, h);
    final dimensions = [
      '$w × $h',
      if (aspect != null) aspect,
      if (mp != null) mp,
    ].join(' • ');
    final created = asset.createDateTime;
    final modified = asset.modifiedDateTime;
    final album = asset.relativePath?.trim();

    void copyValue(String value) {
      Clipboard.setData(ClipboardData(text: value));
      _toast(l10n.galleryViewerInfoCopied);
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.galleryViewerInfoTitle,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 14),
                if (hasGps) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.location_on_outlined,
                            color: ThalabTheme.foxOrange, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(l10n.galleryViewerInfoLocationWarning,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _InfoLine(
                  label: l10n.galleryViewerInfoName,
                  value: asset.title ?? '-',
                  copyLabel: l10n.galleryViewerInfoCopy,
                  onCopy: asset.title == null
                      ? null
                      : () => copyValue(asset.title!),
                ),
                _InfoLine(
                  label: l10n.galleryViewerInfoType,
                  value: isVideo
                      ? l10n.galleryViewerInfoTypeVideo
                      : l10n.galleryViewerInfoTypeImage,
                ),
                _InfoLine(
                    label: l10n.galleryViewerInfoDimensions, value: dimensions),
                if (sizeBytes != null)
                  _InfoLine(
                    label: l10n.galleryViewerInfoSize,
                    value: formatMediaBytes(sizeBytes, [
                      l10n.galleryViewerUnitByte,
                      l10n.galleryViewerUnitKilobyte,
                      l10n.galleryViewerUnitMegabyte,
                      l10n.galleryViewerUnitGigabyte,
                    ]),
                  ),
                if (isVideo)
                  _InfoLine(
                    label: l10n.galleryViewerInfoDuration,
                    value:
                        formatMediaDuration(Duration(seconds: asset.duration)),
                  ),
                _InfoLine(
                    label: l10n.galleryViewerInfoCreated,
                    value: dateTimeLabel(created)),
                if (modified.difference(created).abs() >
                    const Duration(minutes: 1))
                  _InfoLine(
                      label: l10n.galleryViewerInfoModified,
                      value: dateTimeLabel(modified)),
                if (album != null && album.isNotEmpty)
                  _InfoLine(label: l10n.galleryViewerInfoAlbum, value: album),
                if (file != null)
                  _InfoLine(
                    label: l10n.galleryViewerInfoPath,
                    value: file.path,
                    copyLabel: l10n.galleryViewerInfoCopy,
                    onCopy: () => copyValue(file.path),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Future<void> _openEditor(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null || !mounted) return;

    if (asset.type == AssetType.image) {
      final saved = await Navigator.push<AssetEntity?>(
        context,
        MaterialPageRoute(
          builder: (_) => ProPhotoEditorScreen(imageFile: file),
        ),
      );
      // النسخة المعدّلة تظهر فورًا في مكان الصورة، والأصل يبقى بجانبها
      if (saved != null && mounted) {
        setState(() => _items.insert(_currentIndex, saved));
      }
      return;
    } else if (asset.type == AssetType.video) {
      final saved = await Navigator.push<AssetEntity?>(
        context,
        MaterialPageRoute(
          builder: (_) => _ProVideoStudioScreen(videoFile: file),
        ),
      );
      if (saved != null && mounted) {
        setState(() => _items.insert(_currentIndex, saved));
      }
      return;
    }
    if (mounted) setState(() => _reloadToken++);
  }

  // ───────────────────────── أدوات مساعدة ─────────────────────────
  static const MethodChannel _toolsChannel = MethodChannel('com.au7md.thalab_app/media_tools');

  bool _slideshow = false;
  Timer? _slideTimer;

  // أسماء الشهور و«ص/م» من ARB المشترك (LocaleFormat/commonAm/Pm)
  // لا مصفوفة شهور خاصة بالعارض.
  String _dateLabel(DateTime d) =>
      '${d.day} ${LocaleFormat.monthName(AppLocalizations.of(context), d.month)} ${d.year}';
  String _timeLabel(DateTime d) {
    final l10n = AppLocalizations.of(context);
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final suffix = d.hour < 12 ? l10n.commonAm : l10n.commonPm;
    return '$h:${d.minute.toString().padLeft(2, '0')} $suffix';
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _removeItem(String id) {
    final i = _items.indexWhere((a) => a.id == id);
    if (i < 0) return;
    if (_items.length == 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _items.removeAt(i);
      if (_currentIndex >= _items.length) _currentIndex = _items.length - 1;
    });
  }

  void _onPageTap() {
    if (_slideshow) {
      _stopSlideshow();
      return;
    }
    setState(() => _chromeVisible = !_chromeVisible);
  }

  void _startSlideshow() {
    _slideTimer?.cancel();
    setState(() {
      _slideshow = true;
      _chromeVisible = false;
    });
    _toast(AppLocalizations.of(context).galleryViewerSlideshowRunning);
    _slideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final cur = _items[_currentIndex];
      if (cur.type == AssetType.video || _currentIndex + 1 >= _items.length) {
        _stopSlideshow();
        return;
      }
      _goToNext();
    });
  }

  void _stopSlideshow() {
    _slideTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _slideshow = false;
      _chromeVisible = true;
    });
  }

  Future<void> _useAs(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _toolsChannel.invokeMethod('useAs', {'id': asset.id, 'video': false});
    } on PlatformException catch (e) {
      _toast(e.message ?? l10n.galleryViewerUseAsFailed);
    }
  }

  Future<void> _openWith(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _toolsChannel.invokeMethod(
          'openWith', {'id': asset.id, 'video': asset.type == AssetType.video});
    } on PlatformException catch (e) {
      _toast(e.message ?? l10n.galleryViewerOpenWithFailed);
    }
  }

  Future<void> _imageToPdf(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      _toast(l10n.galleryViewerPdfCreating);
      const maxSide = 2000;
      final w = asset.orientatedWidth;
      final h = asset.orientatedHeight;
      final longest = w > h ? w : h;
      final scale = longest > maxSide ? maxSide / longest : 1.0;
      final bytes = await asset.thumbnailDataWithSize(
        ThumbnailSize((w * scale).round().clamp(1, maxSide).toInt(),
            (h * scale).round().clamp(1, maxSide).toInt()),
        quality: 88,
      );
      if (bytes == null) {
        _toast(l10n.galleryViewerPdfReadFailed);
        return;
      }
      final pdf = pw.Document();
      final image = pw.MemoryImage(bytes);
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ));
      final saved = await savePdfToDevice(
        'Thalab_Image_${DateTime.now().millisecondsSinceEpoch}.pdf',
        await pdf.save(),
      );
      final file = saved.file;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(saved.inDownloads
              ? l10n.galleryViewerPdfSavedTo(file.path)
              : l10n.galleryViewerPdfSavedAppFolder),
          action: SnackBarAction(
            label: l10n.commonShare,
            textColor: ThalabTheme.foxOrange,
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        ));
    } catch (e) {
      _toast(l10n.galleryViewerPdfCreateFailed('$e'));
    }
  }

  // ───── نسخ / نقل إلى ألبوم ─────
  Future<String?> _pickAlbumDir(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    // ألبوم مخفي كاملًا لا يظهر حتى كوجهة نقل/نسخ باسمه وعدده.
    final prefs = await SharedPreferences.getInstance();
    final privateAlbumIds =
        (prefs.getStringList(PrivateAlbumStore.albumIdsKey) ??
                const <String>[])
            .toSet();
    final paths = (await PhotoManager.getAssetPathList(type: RequestType.common))
        .where((p) => !p.isAll && !privateAlbumIds.contains(p.id))
        .toList();
    final choices = <_AlbumChoice>[];
    for (final p in paths) {
      try {
        final c = await p.assetCountAsync;
        if (c == 0) continue;
        final first = await p.getAssetListRange(start: 0, end: 1);
        var dir = first.isEmpty ? null : first.first.relativePath;
        dir ??= '${isVideo ? 'Movies' : 'Pictures'}/${p.name}';
        if (dir.endsWith('/')) dir = dir.substring(0, dir.length - 1);
        choices.add(_AlbumChoice(p.name, dir, c));
      } catch (e) { debugPrint('media_viewer_screen.dart: enumerate albums failed: $e'); }
    }
    if (!mounted) return null;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(l10n.galleryViewerPickAlbum,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: ThalabTheme.foxOrange,
                  child: Icon(Icons.add_rounded, color: ThalabTheme.onAccent),
                ),
                title: Text(l10n.galleryViewerNewAlbum,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(ctx, '__new__'),
              ),
              for (final c in choices)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF333333),
                    child: Icon(Icons.photo_album_rounded, color: Colors.white70),
                  ),
                  title: Text(c.name, style: const TextStyle(color: Colors.white)),
                  subtitle: Text('${c.count}', style: const TextStyle(color: Colors.white54)),
                  onTap: () => Navigator.pop(ctx, c.dir),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != '__new__') return picked;
    if (!mounted) return null;
    final ctrl = TextEditingController();
    String? name;
    try {
      name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.galleryViewerNewAlbumName,
            style: const TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: l10n.galleryViewerNewAlbumHint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(l10n.galleryViewerCreate,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      );
    } finally {
      ctrl.dispose();
    }
    if (name == null || name.isEmpty) return null;
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return '${isVideo ? 'Movies' : 'Pictures'}/$safe';
  }

  Future<bool> _copyToDir(AssetEntity a, String dir) async {
    try {
      final isVideo = a.type == AssetType.video;
      var name = a.title ?? 'Thalab_${DateTime.now().millisecondsSinceEpoch}';
      if (!name.contains('.')) name += isVideo ? '.mp4' : '.jpg';
      if (isVideo) {
        final f = await a.originFile;
        if (f == null) return false;
        await PhotoManager.editor.saveVideo(f, title: name, relativePath: dir);
      } else {
        final bytes = await a.originBytes;
        if (bytes == null) return false;
        await PhotoManager.editor.saveImage(bytes, filename: name, title: name, relativePath: dir);
      }
      return true;
    } catch (e) {
      debugPrint('copyToDir: $e');
      return false;
    }
  }

  Future<void> _transfer(AssetEntity asset, {required bool move}) async {
    final l10n = AppLocalizations.of(context);
    final dir = await _pickAlbumDir(asset);
    if (dir == null || !mounted) return;
    _toast(move ? l10n.galleryViewerMoving : l10n.galleryViewerCopying);
    final ok = await _copyToDir(asset, dir);
    if (!ok) {
      _toast(l10n.galleryViewerTransferFailed);
      return;
    }
    if (move) {
      List<String> deleted = [];
      try {
        deleted = await PhotoManager.editor.deleteWithIds([asset.id]);
      } catch (e) { debugPrint('media_viewer_screen.dart: delete photo failed: $e'); }
      if (deleted.isNotEmpty) {
        _removeItem(asset.id);
        _toast(l10n.galleryViewerMovedTo(dir.split('/').last));
      } else {
        _toast(l10n.galleryViewerCopiedOriginalKept);
      }
    } else {
      _toast(l10n.galleryViewerCopiedTo(dir.split('/').last));
    }
    MediaEvents.bump();
  }

  // ───────────────────────── الواجهة ─────────────────────────
  Widget _circleBtn(IconData icon, VoidCallback? onTap,
      {required String label, double size = 50, Color color = Colors.white}) {
    // هدف لمس لا يقل عن 48 مهما طلب المستدعي، وصبغة عائمة كثيفة
    // حتى يبقى الأبيض مقروءًا فوق صورة فاتحة (طبقة وظيفية فقط).
    final effectiveSize = size < ThalabTouch.min ? ThalabTouch.min : size;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.black.withValues(alpha: 0.62),
          shape: const CircleBorder(side: BorderSide(color: Colors.white12)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
                width: effectiveSize,
                height: effectiveSize,
                child: Icon(icon, color: color, size: 24)),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String text, {Color? color}) {
    return PopupMenuItem<String>(
      value: value,
      height: 50,
      child: Row(
        children: [
          Icon(icon, color: color ?? Colors.white70, size: 21),
          const SizedBox(width: 14),
          Text(text, style: TextStyle(color: color ?? Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  void _onMenu(String val, AssetEntity a) {
    switch (val) {
      case 'copyAlbum':
        _transfer(a, move: false);
        break;
      case 'moveAlbum':
        _transfer(a, move: true);
        break;
      case 'pdf':
        _imageToPdf(a);
        break;
      case 'useAs':
        _useAs(a);
        break;
      case 'openWith':
        _openWith(a);
        break;
      case 'slideshow':
        _startSlideshow();
        break;
      case 'copyName':
        Clipboard.setData(ClipboardData(text: a.title ?? ''));
        _toast(AppLocalizations.of(context).galleryViewerFileNameCopied);
        break;
    }
  }

  Widget _topBar(AssetEntity a) {
    final l10n = AppLocalizations.of(context);
    final dt = a.createDateTime;
    final isImage = a.type == AssetType.image;
    return Container(
      padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 8, 14, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xE6000000), Color(0x00000000)],
        ),
      ),
      child: Row(
        children: [
          _circleBtn(Icons.arrow_back_rounded, () => Navigator.maybePop(context),
              label: l10n.commonBack, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_dateLabel(dt),
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${_timeLabel(dt)}  •  ${l10n.galleryViewerCounter(_safeIndex(_currentIndex) + 1, _items.length)}',
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: l10n.galleryViewerMore,
            offset: const Offset(0, 52),
            color: const Color(0xFF2B2B2B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            onSelected: (v) => _onMenu(v, a),
            child: Container(
              width: ThalabTouch.min,
              height: ThalabTouch.min,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.62),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white12),
              ),
              child: const Icon(Icons.more_vert_rounded, color: Colors.white),
            ),
            itemBuilder: (_) => [
              _menuItem('copyAlbum', Icons.copy_rounded, l10n.galleryViewerCopyToAlbum),
              _menuItem('moveAlbum', Icons.drive_file_move_outline, l10n.galleryViewerMoveToAlbum),
              const PopupMenuDivider(height: 1),
              if (isImage) _menuItem('pdf', Icons.picture_as_pdf_outlined, l10n.galleryConvertToPdf),
              if (isImage) _menuItem('useAs', Icons.wallpaper_rounded, l10n.galleryViewerUseAs),
              if (isImage) _menuItem('slideshow', Icons.slideshow_rounded, l10n.galleryViewerSlideshow),
              _menuItem('openWith', Icons.open_in_new_rounded, l10n.galleryViewerOpenWith),
              _menuItem('copyName', Icons.drive_file_rename_outline_rounded, l10n.galleryViewerCopyFileName),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(AssetEntity a, bool isFav) {
    final l10n = AppLocalizations.of(context);
    final isVideo = a.type == AssetType.video;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 14 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withValues(alpha: isVideo ? 0.0 : 0.72)],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _circleBtn(Icons.share_outlined, () => _shareCurrent(a),
              label: l10n.galleryViewerShare, size: 52),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.68),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  iconSize: 25,
                  tooltip: isFav
                      ? l10n.galleryViewerFavoriteRemove
                      : l10n.galleryViewerFavoriteAdd,
                  icon: Icon(isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFav ? Colors.redAccent : Colors.white),
                  onPressed: () => _toggleFavorite(a),
                ),
                const SizedBox(width: 4),
                IconButton(
                  iconSize: 25,
                  tooltip: isVideo
                      ? l10n.galleryViewerEditVideo
                      : l10n.galleryViewerEditPhoto,
                  icon: Icon(isVideo ? Icons.content_cut_rounded : Icons.edit_outlined, color: Colors.white),
                  onPressed: () => _openEditor(a),
                ),
                const SizedBox(width: 4),
                IconButton(
                  iconSize: 25,
                  tooltip: l10n.commonDelete,
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                  onPressed: () => _deleteCurrent(a),
                ),
              ],
            ),
          ),
          _circleBtn(Icons.info_outline_rounded, () => _showMediaDetails(a),
              label: l10n.galleryViewerInfoTitle, size: 52),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }
    final currentAsset = _items[_currentIndex];
    final isFav = _favoriteIds.contains(currentAsset.id);
    final showChrome = _chromeVisible && !_isScreenLocked && !_slideshow;

    return Scaffold(
      backgroundColor: Colors.black,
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
                      border: Border.all(color: ThalabTheme.foxOrange),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded,
                            color: ThalabTheme.foxOrange, size: 18),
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
class _ZoomablePhotoPage extends StatefulWidget {
  final AssetEntity asset;
  final VoidCallback onToggleChrome;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomablePhotoPage({
    super.key, // <--- تم إضافة هذا السطر هنا
    required this.asset,
    required this.onToggleChrome,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<_ZoomablePhotoPage>
    with SingleTickerProviderStateMixin {
  final TransformationController _tc = TransformationController();
  late final AnimationController _anim;
  Animation<Matrix4>? _tween;
  Offset _doubleTapPos = Offset.zero;
  bool _zoomed = false;
  File? _file;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
      ..addListener(() {
        if (_tween != null) _tc.value = _tween!.value;
      });
    _load();
  }

  Future<void> _load() async {
    final f = await widget.asset.originFile;
    if (mounted) setState(() => _file = f);
  }

  @override
  void dispose() {
    _anim.dispose();
    _tc.dispose();
    super.dispose();
  }

  void _animateTo(Matrix4 target) {
    // تقليل الحركة: قفزة فورية للهدف بلا انزلاق تكبير.
    if (ThalabMotion.reduced(context)) {
      _anim.stop();
      _tc.value = target;
      return;
    }
    _tween = Matrix4Tween(begin: _tc.value, end: target)
        .chain(CurveTween(curve: ThalabMotion.enter))
        .animate(_anim);
    _anim
      ..reset()
      ..forward();
  }

  void _setZoomed(bool z) {
    if (_zoomed == z) return;
    _zoomed = z;
    widget.onZoomChanged(z);
  }

  void _onDoubleTap() {
    if (_zoomed) {
      _animateTo(Matrix4.identity());
      _setZoomed(false);
    } else {
      final p = _doubleTapPos;
      const scale = 2.6;
      final m = Matrix4.identity()
        ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
      _animateTo(m);
      _setZoomed(true);
    }
    Haptics.lightImpact();
  }

  void _onInteractionEnd() {
    final scale = _tc.value.getMaxScaleOnAxis();
    if (scale <= 1.02) {
      _animateTo(Matrix4.identity());
      _setZoomed(false);
    } else {
      _setZoomed(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_file == null) {
      return Center(
        child: CircularProgressIndicator(color: ThalabTheme.foxOrange),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onToggleChrome,
      onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
      onDoubleTap: _onDoubleTap,
      child: InteractiveViewer(
        transformationController: _tc,
        minScale: 1.0,
        maxScale: 6.0,
        clipBehavior: Clip.none,
        panEnabled: _zoomed,
        // تفعيل التحريك أثناء القرص نفسه لا بعد انتهائه فقط: كان
        // المستخدم يقرص للتكبير ثم لا يستطيع الإزاحة إلا بإصبع ثانٍ.
        onInteractionUpdate: (_) {
          if (_tc.value.getMaxScaleOnAxis() > 1.02 && !_zoomed) {
            setState(() => _setZoomed(true));
          }
        },
        onInteractionEnd: (_) => _onInteractionEnd(),
        child: Center(
          child: Semantics(
            image: true,
            label: widget.asset.title ??
                AppLocalizations.of(context).galleryViewerPhoto,
            child: Image.file(
              _file!,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white38,
                size: 64,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// مشغل الفيديو السينمائي المتكامل
// =========================================================================
class _CinematicVideoPage extends StatefulWidget {
  final AssetEntity asset;
  final bool isActivePage;
  final bool chromeVisible;
  final bool isLocked;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback onToggleChrome;
  final VoidCallback onToggleLock;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenEditor;

  const _CinematicVideoPage({
    super.key, // <--- تم إضافة هذا السطر هنا لحل المشكلة
    required this.asset,
    required this.isActivePage,
    required this.chromeVisible,
    required this.isLocked,
    required this.hasPrevious,
    required this.hasNext,
    required this.onToggleChrome,
    required this.onToggleLock,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenEditor,
  });

  @override
  State<_CinematicVideoPage> createState() => _CinematicVideoPageState();
}

class _CinematicVideoPageState extends State<_CinematicVideoPage>
    with WidgetsBindingObserver {
  static const MethodChannel _volumeChannel =
      MethodChannel('com.au7md.thalab_app/system_volume');

  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _failed = false;
  bool _isLandscape = false;
  bool _isZoomFill = false;
  double _playbackSpeed = 1.0;
  bool _isLooping = false;

  double _currentVolume = 0.5;
  bool _showVolumeHud = false;
  String _seekHudText = '';

  // استكمال التشغيل: موضع كل فيديو محفوظ بمفتاح خاص به
  SharedPreferences? _prefs;
  int _lastSavedMs = 0;
  bool _wasPlaying = false;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPrefs();
    _initVolume();
    _initVideo();
  }

  Future<void> _loadPrefs() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('video prefs: $e');
    }
  }

  String get _posKey => 'video_pos_${widget.asset.id}';

  Future<SharedPreferences?> _prefsOrLoad() async {
    var prefs = _prefs;
    if (prefs != null) return prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
    } catch (_) {
      return null;
    }
    return prefs;
  }

  /// يحفظ موضع التشغيل الحالي (أو يمسحه عند الوصول لآخر الفيديو).
  Future<void> _persistPosition({bool clear = false}) async {
    final c = _controller;
    if (c == null || !_isReady) return;
    final prefs = await _prefsOrLoad();
    if (prefs == null) return;
    try {
      if (clear) {
        await prefs.remove(_posKey);
        _lastSavedMs = 0;
        return;
      }
      final pos = c.value.position.inMilliseconds;
      final total = c.value.duration.inMilliseconds;
      if (pos <= 0) return;
      if (total > 0 && pos >= total - 1500) {
        await prefs.remove(_posKey);
        _lastSavedMs = 0;
        return;
      }
      await prefs.setInt(_posKey, pos);
      _lastSavedMs = pos;
    } catch (e) {
      debugPrint('video pos save: $e');
    }
  }

  /// يرجّع الفيديو للموضع اللي اتقفل عليه، ولو خلص أو كان في أوله مايعملش حاجة.
  Future<void> _restorePosition(VideoPlayerController c) async {
    if (_restored) return;
    _restored = true;
    final prefs = await _prefsOrLoad();
    if (prefs == null) return;
    final saved = prefs.getInt(_posKey) ?? 0;
    if (saved < 3000) return;
    final total = c.value.duration.inMilliseconds;
    if (total > 0 && saved >= total - 3000) {
      await prefs.remove(_posKey);
      return;
    }
    try {
      await c.seekTo(Duration(milliseconds: saved));
      _lastSavedMs = saved;
    } catch (e) {
      debugPrint('video pos restore: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _persistPosition();
    }
  }

  Future<void> _initVolume() async {
    try {
      final vol = await _volumeChannel.invokeMethod<double>('getVolume');
      if (mounted && vol != null) {
        setState(() => _currentVolume = vol.clamp(0.0, 1.0));
      }
    } catch (e) {
      debugPrint('media_viewer:596: $e');
    }
  }

  @override
  void didUpdateWidget(covariant _CinematicVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller != null && _isReady) {
      if (!widget.isActivePage && _controller!.value.isPlaying) {
        _controller!.pause();
      } else if (widget.isActivePage && !oldWidget.isActivePage) {
        _controller!.play();
      }
    }
  }

  Future<void> _initVideo() async {
    final file = await widget.asset.file;
    if (file == null || !mounted) return;

    final ctrl = VideoPlayerController.file(file);
    try {
      await ctrl.initialize();
    } catch (e) {
      debugPrint('video init: $e');
      await ctrl.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    ctrl.setLooping(_isLooping);
    await _restorePosition(ctrl);
    if (widget.isActivePage) {
      await ctrl.play();
    }
    ctrl.addListener(() {
      if (mounted) setState(() {});
      final v = ctrl.value;
      if (_wasPlaying && !v.isPlaying) _persistPosition();
      _wasPlaying = v.isPlaying;
      if (v.isPlaying &&
          (v.position.inMilliseconds - _lastSavedMs).abs() >= 3000) {
        _persistPosition();
      }
    });

    if (mounted) {
      setState(() {
        _controller = ctrl;
        _isReady = true;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _persistPosition();
    _controller?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _seekRelative(int seconds) {
    if (_controller == null || !_isReady) return;
    final current = _controller!.value.position;
    final total = _controller!.value.duration;
    final targetMs = (current.inMilliseconds + seconds * 1000)
        .clamp(0, total.inMilliseconds);
    _controller!.seekTo(Duration(milliseconds: targetMs));
    setState(() {
      _seekHudText = AppLocalizations.of(context)
          .galleryViewerSeekSeconds(seconds > 0 ? '+$seconds' : '$seconds');
    });
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekHudText = '');
    });
  }

  void _toggleOrientation() {
    setState(() => _isLandscape = !_isLandscape);
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (widget.isLocked) return;
    final screenH = MediaQuery.of(context).size.height;
    final delta = -details.delta.dy / (screenH * 0.55);
    final nextVol = (_currentVolume + delta).clamp(0.0, 1.0);
    setState(() {
      _currentVolume = nextVol;
      _showVolumeHud = true;
    });
    try {
      _volumeChannel.invokeMethod('setVolume', {'volume': nextVol});
    } catch (e) {
      debugPrint('media_viewer:685: $e');
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _showVolumeHud = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Center(
        child: Text(
            AppLocalizations.of(context).galleryViewerVideoPlayFailed,
            style: const TextStyle(color: Colors.white70)),
      );
    }
    if (!_isReady || _controller == null) {
      return Center(
        child: CircularProgressIndicator(color: ThalabTheme.foxOrange),
      );
    }

    final val = _controller!.value;
    final maxMs = val.duration.inMilliseconds.toDouble().clamp(1.0, double.infinity);
    final posMs = val.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!widget.isLocked) widget.onToggleChrome();
      },
      onDoubleTapDown: (details) {
        if (widget.isLocked) return;
        final w = MediaQuery.of(context).size.width;
        if (details.localPosition.dx < w * 0.45) {
          _seekRelative(-10);
        } else {
          _seekRelative(10);
        }
      },
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: FittedBox(
              fit: _isZoomFill ? BoxFit.cover : BoxFit.contain,
              child: SizedBox(
                width: val.size.width == 0 ? 1080 : val.size.width,
                height: val.size.height == 0 ? 1920 : val.size.height,
                child: VideoPlayer(_controller!),
              ),
            ),
          ),

          if (widget.chromeVisible && !widget.isLocked)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.45),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.78),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),

          if (_showVolumeHud)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _currentVolume == 0
                        ? Icons.volume_off_rounded
                        : _currentVolume < 0.5
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded,
                    color: ThalabTheme.foxOrange,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 110,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _currentVolume,
                        minHeight: 6,
                        backgroundColor: Colors.white24,
                        valueColor: AlwaysStoppedAnimation(ThalabTheme.foxOrange),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${(_currentVolume * 100).round()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

          if (_seekHudText.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                _seekHudText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

          if (widget.chromeVisible && !widget.isLocked)
            Positioned(
              left: 18,
              right: 18,
              bottom: 96 + MediaQuery.of(context).padding.bottom,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(_fmt(val.position),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2.5,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
                            activeTrackColor: ThalabTheme.foxOrange,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            value: posMs,
                            min: 0,
                            max: maxMs,
                            // قارئ الشاشة يسمع «1:23» لا رقم مللي ثانية.
                            semanticFormatterCallback: (v) =>
                                '${AppLocalizations.of(context).galleryViewerSeek} ${_fmt(Duration(milliseconds: v.toInt()))}',
                            onChanged: (v) => _controller!.seekTo(Duration(milliseconds: v.toInt())),
                          ),
                        ),
                      ),
                      Text(_fmt(val.duration),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 2),
                      IconButton(
                        tooltip: _isLandscape
                            ? AppLocalizations.of(context)
                                .galleryViewerPortraitView
                            : AppLocalizations.of(context)
                                .galleryViewerRotateScreen,
                        icon: Icon(
                          _isLandscape
                              ? Icons.stay_current_portrait_rounded
                              : Icons.screen_rotation_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        onPressed: _toggleOrientation,
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerPlaybackOptions,
                        icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 22),
                        onPressed: _showPlayerOptions,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerPrevious,
                        iconSize: 26,
                        color: widget.hasPrevious ? Colors.white : Colors.white30,
                        icon: const Icon(Icons.skip_previous_rounded),
                        onPressed: widget.hasPrevious ? widget.onPrevious : null,
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerRewind10,
                        iconSize: 30,
                        color: Colors.white,
                        icon: const Icon(Icons.replay_10_rounded),
                        onPressed: () => _seekRelative(-10),
                      ),
                      Semantics(
                        button: true,
                        label: val.isPlaying
                            ? AppLocalizations.of(context).galleryViewerPause
                            : AppLocalizations.of(context).galleryViewerPlay,
                        child: GestureDetector(
                          onTap: () => val.isPlaying
                              ? _controller!.pause()
                              : _controller!.play(),
                        child: Container(
                          width: 60,
                          height: 60,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              // gradientEnd لا secondary: يبقى onAccent
                              // فوق AA عند طرفي التدرّج معًا.
                              colors: [
                                ThalabTheme.foxOrange,
                                ThemeController.instance.accent.value
                                    .gradientEnd
                              ],
                            ),
                          ),
                          child: Icon(
                              val.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: ThalabTheme.onAccent,
                              size: 36,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerForward10,
                        iconSize: 30,
                        color: Colors.white,
                        icon: const Icon(Icons.forward_10_rounded),
                        onPressed: () => _seekRelative(10),
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).commonNext,
                        iconSize: 26,
                        color: widget.hasNext ? Colors.white : Colors.white30,
                        icon: const Icon(Icons.skip_next_rounded),
                        onPressed: widget.hasNext ? widget.onNext : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showPlayerOptions() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          // بالارتفاع الكامل المقيّد + تمرير: كل الخيارات تفضل متاحة في الوضع الأفقي
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.82,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.galleryViewerPlaybackOptions,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Text(l10n.galleryViewerPlaybackSpeed,
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 12.5)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final sp in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                      ChoiceChip(
                        label: Text('${sp}x',
                            style: TextStyle(
                                color: _playbackSpeed == sp ? ThalabTheme.onAccent : Colors.white70,
                                fontWeight: FontWeight.bold)),
                        selected: _playbackSpeed == sp,
                        selectedColor: ThalabTheme.foxOrange,
                        backgroundColor: const Color(0xFF2B2B2B),
                        showCheckmark: false,
                        onSelected: (_) {
                          setState(() => _playbackSpeed = sp);
                          _controller?.setPlaybackSpeed(sp);
                          setSheet(() {});
                        },
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: ThalabTheme.foxOrange,
                  title: Text(l10n.galleryViewerLoopVideo, style: const TextStyle(color: Colors.white)),
                  value: _isLooping,
                  onChanged: (v) {
                    setState(() => _isLooping = v);
                    _controller?.setLooping(v);
                    setSheet(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: ThalabTheme.foxOrange,
                  title: Text(l10n.galleryViewerFillScreen, style: const TextStyle(color: Colors.white)),
                  value: _isZoomFill,
                  onChanged: (v) {
                    setState(() => _isZoomFill = v);
                    setSheet(() {});
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.lock_outline_rounded, color: Colors.white70),
                  title: Text(l10n.galleryViewerTouchLock, style: const TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.onToggleLock();
                  },
                ),
              ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// إطار القص التفاعلي ذو الـ 8 مقابض
// =========================================================================
class _InteractiveCropFrame extends StatefulWidget {
  final Widget child;
  final Rect normalizedRect;
  final double? lockedAspectRatio;
  final ValueChanged<Rect> onRectChanged;

  const _InteractiveCropFrame({
    required this.child,
    required this.normalizedRect,
    required this.lockedAspectRatio,
    required this.onRectChanged,
  });

  @override
  State<_InteractiveCropFrame> createState() => _InteractiveCropFrameState();
}

class _InteractiveCropFrameState extends State<_InteractiveCropFrame> {
  static const double _minSpan = 0.14;

  void _updateEdge({
    double dLeft = 0,
    double dTop = 0,
    double dRight = 0,
    double dBottom = 0,
  }) {
    Rect r = widget.normalizedRect;
    double l = (r.left + dLeft).clamp(0.0, r.right - _minSpan);
    double t = (r.top + dTop).clamp(0.0, r.bottom - _minSpan);
    double ri = (r.right + dRight).clamp(l + _minSpan, 1.0);
    double b = (r.bottom + dBottom).clamp(t + _minSpan, 1.0);

    if (widget.lockedAspectRatio != null) {
      final target = widget.lockedAspectRatio!;
      double w = ri - l;
      double h = w / target;
      if (t + h > 1.0) {
        h = 1.0 - t;
        w = h * target;
      }
      if (l + w > 1.0) {
        w = 1.0 - l;
        h = w / target;
      }
      ri = (l + w).clamp(l + _minSpan, 1.0);
      b = (t + h).clamp(t + _minSpan, 1.0);
    }

    widget.onRectChanged(Rect.fromLTRB(l, t, ri, b));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final rect = Rect.fromLTRB(
          widget.normalizedRect.left * w,
          widget.normalizedRect.top * h,
          widget.normalizedRect.right * w,
          widget.normalizedRect.bottom * h,
        );

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: widget.child),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CropMaskPainter(cropRect: rect),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: GestureDetector(
                onPanUpdate: (d) {
                  final dx = d.delta.dx / w;
                  final dy = d.delta.dy / h;
                  final r = widget.normalizedRect;
                  final cw = r.width;
                  final ch = r.height;
                  final nl = (r.left + dx).clamp(0.0, 1.0 - cw);
                  final nt = (r.top + dy).clamp(0.0, 1.0 - ch);
                  widget.onRectChanged(Rect.fromLTWH(nl, nt, cw, ch));
                },
                child: Container(color: Colors.transparent),
              ),
            ),
            _buildHandle(rect.left, rect.top, (d) => _updateEdge(dLeft: d.dx / w, dTop: d.dy / h)),
            _buildHandle(rect.right, rect.top, (d) => _updateEdge(dRight: d.dx / w, dTop: d.dy / h)),
            _buildHandle(rect.left, rect.bottom, (d) => _updateEdge(dLeft: d.dx / w, dBottom: d.dy / h)),
            _buildHandle(rect.right, rect.bottom, (d) => _updateEdge(dRight: d.dx / w, dBottom: d.dy / h)),
            _buildHandle(rect.center.dx, rect.top, (d) => _updateEdge(dTop: d.dy / h)),
            _buildHandle(rect.center.dx, rect.bottom, (d) => _updateEdge(dBottom: d.dy / h)),
            _buildHandle(rect.left, rect.center.dy, (d) => _updateEdge(dLeft: d.dx / w)),
            _buildHandle(rect.right, rect.center.dy, (d) => _updateEdge(dRight: d.dx / w)),
          ],
        );
      },
    );
  }

  Widget _buildHandle(double x, double y, ValueChanged<Offset> onDrag) {
    return Positioned(
      left: x - 20,
      top: y - 20,
      width: 40,
      height: 40,
      child: GestureDetector(
        onPanUpdate: (details) => onDrag(details.delta),
        child: Center(
          child: Container(
            width: 15,
            height: 15,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: ThalabTheme.foxOrange, width: 2.5),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 4)],
            ),
          ),
        ),
      ),
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect cropRect;
  _CropMaskPainter({required this.cropRect});

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()..color = Colors.black.withValues(alpha: 0.58);
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addRect(cropRect);
    final mask = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(mask, dimPaint);

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRect(cropRect, borderPaint);

    final gridPaint = Paint()
      ..color = Colors.white38
      ..strokeWidth = 0.8;
    final thirdW = cropRect.width / 3;
    final thirdH = cropRect.height / 3;
    for (int i = 1; i <= 2; i++) {
      canvas.drawLine(
        Offset(cropRect.left + thirdW * i, cropRect.top),
        Offset(cropRect.left + thirdW * i, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, cropRect.top + thirdH * i),
        Offset(cropRect.right, cropRect.top + thirdH * i),
        gridPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect;
}

// =========================================================================
// استوديو تحرير الفيديو المتكامل
// =========================================================================
