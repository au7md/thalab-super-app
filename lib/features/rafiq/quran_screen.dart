import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../core/haptics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/fox_mascot.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'verse_card.dart';

/// صور صفحات المصحف تُستضاف على GitHub Pages لمستودع thalab-legal.
/// حقوق الرسم لمجمع الملك فهد، ورخصة مساهمة quran.ws هي CC BY 4.0
/// (راجع mushaf/NOTICE.md في ذلك المستودع).
const String kMushafPagesBaseUrl =
    'https://au7md.github.io/thalab-legal/mushaf/v1.1.1';
const String kMushafPagesDirName = 'mushaf_pages_v2';

String _mushafPageUrl(int page) =>
    '$kMushafPagesBaseUrl/page_${page.toString().padLeft(3, '0')}.webp';

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _lastPage = 1;
  int _khatmahGoalDays = 30;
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
  Color get _borderColor => _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor => _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final savedBookmarks = prefs.getStringList('quran_bookmarks') ?? [];
    final savedCompleted = prefs.getStringList('quran_completed_pages') ?? [];
    final khatmahEntry = prefs.getBool('quran_is_khatmah_entry') ?? false;

    if (!mounted) return;
    setState(() {
      _lastPage = prefs.getInt('quran_last_page') ?? 1;
      _khatmahGoalDays = prefs.getInt('khatmah_goal_days') ?? 30;
      _isKhatmahMode = khatmahEntry;
      _bookmarkedPages = savedBookmarks.toSet();
      _completedPagesSet = savedCompleted.toSet();
      _completedPagesCount = _completedPagesSet.length;
      _favSurahs = (prefs.getStringList('quran_fav_surahs') ?? <String>[]).toSet();
    });
    await prefs.setInt('khatmah_pages_read', _completedPagesCount);
    await _checkOfflineReady();
  }

  /// يتحقق من وجود صفحات المصحف الـ604 على الجهاز، ويصحّح العلم لو ناقص.
  Future<void> _checkOfflineReady() async {
    final flagged = (await SharedPreferences.getInstance())
            .getBool('mushaf_offline_downloaded') ??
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
    if (mounted && ready != _offlineReady) setState(() => _offlineReady = ready);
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

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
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
            final req = await client.getUrl(url).timeout(const Duration(seconds: 15));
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
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      if (missing == 0) {
        messenger.showSnackBar(
          const SnackBar(content: Text('تم تنزيل المصحف كاملًا (604 صفحة) وسيعمل الآن بدون إنترنت.')),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Text('تعذّر تنزيل $missing صفحة. تأكد من اتصالك بالإنترنت ثم أعد المحاولة، وما تم تنزيله يبقى محفوظًا.'),
            action: SnackBarAction(label: 'إعادة المحاولة', onPressed: _startOfflineDownloadAll),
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

  /// أول صفحة لم تُقرأ بعد (بدل افتراض أن المقروء متصل من البداية).
  int _nextUnreadPage() {
    for (var p = 1; p <= 604; p++) {
      if (!_completedPagesSet.contains(p.toString())) return p;
    }
    return 604;
  }

  Widget _wirdStatTile(BuildContext context, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: _innerBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: ThalabTheme.foxOrange,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmResetKhatmah(void Function(void Function()) setSheetState) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تصفير الختمة؟'),
        content: const Text('ستُمسح علامات الإتمام لكل الصفحات، ولا يمكن التراجع عن ذلك.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Haptics.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran_completed_pages', []);
    await prefs.setInt('khatmah_pages_read', 0);
    if (!mounted) return;
    setState(() {
      _completedPagesSet.clear();
      _completedPagesCount = 0;
    });
    setSheetState(() {});
  }

  void _openWirdSettingsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final int done = _completedPagesCount;
          final int remaining = (604 - done).clamp(0, 604);
          final int pagesPerDay = (604 / _khatmahGoalDays).ceil();
          final int daysLeft = remaining == 0 ? 0 : (remaining / pagesPerDay).ceil();
          final double pct = (done / 604).clamp(0.0, 1.0).toDouble();
          final bool finished = remaining == 0;

          final int startPage = _nextUnreadPage();
          final int endPage = (startPage + pagesPerDay - 1).clamp(1, 604);
          final startData = quran.getPageData(startPage).first;
          final endData = quran.getPageData(endPage).last;

          return Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 30),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _borderColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      FoxMascot(
                        size: 40,
                        mood: finished ? FoxMood.happy : FoxMood.praying,
                        showBadge: false,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'ختمتك للقرآن',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: _textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: SizedBox(
                      width: 120,
                      height: 120,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: pct),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => SizedBox.expand(
                              child: CircularProgressIndicator(
                                value: v,
                                strokeWidth: 9,
                                backgroundColor: _borderColor,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    ThalabTheme.foxOrange),
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${(pct * 100).round()}%',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: _textColor,
                                ),
                              ),
                              Text(
                                finished ? 'ختمة مكتملة' : 'من الختمة',
                                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _wirdStatTile(context, 'صفحة منجزة', '$done'),
                      const SizedBox(width: 8),
                      _wirdStatTile(context, 'صفحة متبقية', '$remaining'),
                      const SizedBox(width: 8),
                      _wirdStatTile(context, 'يوم متبقٍ', '$daysLeft'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'المدة المستهدفة',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: _textColor),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [7, 15, 30, 60].map((days) {
                      final selected = _khatmahGoalDays == days;
                      return ChoiceChip(
                        label: Text(
                          '$days يوم',
                          style: TextStyle(
                            color: selected ? Colors.white : _textColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        selected: selected,
                        selectedColor: ThalabTheme.foxOrange,
                        backgroundColor: _innerBg,
                        side: BorderSide(color: _borderColor),
                        onSelected: (_) async {
                          Haptics.selectionClick();
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setInt('khatmah_goal_days', days);
                          setState(() => _khatmahGoalDays = days);
                          setSheetState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  if (!finished)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            ThalabTheme.foxOrange.withOpacity(0.16),
                            _innerBg,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('ورد اليوم ($pagesPerDay ص)',
                                    style: TextStyle(fontSize: 11, color: thalabMuted(context))),
                                Text(
                                  '${quran.getSurahNameArabic(startData['surah'])} : ${startData['start']}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 13.5, color: _textColor),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_back_rounded, color: ThalabTheme.foxOrange),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('إلى (ص $endPage)',
                                    style: TextStyle(fontSize: 11, color: thalabMuted(context))),
                                Text(
                                  '${quran.getSurahNameArabic(endData['surah'])} : ${endData['end']}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 13.5, color: _textColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ThalabTheme.foxOrange,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 50),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          ),
                          onPressed: finished
                              ? null
                              : () {
                                  Navigator.pop(ctx);
                                  _openPage(startPage, khatmahOverride: true);
                                },
                          icon: Icon(finished ? Icons.emoji_events_rounded : Icons.play_arrow_rounded),
                          label: Text(
                            finished ? 'ختمت القرآن، بارك الله فيك' : 'ابدأ ورد اليوم (ص $startPage)',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        onPressed: done == 0 ? null : () => _confirmResetKhatmah(setSheetState),
                        child: const Text('تصفير'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openBookmarksSheet() {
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
            Text('العلامات المرجعية المحفوظة',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _textColor)),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('لا توجد علامات مرجعية محفوظة بعد',
                    style: TextStyle(color: thalabMuted(context))),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: sorted.map((p) {
                  final surahNum = quran.getPageData(p).first['surah'] as int;
                  return ActionChip(
                    avatar: Icon(Icons.bookmark_rounded, size: 16, color: ThalabTheme.foxOrange),
                    label: Text('ص $p (${quran.getSurahNameArabic(surahNum)})'),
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
    final lastPageSurah = quran.getPageData(_lastPage).first['surah'] as int;
    final lastSurahName = quran.getSurahNameArabic(lastPageSurah);
    final int pagesPerDay = (604 / _khatmahGoalDays).ceil();
    final double progress = (_completedPagesCount / 604).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(_isKhatmahMode ? 'الختمة' : 'المصحف'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: _buildShortcutsBar(),
          ),
          if (_isDownloadingOffline) _buildDownloadBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _buildContinueBar(
              surahName: lastSurahName,
              pagesPerDay: pagesPerDay,
              progress: progress,
              juz: _currentJuz(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: _buildTabSwitcher(),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildSurahsList(),
                _buildJuzList(),
              ],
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
        onSelectPage: (page) => _openPage(page, khatmahOverride: false),
      ),
    );
  }

  void _openJumpDialog() {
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('الانتقال إلى صفحة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: go,
              child: const Text('انتقال'),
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
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: ThalabTheme.foxOrange.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: ThalabTheme.foxOrange),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'جاري التنزيل للقراءة بدون إنترنت: $_downloadedOfflineCount / 604',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _textColor),
            ),
          ),
        ],
      ),
    );
  }

  /// كل الاختصارات في شريط واحد أعلى الشاشة.
  Widget _buildShortcutsBar() {
    final items = <_TopShortcut>[
      _TopShortcut('بحث', Icons.search_rounded, const Color(0xFF2563EB), _openSearch),
      _TopShortcut('انتقال', Icons.input_rounded, const Color(0xFF7C3AED), _openJumpDialog),
      _TopShortcut('العلامات', Icons.bookmark_rounded, const Color(0xFFBE123C), _openBookmarksSheet),
      _TopShortcut('الورد', Icons.flag_rounded, ThalabTheme.foxOrange, _openWirdSettingsSheet),
      // لو المصحف محمّل بالكامل، الاختصار يتحوّل لتأكيد جاهزية العمل بدون إنترنت
      if (_offlineReady)
        _TopShortcut('المصحف محمّل', Icons.offline_pin_rounded,
            const Color(0xFF0F766E), () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('المصحف كامل (604 صفحة) محفوظ على جهازك ويعمل بدون إنترنت ✓')),
          );
        })
      else
        _TopShortcut('بدون نت', Icons.download_for_offline_rounded,
            const Color(0xFF0F766E), _startOfflineDownloadAll),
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
                        color: it.color.withOpacity(0.12),
                      ),
                      child: Icon(it.icon, color: it.color, size: 21),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      it.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _textColor),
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
    final percent = (progress * 100).round();
    return GestureDetector(
      onTap: () => _openPage(_lastPage, khatmahOverride: _isKhatmahMode),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: ThalabTheme.foxOrange.withOpacity(0.2),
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
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(Icons.play_arrow_rounded, color: ThalabTheme.foxOrange, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'سورة $surahName',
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
                        '${_isKhatmahMode ? 'الختمة • ' : ''}ص $_lastPage • الجزء $juz • ورد اليوم $pagesPerDay ص',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: Colors.white.withOpacity(0.25),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabSwitcher() {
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
          color: ThalabTheme.foxOrange,
          borderRadius: BorderRadius.circular(12),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: _textColor,
        labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        dividerColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        tabs: const [
          Tab(height: 36, text: 'السور'),
          Tab(height: 36, text: 'الأجزاء'),
        ],
      ),
    );
  }

  Widget _listShell(Widget child) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? ThalabTheme.foxOrange : _cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? ThalabTheme.foxOrange : _borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: selected ? Colors.white : const Color(0xFFF59E0B)),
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
    final all = List<int>.generate(114, (i) => i + 1);
    final makkiCount = all.where((n) => quran.getPlaceOfRevelation(n) == 'Makkah').length;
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
              _filterChip('الكل', 0, 114),
              _filterChip('مكية', 1, makkiCount),
              _filterChip('مدنية', 2, 114 - makkiCount),
              _filterChip('المفضلة', 3, _favSurahs.length, icon: Icons.star_rounded),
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
                        const FoxMascot(size: 70, mood: FoxMood.praying, showBadge: false),
                        const SizedBox(height: 10),
                        Text(
                          'لا توجد سور مفضلة بعد',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textColor),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اضغط النجمة بجانب أي سورة لإضافتها هنا',
                          style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                        ),
                      ],
                    ),
                  ),
                )
              : _listShell(
                  ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => Divider(height: 1, indent: 74, color: _borderColor),
                    itemBuilder: (context, index) {
                      final surahNum = filtered[index];
                      final nameAr = quran.getSurahNameArabic(surahNum);
                      final versesCount = quran.getVerseCount(surahNum);
                      final isMakki = quran.getPlaceOfRevelation(surahNum) == 'Makkah';
                      final pages = quran.getSurahPages(surahNum);
                      final startPage = pages.first;
                      final accent = isMakki ? ThalabTheme.foxOrange : const Color(0xFF0F766E);

                      return _QuranRow(
                        number: '$surahNum',
                        title: 'سورة $nameAr',
                        amiriTitle: true,
                        meta: '${isMakki ? 'مكية' : 'مدنية'} • $versesCount آية',
                        trailing: 'ص $startPage',
                        accent: accent,
                        current: pages.contains(_lastPage),
                        textColor: _textColor,
                        mutedColor: thalabMuted(context),
                        dotColor: accent,
                        isFav: _favSurahs.contains('$surahNum'),
                        onFav: () => _toggleFavSurah(surahNum),
                        onTap: () => _openPage(startPage, khatmahOverride: false),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildJuzList() {
    final int juzNow = _currentJuz();
    return _listShell(
      ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: 30,
        separatorBuilder: (_, __) => Divider(height: 1, indent: 74, color: _borderColor),
        itemBuilder: (context, index) {
          final juzNum = index + 1;
          final juzSurahs = quran.getSurahAndVersesFromJuz(juzNum);
          final firstSurah = juzSurahs.keys.first;
          final firstVerse = juzSurahs[firstSurah]!.first;
          final page = quran.getPageNumber(firstSurah, firstVerse);

          return _QuranRow(
            number: '$juzNum',
            title: 'الجزء $juzNum',
            amiriTitle: false,
            meta: 'يبدأ من سورة ${quran.getSurahNameArabic(firstSurah)} • آية $firstVerse',
            trailing: 'ص $page',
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
    canvas.drawPath(path, Paint()..color = filled ? color : color.withOpacity(0.12));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = color.withOpacity(filled ? 0.0 : 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant _StarBadgePainter old) => old.color != color || old.filled != filled;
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
    return InkWell(
      onTap: onTap,
      child: Container(
        color: current ? accent.withOpacity(0.07) : Colors.transparent,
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
                              ? GoogleFonts.amiri(fontSize: 20, fontWeight: FontWeight.bold, color: textColor)
                              : TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: textColor),
                        ),
                      ),
                      if (current) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Text(
                            'أنت هنا',
                            style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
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
                          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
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
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedColor),
            ),
            if (onFav != null)
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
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
class QuranPageReaderScreen extends StatefulWidget {
  final int initialPage;
  final bool isKhatmahMode;
  final VoidCallback onDownloadAllRequested;

  const QuranPageReaderScreen({
    super.key,
    required this.initialPage,
    this.isKhatmahMode = false,
    required this.onDownloadAllRequested,
  });

  @override
  State<QuranPageReaderScreen> createState() => _QuranPageReaderScreenState();
}

class _QuranPageReaderScreenState extends State<QuranPageReaderScreen> {
  late PageController _pageController;
  late int _currentPage;
  late bool _isKhatmahMode;
  bool _isImageMushaf = true;
  double _fontSize = 23.0;
  /// مظهر صفحة المصحف: auto يتبع مظهر التطبيق، أو light / dark يدوياً.
  String _readerTheme = 'auto';
  bool get _isNight =>
      _readerTheme == 'dark' ||
      (_readerTheme == 'auto' &&
          Theme.of(context).brightness == Brightness.dark);
  Color get _accent => Theme.of(context).colorScheme.primary;
  bool _isChromeVisible = true;
  Set<String> _bookmarks = {};
  Set<String> _completedPages = {};
  String _docsPath = '';
  /// المصحف محمّل بالكامل: نُخفي زر التنزيل من الإعدادات
  bool _offlineReady = false;
  int _imgRetry = 0;


  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _isKhatmahMode = widget.isKhatmahMode;
    _pageController = PageController(initialPage: _currentPage - 1);
    _initReaderPrefs();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _initReaderPrefs() async {
    final dir = await getApplicationDocumentsDirectory();
    final prefs = await SharedPreferences.getInstance();
    final askedOffline = prefs.getBool('mushaf_asked_offline_download') ?? false;
    final alreadyDownloaded = prefs.getBool('mushaf_offline_downloaded') ?? false;

    if (!mounted) return;
    setState(() {
      _docsPath = dir.path;
      _isImageMushaf = prefs.getBool('quran_is_image_mode') ?? true;
      _fontSize = prefs.getDouble('quran_font_size') ?? 23.0;
      _readerTheme = prefs.getString('quran_reader_theme') ??
          ((prefs.getBool('quran_night_paper') ?? false) ? 'dark' : 'auto');
      _isKhatmahMode = widget.isKhatmahMode;
      _offlineReady = alreadyDownloaded;
      _bookmarks = (prefs.getStringList('quran_bookmarks') ?? []).toSet();
      _completedPages = (prefs.getStringList('quran_completed_pages') ?? []).toSet();
    });

    // بعد تحديث مصدر الصور: احذف مجلد PNG القديم (كان من Quran.com) مرة واحدة.
    if (!(prefs.getBool('mushaf_legacy_png_cleared') ?? false)) {
      final legacy = Directory('${dir.path}/mushaf_pages');
      try {
        if (await legacy.exists()) {
          await legacy.delete(recursive: true);
        }
      } catch (e) {
        debugPrint('mushaf legacy cleanup: $e');
      }
      await prefs.setBool('mushaf_legacy_png_cleared', true);
      await prefs.setBool('mushaf_offline_downloaded', false);
    }

    if (!askedOffline && !alreadyDownloaded && mounted) {
      await prefs.setBool('mushaf_asked_offline_download', true);
      _showOfflineDownloadDialog();
    }
  }

  void _showOfflineDownloadDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(Icons.download_for_offline_rounded, color: _accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'تنزيل المصحف المصور أوفلاين',
                style: TextStyle(
                  fontSize: 17,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? ThalabTheme.darkTextPrimary
                      : ThalabTheme.darkSlate,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'هل ترغب في تنزيل صفحات المصحف الشريف المصور (604 صفحة) على جهازك الآن لتتمكن من القراءة في أي وقت بدون إنترنت؟',
          style: TextStyle(
            height: 1.5,
            fontSize: 13.5,
            color: Theme.of(context).brightness == Brightness.dark
                ? ThalabTheme.darkTextPrimary
                : ThalabTheme.darkSlate,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لاحقاً (قراءة بالإنترنت)',
                style: TextStyle(color: thalabMuted(context))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              widget.onDownloadAllRequested();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('بدأ تنزيل صفحات المصحف في الخلفية بنجاح')),
              );
            },
            child: const Text('تنزيل الآن'),
          ),
        ],
      ),
    );
  }

  Future<void> _savePageVisit(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_page', page);
  }

  Future<void> _toggleBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    setState(() {
      if (_bookmarks.contains(key)) {
        _bookmarks.remove(key);
      } else {
        _bookmarks.add(key);
      }
    });
    await prefs.setStringList('quran_bookmarks', _bookmarks.toList());
  }

  /// إتمام الصفحة في الختمة: يسجّلها، ثم ينتقل تلقائياً للصفحة التالية.
  Future<void> _markPageAndAdvance() async {
    Haptics.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    if (!_completedPages.contains(key)) {
      setState(() => _completedPages.add(key));
      await prefs.setStringList('quran_completed_pages', _completedPages.toList());
      await prefs.setInt('khatmah_pages_read', _completedPages.length);
    }
    if (_currentPage < 604 && _pageController.hasClients) {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// إلغاء الإتمام لهذه الصفحة (ضغطة مطولة فقط حتى لا يحصل بالخطأ).
  Future<void> _unmarkCurrentPage() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    if (!_completedPages.contains(key)) return;
    Haptics.lightImpact();
    setState(() => _completedPages.remove(key));
    await prefs.setStringList('quran_completed_pages', _completedPages.toList());
    await prefs.setInt('khatmah_pages_read', _completedPages.length);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أُلغي إتمام هذه الصفحة')),
      );
    }
  }

  void _openJumpToPageDialog() {
    final pageCtrl = TextEditingController(text: '$_currentPage');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('الانتقال السريع لصفحة',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
            )),
        content: TextField(
          controller: pageCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: 'أدخل رقم الصفحة (1 - 604)',
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('إلغاء', style: TextStyle(color: thalabMuted(context))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              final target = int.tryParse(pageCtrl.text.trim());
              if (target != null && target >= 1 && target <= 604) {
                Navigator.pop(ctx);
                _pageController.jumpToPage(target - 1);
              }
            },
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
  }

  /// ورقة واحدة: معاينة البطاقة + التخصيص + النسخ + المشاركة (بدل خطوتين منفصلتين).
  void _showVerseActionsSheet(int surahNum, int verseNum, String verseText) {
    Haptics.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VerseShareSheet(
        surahNum: surahNum,
        surahName: quran.getSurahNameArabic(surahNum),
        verseNum: verseNum,
        verseText: verseText,
      ),
    );
  }

  void _openDisplaySettings() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('إعدادات عرض المصحف',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textColor)),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: _accent,
                    selectedForegroundColor: Colors.white,
                  ),
                  segments: const [
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('المصور', style: TextStyle(fontWeight: FontWeight.bold)),
                      icon: Icon(Icons.image_outlined),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('العثماني', style: TextStyle(fontWeight: FontWeight.bold)),
                      icon: Icon(Icons.text_fields_rounded),
                    ),
                  ],
                  selected: {_isImageMushaf},
                  onSelectionChanged: (sel) async {
                    final v = sel.first;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('quran_is_image_mode', v);
                    setState(() => _isImageMushaf = v);
                    setModalState(() {});
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isImageMushaf
                    ? 'المصور: صفحات المصحف كما هي في المصحف المطبوع.'
                    : 'العثماني: نص قابل للتحديد والنسخ، ويمكن تكبير حجمه.',
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
              ),
              const SizedBox(height: 14),
              if (!_isImageMushaf) ...[
                Text('حجم الخط العثماني: ${_fontSize.toInt()}',
                    style: TextStyle(fontWeight: FontWeight.bold, color: textColor)),
                Slider(
                  value: _fontSize,
                  min: 18,
                  max: 34,
                  activeColor: _accent,
                  onChanged: (val) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setDouble('quran_font_size', val);
                    setState(() => _fontSize = val);
                    setModalState(() {});
                  },
                ),
              ],
              Text('مظهر الصفحة',
                  style: TextStyle(fontWeight: FontWeight.bold, color: textColor)),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: _accent,
                    selectedForegroundColor: Colors.white,
                  ),
                  segments: const [
                    ButtonSegment<String>(
                      value: 'auto',
                      label: Text('تلقائي'),
                      icon: Icon(Icons.brightness_auto_rounded),
                    ),
                    ButtonSegment<String>(
                      value: 'light',
                      label: Text('فاتح'),
                      icon: Icon(Icons.light_mode_rounded),
                    ),
                    ButtonSegment<String>(
                      value: 'dark',
                      label: Text('ليلي'),
                      icon: Icon(Icons.dark_mode_rounded),
                    ),
                  ],
                  selected: {_readerTheme},
                  onSelectionChanged: (sel) async {
                    final v = sel.first;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('quran_reader_theme', v);
                    setState(() => _readerTheme = v);
                    setModalState(() {});
                  },
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'التلقائي يتبع مظهر التطبيق (فاتح أو ليلي).',
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
              ),
              if (!_offlineReady) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onDownloadAllRequested();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('بدأ تنزيل صفحات المصحف المصور للعمل أوفلاين')),
                    );
                  },
                  icon: Icon(Icons.download_for_offline_rounded, color: _accent),
                  label: const Text('تنزيل كل الصفحات (604) للقراءة بدون إنترنت'),
                ),
              ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final juzNumber = quran.getJuzNumber(firstSurah, firstVerse);
    final isBookmarked = _bookmarks.contains(_currentPage.toString());
    final isCompleted = _completedPages.contains(_currentPage.toString());

    final Color paperBg =
        _isNight ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
    final Color appBarTextColor =
        _isNight ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

    return Scaffold(
      backgroundColor: paperBg,
      appBar: _isChromeVisible
          ? AppBar(
              backgroundColor: paperBg,
              elevation: 0,
              title: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openJumpToPageDialog,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'سورة ${quran.getSurahNameArabic(firstSurah)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: appBarTextColor,
                    ),
                  ),
                  Text(
                    'الجزء $juzNumber  •  صفحة \u2066$_currentPage / 604\u2069',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: appBarTextColor.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0,
                    end: (_completedPages.length / 604).clamp(0.0, 1.0).toDouble(),
                  ),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 3,
                    backgroundColor: _accent.withOpacity(0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(_accent),
                  ),
                ),
              ),
              iconTheme: IconThemeData(color: appBarTextColor),
              actions: [
                IconButton(
                  tooltip: 'حفظ علامة مرجعية',
                  icon: Icon(
                    isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: _accent,
                  ),
                  onPressed: _toggleBookmark,
                ),
                IconButton(
                  tooltip: 'مشاركة الصفحة',
                  icon: Icon(Icons.share_rounded, color: _accent),
                  onPressed: () {
                    Share.share(
                      'أقرأ الآن سورة ${quran.getSurahNameArabic(firstSurah)} - صفحة $_currentPage من تطبيق الثعلب.',
                    );
                  },
                ),
                IconButton(
                  tooltip: 'إعدادات العرض (مصور / نصي)',
                  icon: Icon(Icons.tune_rounded, color: _accent),
                  onPressed: _openDisplaySettings,
                ),
              ],
            )
          : null,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onDoubleTap: () => setState(() => _isChromeVisible = !_isChromeVisible),
        child: PageView.builder(
          controller: _pageController,
          itemCount: 604,
          onPageChanged: (index) {
            final newPage = index + 1;
            setState(() => _currentPage = newPage);
            _savePageVisit(newPage);
          },
          itemBuilder: (context, index) {
            final pageNum = index + 1;
            return _isImageMushaf
                ? _buildImageMushafPage(pageNum)
                : _buildUthmaniTextPage(pageNum);
          },
        ),
      ),
      bottomNavigationBar: _isChromeVisible
          ? Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: _isNight ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _accent.withOpacity(0.18)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment:
                    _isKhatmahMode ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _openJumpToPageDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: _isNight
                            ? ThalabTheme.darkBackground
                            : ThalabTheme.creamBackground,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _isNight
                              ? ThalabTheme.darkBorder
                              : ThalabTheme.softBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'صفحة \u2066$_currentPage / 604\u2069',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: appBarTextColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.unfold_more_rounded,
                              size: 16, color: _accent),
                        ],
                      ),
                    ),
                  ),
                  if (_isKhatmahMode) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isCompleted ? const Color(0xFF1B8A5A) : _accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        onPressed: _markPageAndAdvance,
                        onLongPress: _unmarkCurrentPage,
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Icon(
                            isCompleted ? Icons.check_circle_rounded : Icons.task_alt_rounded,
                            key: ValueKey('icon_$isCompleted'),
                            size: 20,
                          ),
                        ),
                        label: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            isCompleted ? 'تمت قراءة الصفحة ✓' : 'إتمام الصفحة في الختمة',
                            key: ValueKey('label_$isCompleted'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            )
          : null,
    );
  }

  Widget _buildImageMushafPage(int pageNum) {
    final imageUrl = _mushafPageUrl(pageNum);
    final localFile = _docsPath.isNotEmpty
        ? File('$_docsPath/$kMushafPagesDirName/page_$pageNum.webp')
        : null;
    final hasLocalFile = localFile != null && localFile.existsSync();

    Widget imageWidget;
    if (hasLocalFile) {
      imageWidget = Image.file(localFile, fit: BoxFit.contain);
    } else {
      imageWidget = Image.network(
        imageUrl,
        key: ValueKey('mushaf-$pageNum-$_imgRetry'),
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Center(
            child: CircularProgressIndicator(color: _accent),
          );
        },
        errorBuilder: (_, __, ___) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.wifi_off_rounded, size: 46, color: _accent),
                const SizedBox(height: 12),
                Text(
                  'تعذر تحميل صورة الصفحة لعدم توفر اتصال بالإنترنت.\nيمكنك التبديل الفوري إلى النص العثماني (أميري) أو تنزيل الصفحات عند توفر الشبكة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, height: 1.6, color: thalabMuted(context)),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => setState(() => _imgRetry++),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('إعادة المحاولة'),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => setState(() => _isImageMushaf = false),
                  icon: const Icon(Icons.text_fields_rounded),
                  label: const Text('التحويل للنص العثماني الآن'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // الصفحة المصوّرة بيضاء في الأصل: نلوّنها بألوان التطبيق في الوضعين.
    // فاتح: ضرب بلون خلفية التطبيق (الأبيض يصير كريمي). ليلي: خريطة لونية
    // تحوّل الورق الأبيض إلى خلفية التطبيق الداكنة والحبر إلى لون النص الفاتح.
    if (_isNight) {
      const bg = ThalabTheme.darkBackground;
      const fg = ThalabTheme.darkTextPrimary;
      double k(int bgC, int fgC) => (bgC - fgC) / 255.0;
      imageWidget = ColorFiltered(
        colorFilter: ColorFilter.matrix(<double>[
          k(bg.red, fg.red), 0, 0, 0, fg.red.toDouble(),
          0, k(bg.green, fg.green), 0, 0, fg.green.toDouble(),
          0, 0, k(bg.blue, fg.blue), 0, fg.blue.toDouble(),
          0, 0, 0, 1, 0,
        ]),
        child: imageWidget,
      );
    } else {
      const paper = ThalabTheme.creamBackground;
      imageWidget = ColorFiltered(
        colorFilter: ColorFilter.matrix(<double>[
          paper.red / 255.0, 0, 0, 0, 0,
          0, paper.green / 255.0, 0, 0, 0,
          0, 0, paper.blue / 255.0, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: imageWidget,
      );
    }

    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 3.0,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: _isNight ? ThalabTheme.darkBackground : ThalabTheme.creamBackground,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _accent.withOpacity(_isNight ? 0.35 : 0.35),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_isNight ? 0.25 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Center(child: imageWidget),
        ),
      ),
    );
  }

  Widget _buildUthmaniTextPage(int pageNum) {
    final segments = quran.getPageData(pageNum);
    // ليلي: أبيض صريح لأن الحركات الرفيعة تختفي مع الرمادي الفاتح
    final textColor = _isNight ? Colors.white : ThalabTheme.darkSlate;
    final frameBg = _isNight ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: frameBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _accent.withOpacity(0.45),
            width: 1.6,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: segments.map((seg) {
            final int surahNum = seg['surah'] as int;
            final int startVerse = seg['start'] as int;
            final int endVerse = seg['end'] as int;

            final List<InlineSpan> verseSpans = [];
            for (int v = startVerse; v <= endVerse; v++) {
              final verseText = quran.getVerse(surahNum, v, verseEndSymbol: false);
              verseSpans.add(
                TextSpan(
                  text: '$verseText ',
                  style: GoogleFonts.amiriQuran(
                    fontSize: _fontSize,
                    height: 2.25,
                    color: textColor,
                  ),
                ),
              );
              verseSpans.add(
                TextSpan(
                  text: ' ﴿${_toArabicDigits(v)}﴾ ',
                  style: GoogleFonts.amiri(
                    fontSize: _fontSize * 0.85,
                    fontWeight: FontWeight.bold,
                    color: _accent,
                  ),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (startVerse == 1) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10, top: 4),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _accent.withOpacity(0.16),
                          ThalabTheme.foxOrangeLight.withOpacity(0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _accent.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          quran.getPlaceOfRevelation(surahNum) == 'Makkah' ? 'مكية' : 'مدنية',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'سورة ${quran.getSurahNameArabic(surahNum)}',
                          style: GoogleFonts.amiri(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: _accent,
                          ),
                        ),
                        Text(
                          'آياتها ${quran.getVerseCount(surahNum)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (surahNum != 1 && surahNum != 9)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        quran.basmala,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.amiriQuran(
                          fontSize: _fontSize * 0.95,
                          height: 1.9,
                          color: textColor,
                        ),
                      ),
                    ),
                ],
                RichText(
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                  text: TextSpan(children: verseSpans),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int v = startVerse; v <= endVerse; v++)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ActionChip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: _accent.withOpacity(0.08),
                            side: BorderSide(color: _accent.withOpacity(0.25)),
                            label: Text(
                              'آية ${_toArabicDigits(v)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _accent,
                              ),
                            ),
                            onPressed: () {
                              final txt = quran.getVerse(surahNum, v, verseEndSymbol: false);
                              _showVerseActionsSheet(surahNum, v, txt);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  String _toArabicDigits(int number) {
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    String str = number.toString();
    for (int i = 0; i < 10; i++) {
      str = str.replaceAll(en[i], ar[i]);
    }
    return str;
  }
}

// =========================================================================
// محرك البحث الذكي في القرآن الكريم
// =========================================================================
class _QuranSearchMatch {
  final String type; // 'surah' | 'verse'
  final String title;
  final String subtitle; // اسم/تفاصيل للسورة، ونص الآية للآية
  final int page;

  const _QuranSearchMatch({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.page,
  });
}

const String _kRecentSearchesKey = 'quran_recent_searches';
const int _kVerseResultsCap = 60;
const List<String> _kPopularSurahs = ['الفاتحة', 'الكهف', 'يس', 'الرحمن', 'الملك', 'الإخلاص', 'الكوثر'];

/// تطبيع للبحث العربي: يتجاهل التشكيل وفروق الهمزات والتاء المربوطة.
String _normalizeArabicQuery(String input) {
  return input
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .trim();
}

Future<void> _rememberSearch(String q) async {
  final text = q.trim();
  if (text.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  final list = prefs.getStringList(_kRecentSearchesKey) ?? <String>[];
  list.remove(text);
  list.insert(0, text);
  if (list.length > 8) list.removeRange(8, list.length);
  await prefs.setStringList(_kRecentSearchesKey, list);
}

/// يُبنى في isolate مرة واحدة: فهرس مطبَّع لكل آية + عنوانها ورقم صفحتها.
/// كل عنصر نصّه المطبَّع ثم '\u0001' ثم النص الأصلي.
Map<String, dynamic> _buildQuranSearchCorpus(Object? _) {
  final surahNames = <String>[];
  final surahMeta = <String>[];
  for (var s = 1; s <= 114; s++) {
    final nameAr = quran.getSurahNameArabic(s);
    final isMakki = quran.getPlaceOfRevelation(s) == 'Makkah';
    surahNames.add(_normalizeArabicQuery(nameAr));
    surahMeta.add(
        'سورة $nameAr\u0001${isMakki ? 'مكية' : 'مدنية'} • ${quran.getVerseCount(s)} آية\u0001${quran.getSurahPages(s).first}');
  }
  final verseEntry = <String>[];
  final verseTitle = <String>[];
  final versePage = <int>[];
  for (var s = 1; s <= 114; s++) {
    final nameAr = quran.getSurahNameArabic(s);
    final count = quran.getVerseCount(s);
    for (var v = 1; v <= count; v++) {
      final verse = quran.getVerse(s, v, verseEndSymbol: false);
      verseEntry.add('${_normalizeArabicQuery(verse)}\u0001$verse');
      verseTitle.add('سورة $nameAr • آية $v');
      versePage.add(quran.getPageNumber(s, v));
    }
  }
  return {
    'surahNames': surahNames,
    'surahMeta': surahMeta,
    'verseEntry': verseEntry,
    'verseTitle': verseTitle,
    'versePage': versePage,
  };
}

/// واجهة البحث: حالة فارغة مفيدة (أخيراً + اقتراحات + نصيحة)، ونتائج مفلترة ومقسّمة.
class _QuranSearchView extends StatefulWidget {
  final String query;
  final ValueChanged<int> onPick;
  final ValueChanged<String> onUseQuery;

  const _QuranSearchView({
    required this.query,
    required this.onPick,
    required this.onUseQuery,
  });

  @override
  State<_QuranSearchView> createState() => _QuranSearchViewState();
}

class _QuranSearchViewState extends State<_QuranSearchView> {
  List<String> _recent = <String>[];
  int _filter = 0; // 0 الكل، 1 السور، 2 الآيات

  String? _computedFor;
  List<_QuranSearchMatch> _surahMatches = <_QuranSearchMatch>[];
  List<_QuranSearchMatch> _verseMatches = <_QuranSearchMatch>[];
  bool _verseCapped = false;

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _recent = prefs.getStringList(_kRecentSearchesKey) ?? <String>[]);
  }

  Future<void> _clearRecent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRecentSearchesKey);
    if (!mounted) return;
    setState(() => _recent = <String>[]);
  }

  /// البحث يعمل خارج خيط الواجهة: يُبنى فهرس مطبَّع لكل آية مرة واحدة في isolate
  /// ويُخزَّن، ثم كل بحث مسح سريع في الذاكرة. قبل ذلك كان المسح كاملاً (6236 آية)
  /// يجري داخل build على خيط الواجهة مع كل حرف يُكتب، فتتجمّد الشاشة.
  static Map<String, dynamic>? _corpus;
  static Future<Map<String, dynamic>>? _corpusFuture;

  Timer? _debounce;
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _scheduleSearch() {
    final q = widget.query;
    if (_computedFor == q) return;
    _computedFor = q;
    _debounce?.cancel();
    _surahMatches = <_QuranSearchMatch>[];
    _verseMatches = <_QuranSearchMatch>[];
    _verseCapped = false;
    final norm = _normalizeArabicQuery(q);
    if (norm.isEmpty) {
      _searching = false;
      return;
    }
    _searching = true;
    _debounce = Timer(const Duration(milliseconds: 220), () => _runSearch(norm, q));
  }

  Future<void> _runSearch(String norm, String forQuery) async {
    try {
      _corpusFuture ??= compute(_buildQuranSearchCorpus, null);
      _corpus ??= await _corpusFuture!;
      if (!mounted || _computedFor != forQuery) return;
      final corpus = _corpus!;
      final names = corpus['surahNames'] as List;
      final metas = corpus['surahMeta'] as List;
      final entries = corpus['verseEntry'] as List;
      final titles = corpus['verseTitle'] as List;
      final pages = corpus['versePage'] as List;

      final surahs = <_QuranSearchMatch>[];
      for (var i = 0; i < names.length; i++) {
        if ((names[i] as String).contains(norm)) {
          final meta = (metas[i] as String).split('\u0001');
          surahs.add(_QuranSearchMatch(
            type: 'surah',
            title: meta[0],
            subtitle: meta[1],
            page: int.tryParse(meta[2]) ?? 1,
          ));
        }
      }

      final verses = <_QuranSearchMatch>[];
      var capped = false;
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i] as String;
        if (entry.contains(norm)) {
          final sep = entry.indexOf('\u0001');
          verses.add(_QuranSearchMatch(
            type: 'verse',
            title: titles[i] as String,
            subtitle: sep >= 0 ? entry.substring(sep + 1) : entry,
            page: pages[i] as int,
          ));
          if (verses.length >= _kVerseResultsCap) {
            capped = true;
            break;
          }
        }
      }

      setState(() {
        _surahMatches = surahs;
        _verseMatches = verses;
        _verseCapped = capped;
        _searching = false;
      });
    } catch (e) {
      // لو تعذّر بناء الفهرس في isolate لأي سبب، نعود للمسح المتزامن حتى لا
      // تبقى الشاشة بلا نتائج أبداً.
      debugPrint('quran search isolate failed: $e');
      if (!mounted || _computedFor != forQuery) return;
      _ensureComputedSync(norm);
      setState(() => _searching = false);
    }
  }

  /// احتياطي متزامن (يُستخدم فقط لو فشل الـisolate).
  void _ensureComputedSync(String norm) {
    _surahMatches = <_QuranSearchMatch>[];
    _verseMatches = <_QuranSearchMatch>[];
    _verseCapped = false;
    for (int s = 1; s <= 114; s++) {
      final nameAr = quran.getSurahNameArabic(s);
      if (_normalizeArabicQuery(nameAr).contains(norm)) {
        final isMakki = quran.getPlaceOfRevelation(s) == 'Makkah';
        _surahMatches.add(_QuranSearchMatch(
          type: 'surah',
          title: 'سورة $nameAr',
          subtitle: '${isMakki ? 'مكية' : 'مدنية'} • ${quran.getVerseCount(s)} آية',
          page: quran.getSurahPages(s).first,
        ));
      }
    }
    outer:
    for (int s = 1; s <= 114; s++) {
      final count = quran.getVerseCount(s);
      for (int v = 1; v <= count; v++) {
        final verse = quran.getVerse(s, v, verseEndSymbol: false);
        if (_normalizeArabicQuery(verse).contains(norm)) {
          _verseMatches.add(_QuranSearchMatch(
            type: 'verse',
            title: 'سورة ${quran.getSurahNameArabic(s)} • آية $v',
            subtitle: verse,
            page: quran.getPageNumber(s, v),
          ));
          if (_verseMatches.length >= _kVerseResultsCap) {
            _verseCapped = true;
            break outer;
          }
        }
      }
    }
  }

  void _pick(_QuranSearchMatch m) {
    _rememberSearch(widget.query);
    widget.onPick(m.page);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.query.trim().isEmpty) return _buildIdle(context);
    _scheduleSearch();
    if (_searching) return _buildSearching(context);

    final showSurahs = _filter != 2;
    final showVerses = _filter != 1;
    final surahs = showSurahs ? _surahMatches : <_QuranSearchMatch>[];
    final verses = showVerses ? _verseMatches : <_QuranSearchMatch>[];
    final total = _surahMatches.length + _verseMatches.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        _buildFilters(context),
        const SizedBox(height: 12),
        if (total == 0)
          _buildNoResults(context)
        else ...[
          Text(
            '$total نتيجة${_verseCapped ? ' • تم عرض أول $_kVerseResultsCap آية، ضيّق البحث لنتائج أدق' : ''}',
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          const SizedBox(height: 10),
        ],
        if (surahs.isNotEmpty) ...[
          _sectionLabel(context, 'السور', surahs.length),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderOf(context)),
            ),
            child: Column(
              children: [
                for (int i = 0; i < surahs.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 70, color: _borderOf(context)),
                  _QuranRow(
                    number: '${i + 1}',
                    title: surahs[i].title,
                    amiriTitle: true,
                    meta: surahs[i].subtitle,
                    trailing: 'ص ${surahs[i].page}',
                    accent: ThalabTheme.foxOrange,
                    current: false,
                    textColor: _textOf(context),
                    mutedColor: thalabMuted(context),
                    onTap: () => _pick(surahs[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (verses.isNotEmpty) ...[
          _sectionLabel(context, 'الآيات', verses.length),
          for (final m in verses) _buildVerseCard(context, m),
        ],
      ],
    );
  }

  Color _borderOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? ThalabTheme.darkBorder
      : ThalabTheme.softBorder;

  Color _textOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? ThalabTheme.darkTextPrimary
      : ThalabTheme.darkSlate;

  Widget _sectionLabel(BuildContext context, String text, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textOf(context)),
          ),
          const SizedBox(width: 6),
          Text('($count)', style: TextStyle(fontSize: 11.5, color: thalabMuted(context))),
        ],
      ),
    );
  }

  Widget _buildSearching(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(
            'جاري البحث في المصحف...',
            style: TextStyle(fontSize: 13, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    const labels = ['الكل', 'السور', 'الآيات'];
    return Wrap(
      spacing: 8,
      children: [
        for (int i = 0; i < labels.length; i++)
          GestureDetector(
            onTap: () => setState(() => _filter = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: _filter == i ? ThalabTheme.foxOrange : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _filter == i ? ThalabTheme.foxOrange : _borderOf(context),
                ),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _filter == i ? Colors.white : _textOf(context),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildVerseCard(BuildContext context, _QuranSearchMatch m) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _pick(m),
        onLongPress: () async {
          await Clipboard.setData(ClipboardData(text: m.subtitle));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم نسخ الآية')),
          );
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderOf(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      m.title,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: ThalabTheme.foxOrange,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'ص ${m.page}',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: thalabMuted(context)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                m.subtitle,
                style: GoogleFonts.amiri(fontSize: 18, height: 1.9, color: _textOf(context)),
              ),
              const SizedBox(height: 6),
              Text(
                'اضغط للفتح • اضغط مطولاً للنسخ',
                style: TextStyle(fontSize: 10, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoResults(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          const FoxMascot(size: 80, mood: FoxMood.praying, showBadge: false),
          const SizedBox(height: 12),
          Text(
            'لا توجد نتائج لـ «${widget.query.trim()}»',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textOf(context)),
          ),
          const SizedBox(height: 6),
          Text(
            'جرّب كلمة أقصر أو تأكد من كتابة اسم السورة',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [ThalabTheme.foxOrange.withOpacity(0.14), Theme.of(context).cardColor],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.25)),
          ),
          child: Row(
            children: [
              const FoxMascot(size: 52, mood: FoxMood.praying, showBadge: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ابحث في القرآن الكريم',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textOf(context)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'اكتب اسم سورة، أو كلمة من آية، وستظهر النتائج فوراً.',
                      style: TextStyle(fontSize: 11.5, height: 1.5, color: thalabMuted(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: 22),
          Row(
            children: [
              Text(
                'عمليات بحث أخيرة',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textOf(context)),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _clearRecent,
                child: Text(
                  'مسح',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: thalabMuted(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in _recent)
                _chip(context, q, Icons.history_rounded, () => widget.onUseQuery(q)),
            ],
          ),
        ],
        const SizedBox(height: 22),
        Text(
          'سور مقترحة',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textOf(context)),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _kPopularSurahs)
              _chip(context, 'سورة $s', Icons.auto_stories_rounded, () => widget.onUseQuery(s)),
          ],
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderOf(context)),
          ),
          child: Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, color: ThalabTheme.foxOrange, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'للبحث عن آية، اكتب كلمة واحدة من نصها، مثل «الصلاة» أو «النور». اضغط مطولاً على أي آية لنسخها.',
                  style: TextStyle(fontSize: 11.5, height: 1.6, color: thalabMuted(context)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chip(BuildContext context, String text, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderOf(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: ThalabTheme.foxOrange),
            const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textOf(context)),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuranSmartSearchDelegate extends SearchDelegate<void> {
  final ValueChanged<int> onSelectPage;

  _QuranSmartSearchDelegate({required this.onSelectPage});

  @override
  String get searchFieldLabel => 'ابحث عن سورة أو كلمة...';

  @override
  ThemeData appBarTheme(BuildContext context) {
    return Theme.of(context);
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          tooltip: 'مسح',
          icon: Icon(Icons.clear_rounded, color: ThalabTheme.foxOrange),
          onPressed: () => query = '',
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_forward_rounded),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _view(context);

  @override
  Widget buildSuggestions(BuildContext context) => _view(context);

  Widget _view(BuildContext context) {
    return _QuranSearchView(
      query: query,
      onUseQuery: (q) => query = q,
      onPick: (page) {
        close(context, null);
        onSelectPage(page);
      },
    );
  }
}
