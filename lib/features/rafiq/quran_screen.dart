import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import '../../core/haptics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/fox_mascot.dart';
import '../../core/khatma_plan.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';
import 'khatma_plan_screen.dart';
import 'verse_card.dart';
import 'verse_library.dart';
import 'verse_library_screen.dart';
import 'content/rafiq_content_data.dart';
import 'content/rafiq_content_screen.dart';
import 'package:just_audio/just_audio.dart';

part 'quran_reader.dart';

/// صور صفحات المصحف تُستضاف على GitHub Pages لمستودع thalab-legal.
/// حقوق الرسم لمجمع الملك فهد، ورخصة مساهمة quran.ws هي CC BY 4.0
/// (راجع mushaf/NOTICE.md في ذلك المستودع).
const String kMushafPagesBaseUrl =
    'https://au7md.github.io/thalab-legal/mushaf/v1.1.1';
const String kMushafPagesDirName = 'mushaf_pages_v2';

String _mushafPageUrl(int page) =>
    '$kMushafPagesBaseUrl/page_${page.toString().padLeft(3, '0')}.webp';

/// أرقام الآيات في الواجهة: مشرقية في العربية وغربية في الإنجليزية
/// (رقم الآية داخل نص المصحف نفسه يبقى مشرقيًا دائمًا).
String _verseDigits(BuildContext context, int verse) =>
    Localizations.localeOf(context).languageCode == 'ar'
        ? toArabicDigits(verse)
        : '$verse';

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _lastPage = 1;

  /// الورد اليومي من خطة الختمة (بالمدة أو بصفحات يومية).
  int _pagesPerDay = KhatmaPlan.pagesPerDayForDays(30);
  int _completedPagesCount = 0;
  bool _isKhatmahMode = false;
  Set<String> _bookmarkedPages = {};
  Set<String> _completedPagesSet = {};

  bool _isDownloadingOffline = false;
  int _downloadedOfflineCount = 0;

  /// المصحف محمّل بالكامل على الجهاز فعلاً (تم التحقق من الملفات لا من العلم فقط)
  bool _offlineReady = false;
  Set<String> _favSurahs = {};
  int _surahFilter = 0; // 0 الكل، 1 مكية، 2 مدنية، 3 المفضلة

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadProgress();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ألوان متجاوبة مع الثيم
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final savedBookmarks = prefs.getStringList('quran_bookmarks') ?? [];
    final savedCompleted = prefs.getStringList('quran_completed_pages') ?? [];
    final khatmahEntry = prefs.getBool('quran_is_khatmah_entry') ?? false;

    if (!mounted) return;
    setState(() {
      _lastPage = prefs.getInt('quran_last_page') ?? 1;
      _pagesPerDay = KhatmaPlanStore.load(prefs).pagesPerDay;
      _isKhatmahMode = khatmahEntry;
      _bookmarkedPages = savedBookmarks.toSet();
      _completedPagesSet = savedCompleted.toSet();
      _completedPagesCount = _completedPagesSet.length;
      _favSurahs =
          (prefs.getStringList('quran_fav_surahs') ?? <String>[]).toSet();
    });
    await prefs.setInt('khatmah_pages_read', _completedPagesCount);
    await _checkOfflineReady();
  }

  /// يتحقق من وجود صفحات المصحف الـ604 على الجهاز، ويصحّح العلم لو ناقص.
  Future<void> _checkOfflineReady() async {
    final flagged = (await SharedPreferences.getInstance()).getBool(
          'mushaf_offline_downloaded',
        ) ??
        false;
    if (!flagged) {
      if (mounted && _offlineReady) setState(() => _offlineReady = false);
      return;
    }
    var have = 0;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final quranDir = Directory('${dir.path}/$kMushafPagesDirName');
      for (int p = 1; p <= 604; p++) {
        final f = File('${quranDir.path}/page_$p.webp');
        if (await f.exists() && await f.length() > 4096) have++;
      }
    } catch (e) {
      debugPrint('offline check: $e');
    }
    final ready = have == 604;
    if (!ready) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('mushaf_offline_downloaded', false);
    }
    if (mounted && ready != _offlineReady) {
      setState(() => _offlineReady = ready);
    }
  }

  Future<void> _openPage(int pageNumber, {bool? khatmahOverride}) async {
    final safePage = pageNumber.clamp(1, 604);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_page', safePage);
    final bool effectiveKhatmah = khatmahOverride ?? _isKhatmahMode;
    await prefs.setBool('quran_is_khatmah_entry', effectiveKhatmah);
    setState(() {
      _lastPage = safePage;
      _isKhatmahMode = effectiveKhatmah;
    });

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuranPageReaderScreen(
          initialPage: safePage,
          isKhatmahMode: effectiveKhatmah,
          onDownloadAllRequested: _startOfflineDownloadAll,
        ),
      ),
    );
    _loadProgress();
  }

  Future<void> _startOfflineDownloadAll() async {
    if (_isDownloadingOffline) return;
    setState(() {
      _isDownloadingOffline = true;
      _downloadedOfflineCount = 0;
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final dir = await getApplicationDocumentsDirectory();
      final quranDir = Directory('${dir.path}/$kMushafPagesDirName');
      if (!await quranDir.exists()) {
        await quranDir.create(recursive: true);
      }

      var consecutiveFailures = 0;
      for (int p = 1; p <= 604; p++) {
        // يكمل التنزيل حتى لو المستخدم خرج من الشاشة (الإشعار بيقول "في الخلفية")،
        // والتحديث على الواجهة بيحصل بس لو الشاشة لسه موجودة.
        final file = File('${quranDir.path}/page_$p.webp');
        if (await file.exists() && await file.length() > 4096) {
          if (mounted) setState(() => _downloadedOfflineCount = p);
          continue;
        }
        final url = Uri.parse(_mushafPageUrl(p));
        var ok = false;
        for (int attempt = 0; attempt < 3 && !ok; attempt++) {
          try {
            final req =
                await client.getUrl(url).timeout(const Duration(seconds: 15));
            final res = await req.close().timeout(const Duration(seconds: 30));
            if (res.statusCode == 200) {
              // اكتب في ملف مؤقت ثم أعد التسمية حتى لا تبقى صفحة ناقصة.
              final tmp = File('${file.path}.part');
              final sink = tmp.openWrite();
              await sink.addStream(res);
              await sink.close();
              if (await tmp.length() > 1024) {
                await tmp.rename(file.path);
                ok = true;
              } else {
                await tmp.delete();
              }
            } else {
              await res.drain<void>();
            }
          } catch (e) {
            debugPrint('quran download page $p: $e');
          }
          if (!ok && attempt < 2) {
            await Future.delayed(const Duration(seconds: 1));
          }
        }
        if (ok) {
          consecutiveFailures = 0;
        } else {
          consecutiveFailures++;
          // لو الاتصال مقطوع، لا داعي لتجربة كل الصفحات.
          if (consecutiveFailures >= 5) break;
        }
        if (mounted) setState(() => _downloadedOfflineCount = p);
      }

      var missing = 0;
      for (int p = 1; p <= 604; p++) {
        final f = File('${quranDir.path}/page_$p.webp');
        if (!await f.exists() || await f.length() <= 4096) missing++;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('mushaf_offline_downloaded', missing == 0);
      if (missing == 0 && mounted) setState(() => _offlineReady = true);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      if (missing == 0) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.mushafDownloadComplete)),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Text(l10n.mushafDownloadPartial(missing)),
            action: SnackBarAction(
              label: l10n.commonRetry,
              onPressed: _startOfflineDownloadAll,
            ),
          ),
        );
      }
    } finally {
      client.close(force: true);
      if (mounted) {
        setState(() => _isDownloadingOffline = false);
      }
    }
  }

  /// ركن الورد/الختمة الكامل (حلّ محل ورقة الإعدادات السفلية القديمة).
  Future<void> _openKhatmaPlan() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => KhatmaPlanScreen(
          onOpenPage: (page) => _openPage(page, khatmahOverride: true),
        ),
      ),
    );
    _loadProgress();
  }

  void _openBookmarksSheet() {
    final l10n = AppLocalizations.of(context);
    final sorted = _bookmarkedPages.map(int.parse).toList()..sort();
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.mushafBookmarksTitle,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  l10n.mushafBookmarksEmpty,
                  style: TextStyle(color: thalabMuted(context)),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: sorted.map((p) {
                  final surahNum = quran.getPageData(p).first['surah'] as int;
                  return ActionChip(
                    avatar: Icon(
                      Icons.bookmark_rounded,
                      size: 16,
                      color: ThalabTheme.foxOrange,
                    ),
                    label: Text(
                      l10n.mushafBookmarkChip(
                        p,
                        quran.getSurahNameArabic(surahNum),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _openPage(p, khatmahOverride: false);
                    },
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lastPageSurah = quran.getPageData(_lastPage).first['surah'] as int;
    final lastSurahName = quran.getSurahNameArabic(lastPageSurah);
    final int pagesPerDay = _pagesPerDay;
    final double progress =
        (_completedPagesCount / 604).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      backgroundColor:
          _isDark ? const Color(0xFF100C1E) : const Color(0xFFFBF6EC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(_isKhatmahMode ? l10n.mushafKhatmaTitle : l10n.mushafTitle,
            style: TextStyle(
                color:
                    _isDark ? const Color(0xFFE3D7FA) : const Color(0xFF4B2A85),
                fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
              tooltip: l10n.mushafSearchFieldLabel,
              icon: const Icon(Icons.search_rounded, color: Color(0xFF6D4AC8)),
              onPressed: _openSearch),
          IconButton(
              tooltip: l10n.mushafJumpTitle,
              icon: const Icon(Icons.unfold_more_rounded,
                  color: Color(0xFFC9A24B)),
              onPressed: _openJumpDialog)
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: _buildShortcutsBar(),
          ),
          if (_isDownloadingOffline) _buildDownloadBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
            child: _buildContinueBar(
              surahName: lastSurahName,
              pagesPerDay: pagesPerDay,
              progress: progress,
              juz: _currentJuz(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
            child: _buildTabSwitcher(),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildSurahsList(), _buildJuzList()],
            ),
          ),
        ],
      ),
    );
  }

  void _openSearch() {
    showSearch(
      context: context,
      delegate: _QuranSmartSearchDelegate(
        l10n: AppLocalizations.of(context),
        onSelectPage: (page) => _openPage(page, khatmahOverride: false),
      ),
    );
  }

  void _openJumpDialog() {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) {
        void go() {
          final raw = ctrl.text.trim().replaceAllMapped(
                RegExp('[٠-٩]'),
                (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
              );
          final n = int.tryParse(raw);
          if (n == null) return;
          Navigator.pop(ctx);
          _openPage(n.clamp(1, 604), khatmahOverride: false);
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            l10n.mushafJumpTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              hintText: '1 – 604',
              filled: true,
              fillColor: _innerBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
            onSubmitted: (_) => go(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: ThalabTheme.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: go,
              child: Text(l10n.mushafJumpAction),
            ),
          ],
        );
      },
    );
  }

  Future<void> _toggleFavSurah(int surahNum) async {
    Haptics.selectionClick();
    final key = '$surahNum';
    setState(() {
      if (!_favSurahs.remove(key)) _favSurahs.add(key);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran_fav_surahs', _favSurahs.toList());
  }

  /// الجزء الذي تقع فيه الصفحة الحالية.
  int _currentJuz() {
    int juz = 1;
    for (int j = 1; j <= 30; j++) {
      final js = quran.getSurahAndVersesFromJuz(j);
      final first = js.keys.first;
      final page = quran.getPageNumber(first, js[first]!.first);
      if (page <= _lastPage) {
        juz = j;
      } else {
        break;
      }
    }
    return juz;
  }

  Widget _buildDownloadBanner() {
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: ThalabTheme.foxOrange,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.mushafDownloadingOffline(_downloadedOfflineCount),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// كل الاختصارات في شريط واحد أعلى الشاشة.
  Widget _buildShortcutsBar() {
    final l10n = AppLocalizations.of(context);
    final items = <_TopShortcut>[
      _TopShortcut(
        l10n.commonSearch,
        Icons.search_rounded,
        const Color(0xFF2563EB),
        _openSearch,
      ),
      _TopShortcut(
        l10n.mushafJumpAction,
        Icons.input_rounded,
        const Color(0xFF7C3AED),
        _openJumpDialog,
      ),
      _TopShortcut(
        l10n.mushafShortcutBookmarks,
        Icons.bookmark_rounded,
        const Color(0xFFBE123C),
        _openBookmarksSheet,
      ),
      _TopShortcut(
        l10n.mushafShortcutMyVerses,
        Icons.auto_stories_rounded,
        const Color(0xFF0F766E),
        () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VerseLibraryScreen(
              onOpenPage: (page) => _openPage(page, khatmahOverride: false),
            ),
          ),
        ),
      ),
      _TopShortcut(
        l10n.khatmaShortcut,
        Icons.flag_rounded,
        ThalabTheme.foxOrange,
        _openKhatmaPlan,
      ),
      // لو المصحف محمّل بالكامل، الاختصار يتحوّل لتأكيد جاهزية العمل بدون إنترنت
      if (_offlineReady)
        _TopShortcut(
          l10n.mushafDownloadedShortcut,
          Icons.offline_pin_rounded,
          const Color(0xFF0F766E),
          () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.mushafDownloadedFull)),
            );
          },
        )
      else
        _TopShortcut(
          l10n.mushafOfflineShortcut,
          Icons.download_for_offline_rounded,
          const Color(0xFF0F766E),
          _startOfflineDownloadAll,
        ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          for (final it in items)
            Expanded(
              child: PressableScale(
                onTap: it.onTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: it.color.withValues(alpha: 0.12),
                      ),
                      child: Icon(it.icon, color: it.color, size: 21),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      it.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// شريط المتابعة المصغّر: اسم السورة + تفاصيل في سطر + شريط تقدّم رفيع.
  Widget _buildContinueBar({
    required String surahName,
    required int pagesPerDay,
    required double progress,
    required int juz,
  }) {
    final l10n = AppLocalizations.of(context);
    final percent = (progress * 100).round();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration:
          ThalabMotion.effective(context, const Duration(milliseconds: 650)),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
              offset: Offset(0, 18 * (1 - v)), child: child)),
      child: GestureDetector(
        onTap: () => _openPage(_lastPage, khatmahOverride: _isKhatmahMode),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: const [
                Color(0xFF131E3A),
                Color(0xFF1D2B52),
                Color(0xFF3B2A6E)
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF3B2A6E).withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: const Color(0xFFC9A24B),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.mushafSurahTitle(surahName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.amiri(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          _isKhatmahMode
                              ? l10n.mushafContinueMetaKhatma(
                                  _lastPage,
                                  juz,
                                  pagesPerDay,
                                )
                              : l10n.mushafContinueMeta(
                                  _lastPage,
                                  juz,
                                  pagesPerDay,
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 3,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFC9A24B)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabSwitcher() {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: const Color(0xFF4B2A85),
          borderRadius: BorderRadius.circular(12),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: _textColor,
        labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        dividerColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        tabs: [
          Tab(height: 36, text: l10n.mushafSurahsLabel),
          Tab(height: 36, text: l10n.mushafJuzTab),
        ],
      ),
    );
  }

  Widget _listShell(Widget child) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 16, 16),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _borderColor),
        ),
        child: child,
      ),
    );
  }

  Widget _filterChip(String label, int index, int count, {IconData? icon}) {
    final selected = _surahFilter == index;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: GestureDetector(
        onTap: () => setState(() => _surahFilter = index),
        child: AnimatedContainer(
          duration: ThalabMotion.effective(
              context, const Duration(milliseconds: 200)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? ThalabTheme.foxOrange : _cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? ThalabTheme.foxOrange : _borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? Colors.white : const Color(0xFFF59E0B),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                '$label  $count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : _textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurahsList() {
    final l10n = AppLocalizations.of(context);
    final all = List<int>.generate(114, (i) => i + 1);
    final makkiCount =
        all.where((n) => quran.getPlaceOfRevelation(n) == 'Makkah').length;
    final filtered = all.where((n) {
      switch (_surahFilter) {
        case 1:
          return quran.getPlaceOfRevelation(n) == 'Makkah';
        case 2:
          return quran.getPlaceOfRevelation(n) != 'Makkah';
        case 3:
          return _favSurahs.contains('$n');
        default:
          return true;
      }
    }).toList();

    return Column(
      children: [
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _filterChip(l10n.commonAll, 0, 114),
              _filterChip(l10n.mushafMakki, 1, makkiCount),
              _filterChip(l10n.mushafMadani, 2, 114 - makkiCount),
              _filterChip(
                l10n.mushafFilterFavorites,
                3,
                _favSurahs.length,
                icon: Icons.star_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const FoxMascot(
                          size: 70,
                          mood: FoxMood.praying,
                          showBadge: false,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.mushafFavEmpty,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: _textColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.mushafFavEmptyHint,
                          style: TextStyle(
                            fontSize: 12,
                            color: thalabMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : _listShell(
                  ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, indent: 74, color: _borderColor),
                    itemBuilder: (context, index) {
                      final surahNum = filtered[index];
                      final nameAr = quran.getSurahNameArabic(surahNum);
                      final versesCount = quran.getVerseCount(surahNum);
                      final isMakki =
                          quran.getPlaceOfRevelation(surahNum) == 'Makkah';
                      final pages = quran.getSurahPages(surahNum);
                      final startPage = pages.first;
                      final accent = isMakki
                          ? ThalabTheme.foxOrange
                          : const Color(0xFF0F766E);

                      return _QuranRow(
                        number: '$surahNum',
                        title: l10n.mushafSurahTitle(nameAr),
                        amiriTitle: true,
                        meta: l10n.mushafSurahMeta(
                          isMakki ? l10n.mushafMakki : l10n.mushafMadani,
                          versesCount,
                        ),
                        trailing: l10n.mushafPageShort(startPage),
                        accent: accent,
                        current: pages.contains(_lastPage),
                        textColor: _textColor,
                        mutedColor: thalabMuted(context),
                        dotColor: accent,
                        isFav: _favSurahs.contains('$surahNum'),
                        onFav: () => _toggleFavSurah(surahNum),
                        onTap: () =>
                            _openPage(startPage, khatmahOverride: false),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildJuzList() {
    final l10n = AppLocalizations.of(context);
    final int juzNow = _currentJuz();
    return _listShell(
      ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: 30,
        separatorBuilder: (_, __) =>
            Divider(height: 1, indent: 74, color: _borderColor),
        itemBuilder: (context, index) {
          final juzNum = index + 1;
          final juzSurahs = quran.getSurahAndVersesFromJuz(juzNum);
          final firstSurah = juzSurahs.keys.first;
          final firstVerse = juzSurahs[firstSurah]!.first;
          final page = quran.getPageNumber(firstSurah, firstVerse);

          return _QuranRow(
            number: '$juzNum',
            title: l10n.mushafJuzTitle(juzNum),
            amiriTitle: false,
            meta: l10n.mushafJuzStartMeta(
              quran.getSurahNameArabic(firstSurah),
              firstVerse,
            ),
            trailing: l10n.mushafPageShort(page),
            accent: ThalabTheme.foxOrange,
            current: juzNum == juzNow,
            textColor: _textColor,
            mutedColor: thalabMuted(context),
            onTap: () => _openPage(page, khatmahOverride: false),
          );
        },
      ),
    );
  }
}

class _TopShortcut {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _TopShortcut(this.label, this.icon, this.color, this.onTap);
}

/// شارة نجمة ثمانية (طابع زخرفي إسلامي) تحمل رقم السورة أو الجزء.
class _StarBadgePainter extends CustomPainter {
  final Color color;
  final bool filled;
  const _StarBadgePainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1;
    final path = Path();
    for (int i = 0; i < 16; i++) {
      final ang = -math.pi / 2 + i * math.pi / 8;
      final rad = i.isEven ? r : r * 0.8;
      final p = Offset(c.dx + rad * math.cos(ang), c.dy + rad * math.sin(ang));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()..color = filled ? color : color.withValues(alpha: 0.12),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = color.withValues(alpha: filled ? 0.0 : 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant _StarBadgePainter old) =>
      old.color != color || old.filled != filled;
}

/// صف موحّد للسور والأجزاء ونتائج البحث.
class _QuranRow extends StatelessWidget {
  final String number;
  final String title;
  final bool amiriTitle;
  final String meta;
  final String trailing;
  final Color accent;
  final bool current;
  final Color textColor;
  final Color mutedColor;
  final VoidCallback onTap;
  final Color? dotColor;
  final bool isFav;
  final VoidCallback? onFav;

  const _QuranRow({
    required this.number,
    required this.title,
    required this.amiriTitle,
    required this.meta,
    required this.trailing,
    required this.accent,
    required this.current,
    required this.textColor,
    required this.mutedColor,
    required this.onTap,
    this.dotColor,
    this.isFav = false,
    this.onFav,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        color: current ? accent.withValues(alpha: 0.07) : Colors.transparent,
        padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 6, 9),
        child: Row(
          children: [
            SizedBox(
              width: 50,
              height: 50,
              child: CustomPaint(
                painter: _StarBadgePainter(color: accent, filled: current),
                child: Center(
                  child: Text(
                    number,
                    style: TextStyle(
                      color: current ? Colors.white : accent,
                      fontWeight: FontWeight.w900,
                      fontSize: number.length > 2 ? 11.5 : 13.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: amiriTitle
                              ? GoogleFonts.amiri(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                )
                              : TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                        ),
                      ),
                      if (current) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            l10n.mushafYouAreHere,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (dotColor != null) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: mutedColor),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              trailing,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: mutedColor,
              ),
            ),
            if (onFav != null)
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                tooltip: isFav ? l10n.mushafFavRemove : l10n.mushafFavAdd,
                icon: Icon(
                  isFav ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isFav ? const Color(0xFFF59E0B) : mutedColor,
                  size: 22,
                ),
                onPressed: onFav,
              )
            else
              const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// قارئ صفحات المصحف (مُصحح بالكامل للوضع الفاتح والليلي)
// =========================================================================
