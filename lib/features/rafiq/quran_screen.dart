import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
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

    setState(() {
      _lastPage = prefs.getInt('quran_last_page') ?? 1;
      _khatmahGoalDays = prefs.getInt('khatmah_goal_days') ?? 30;
      _isKhatmahMode = khatmahEntry;
      _bookmarkedPages = savedBookmarks.toSet();
      _completedPagesSet = savedCompleted.toSet();
      _completedPagesCount = _completedPagesSet.length;
    });
    await prefs.setInt('khatmah_pages_read', _completedPagesCount);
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

    try {
      final dir = await getApplicationDocumentsDirectory();
      final quranDir = Directory('${dir.path}/mushaf_pages');
      if (!await quranDir.exists()) {
        await quranDir.create(recursive: true);
      }

      final client = HttpClient();
      for (int p = 1; p <= 604; p++) {
        if (!mounted) break;
        final file = File('${quranDir.path}/page_$p.png');
        if (await file.exists() && await file.length() > 1024) {
          setState(() => _downloadedOfflineCount = p);
          continue;
        }
        final padded = p.toString().padLeft(3, '0');
        final url = Uri.parse('https://android.quran.com/data/width_1024/page$padded.png');
        try {
          final req = await client.getUrl(url).timeout(const Duration(seconds: 10));
          final res = await req.close();
          if (res.statusCode == 200) {
            final bytes = await res.fold<List<int>>([], (prev, element) => prev..addAll(element));
            await file.writeAsBytes(bytes);
          }
        } catch (e) {
          debugPrint('quran:129: $e');
        }
        if (mounted) {
          setState(() => _downloadedOfflineCount = p);
        }
      }
      client.close();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('mushaf_offline_downloaded', true);
    } finally {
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
                                valueColor: const AlwaysStoppedAnimation<Color>(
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
                          const Icon(Icons.arrow_back_rounded, color: ThalabTheme.foxOrange),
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
                    avatar: const Icon(Icons.bookmark_rounded, size: 16, color: ThalabTheme.foxOrange),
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
    final double khatmahProgress = (_completedPagesCount / 604).clamp(0.0, 1.0).toDouble();
    final int juzNow = _currentJuz();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(_isKhatmahMode ? 'الختمة' : 'المصحف'),
        actions: [
          IconButton(
            tooltip: 'العلامات المرجعية',
            icon: const Icon(Icons.bookmark_rounded, color: ThalabTheme.foxOrange),
            onPressed: _openBookmarksSheet,
          ),
          IconButton(
            tooltip: 'إعدادات الورد والختمة',
            icon: const Icon(Icons.tune_rounded, color: ThalabTheme.foxOrange),
            onPressed: _openWirdSettingsSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isDownloadingOffline) _buildDownloadBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _buildContinueCard(
              surahName: lastSurahName,
              pagesPerDay: pagesPerDay,
              progress: khatmahProgress,
              juz: juzNow,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _buildSearchField(),
          ),
          _buildShortcuts(),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _borderColor),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: _textColor,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              dividerColor: Colors.transparent,
              padding: const EdgeInsets.all(4),
              tabs: const [
                Tab(child: _TabLabel(icon: Icons.auto_stories_rounded, text: 'السور', count: 114)),
                Tab(child: _TabLabel(icon: Icons.view_list_rounded, text: 'الأجزاء', count: 30)),
              ],
            ),
          ),
          const SizedBox(height: 8),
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
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ThalabTheme.foxOrange.withOpacity(0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: ThalabTheme.foxOrange),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'جاري تنزيل المصحف للقراءة بدون إنترنت: $_downloadedOfflineCount / 604',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// كارت المتابعة: كل المعلومات في مكان واحد، والضغط عليه هو الإجراء الوحيد.
  Widget _buildContinueCard({
    required String surahName,
    required int pagesPerDay,
    required double progress,
    required int juz,
  }) {
    final percent = (progress * 100).round();
    return GestureDetector(
      onTap: () => _openPage(_lastPage, khatmahOverride: _isKhatmahMode),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: ThalabTheme.foxOrange.withOpacity(0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _pill(
                  _isKhatmahMode ? 'ورد الختمة' : 'تابع من حيث توقفت',
                  icon: Icons.history_rounded,
                ),
                const Spacer(),
                _pill('الجزء $juz'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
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
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'الصفحة $_lastPage من 604',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _progressRing(progress, percent),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _miniStat('ورد اليوم', '$pagesPerDay صفحة'),
                const SizedBox(width: 8),
                _miniStat('المنجز', '$_completedPagesCount / 604'),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_arrow_rounded, color: ThalabTheme.foxOrange, size: 20),
                  SizedBox(width: 4),
                  Text(
                    'متابعة القراءة',
                    style: TextStyle(
                      color: ThalabTheme.foxOrange,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String text, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: Colors.white), const SizedBox(width: 4)],
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _progressRing(double progress, int percent) {
    return SizedBox(
      width: 66,
      height: 66,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => CircularProgressIndicator(
              value: v,
              strokeWidth: 5,
              backgroundColor: Colors.white.withOpacity(0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          Text(
            '$percent%',
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.18),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: _openSearch,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: ThalabTheme.foxOrange, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'ابحث باسم السورة أو بكلمة من آية',
                style: TextStyle(color: thalabMuted(context), fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// اختصارات سريعة: كل واحدة تفعل شيئاً مختلفاً عن الباقي.
  Widget _buildShortcuts() {
    final items = <_QuranShortcut>[
      _QuranShortcut('ورد اليوم', Icons.flag_rounded, const Color(0xFFE86A17), _openWirdSettingsSheet),
      _QuranShortcut('العلامات', Icons.bookmark_rounded, const Color(0xFFBE123C), _openBookmarksSheet),
      _QuranShortcut('بحث', Icons.manage_search_rounded, const Color(0xFF2563EB), _openSearch),
      _QuranShortcut('الأجزاء', Icons.view_list_rounded, const Color(0xFF7C3AED), () => _tabController.animateTo(1)),
      _QuranShortcut('بدون نت', Icons.download_for_offline_rounded, const Color(0xFF0F766E),
          _startOfflineDownloadAll),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      child: SizedBox(
        height: 82,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, i) {
            final it = items[i];
            return FadeSlideIn(
              delay: Duration(milliseconds: 40 + i * 45),
              child: PressableScale(
                onTap: it.onTap,
                child: SizedBox(
                  width: 66,
                  child: Column(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [it.color.withOpacity(0.30), it.color.withOpacity(0.10)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          border: Border.all(color: it.color.withOpacity(0.4)),
                        ),
                        child: Icon(it.icon, color: it.color, size: 23),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        it.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _textColor),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSurahsList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: 114,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final surahNum = index + 1;
        final nameAr = quran.getSurahNameArabic(surahNum);
        final versesCount = quran.getVerseCount(surahNum);
        final isMakki = quran.getPlaceOfRevelation(surahNum) == 'Makkah';
        final place = isMakki ? 'مكية' : 'مدنية';
        final pages = quran.getSurahPages(surahNum);
        final startPage = pages.first;
        final isCurrent = pages.contains(_lastPage);
        final accent = isMakki ? ThalabTheme.foxOrange : const Color(0xFF0F766E);

        return FadeSlideIn(
          delay: Duration(milliseconds: 40 + (index < 12 ? index : 12) * 30),
          child: PressableScale(
            onTap: () => _openPage(startPage, khatmahOverride: false),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: isCurrent ? accent.withOpacity(0.1) : _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isCurrent ? accent : _borderColor,
                  width: isCurrent ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '$surahNum',
                      style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'سورة $nameAr',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.amiri(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: _textColor,
                                ),
                              ),
                            ),
                            if (isCurrent) ...[
                              const SizedBox(width: 8),
                              _tagBadge('أنت هنا', accent),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$place • $versesCount آية • ص $startPage',
                          style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 13, color: thalabMuted(context)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildJuzList() {
    final int juzNow = _currentJuz();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: 30,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final juzNum = index + 1;
        final juzSurahs = quran.getSurahAndVersesFromJuz(juzNum);
        final firstSurah = juzSurahs.keys.first;
        final firstVerse = juzSurahs[firstSurah]!.first;
        final page = quran.getPageNumber(firstSurah, firstVerse);
        final isCurrent = juzNum == juzNow;
        const accent = ThalabTheme.foxOrange;

        return FadeSlideIn(
          delay: Duration(milliseconds: 40 + (index < 12 ? index : 12) * 30),
          child: PressableScale(
            onTap: () => _openPage(page, khatmahOverride: false),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: isCurrent ? accent.withOpacity(0.1) : _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isCurrent ? accent : _borderColor,
                  width: isCurrent ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '$juzNum',
                      style: const TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'الجزء $juzNum',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: _textColor),
                            ),
                            if (isCurrent) ...[
                              const SizedBox(width: 8),
                              _tagBadge('أنت هنا', accent),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'يبدأ من سورة ${quran.getSurahNameArabic(firstSurah)} • آية $firstVerse',
                          style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'ص $page',
                    style: const TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tagBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  final int count;
  const _TabLabel({required this.icon, required this.text, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 6),
        Text(text),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.25),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('$count', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _QuranShortcut {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QuranShortcut(this.label, this.icon, this.color, this.onTap);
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
  bool _isNightPaper = false;
  bool _isChromeVisible = true;
  Set<String> _bookmarks = {};
  Set<String> _completedPages = {};
  String _docsPath = '';

  final GlobalKey _verseCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _isKhatmahMode = widget.isKhatmahMode;
    _pageController = PageController(initialPage: _currentPage - 1);
    _initReaderPrefs();
  }

  Future<void> _initReaderPrefs() async {
    final dir = await getApplicationDocumentsDirectory();
    final prefs = await SharedPreferences.getInstance();
    final askedOffline = prefs.getBool('mushaf_asked_offline_download') ?? false;
    final alreadyDownloaded = prefs.getBool('mushaf_offline_downloaded') ?? false;

    setState(() {
      _docsPath = dir.path;
      _isImageMushaf = prefs.getBool('quran_is_image_mode') ?? true;
      _fontSize = prefs.getDouble('quran_font_size') ?? 23.0;
      _isNightPaper = prefs.getBool('quran_night_paper') ?? false;
      _isKhatmahMode = widget.isKhatmahMode;
      _bookmarks = (prefs.getStringList('quran_bookmarks') ?? []).toSet();
      _completedPages = (prefs.getStringList('quran_completed_pages') ?? []).toSet();
    });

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
            const Icon(Icons.download_for_offline_rounded, color: ThalabTheme.foxOrange),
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
              backgroundColor: ThalabTheme.foxOrange,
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
              backgroundColor: ThalabTheme.foxOrange,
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

  void _showVerseActionsSheet(int surahNum, int verseNum, String verseText) {
    Haptics.selectionClick();
    final surahName = quran.getSurahNameArabic(surahNum);
    final formattedVerse =
        '﴿$verseText﴾\n— سورة $surahName • آية ${_toArabicDigits(verseNum)} (صفحة $_currentPage)';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'سورة $surahName • آية ${_toArabicDigits(verseNum)}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder,
                ),
              ),
              child: Text(
                '﴿$verseText﴾',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.amiriQuran(
                  fontSize: 20,
                  height: 2.0,
                  color: isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: formattedVerse));
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم نسخ الآية الكريمة بنجاح')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, color: ThalabTheme.foxOrange),
                    label: const Text('نسخ الآية'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openVerseImageShareDialog(surahName, verseNum, verseText);
                    },
                    icon: const Icon(Icons.image_rounded),
                    label: const Text('مشاركة كصورة'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openVerseImageShareDialog(String surahName, int verseNum, String verseText) {
    int bgIndex = 0;
    double cardFontSize = 22;
    bool showSurahName = true;
    bool showAppName = true;
    bool sharing = false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.of(context);
    final digits = _toArabicDigits(verseNum);
    final shareText = '﴿$verseText﴾\n— سورة $surahName • آية $digits';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final t = verseCardThemes[bgIndex];
          return AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text(
              'تخصيص بطاقة الآية',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // المعاينة مُصغّرة لتناسب الشاشة، والصورة المُصدَّرة من نفس الودجت بدقة كاملة
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: kVerseCardWidth,
                        child: RepaintBoundary(
                          key: _verseCardKey,
                          child: VerseCardArt(
                            verse: verseText,
                            surah: surahName,
                            verseDigits: digits,
                            theme: t,
                            fontSize: cardFontSize,
                            showSurah: showSurahName,
                            showApp: showAppName,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 8,
                    children: List.generate(verseCardThemes.length, (i) {
                      final selected = bgIndex == i;
                      final th = verseCardThemes[i];
                      return GestureDetector(
                        onTap: () => setDialogState(() => bgIndex = i),
                        child: Column(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: th.colors),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? ThalabTheme.foxOrange
                                      : (isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder),
                                  width: selected ? 2.5 : 1,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(th.name,
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
                          ],
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text('حجم الخط:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      Expanded(
                        child: Slider(
                          value: cardFontSize,
                          min: 16,
                          max: 28,
                          activeColor: ThalabTheme.foxOrange,
                          onChanged: (v) => setDialogState(() => cardFontSize = v),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إظهار اسم السورة والآية', style: TextStyle(fontSize: 12.5)),
                    activeColor: ThalabTheme.foxOrange,
                    value: showSurahName,
                    onChanged: (v) => setDialogState(() => showSurahName = v),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إظهار اسم التطبيق', style: TextStyle(fontSize: 12.5)),
                    activeColor: ThalabTheme.foxOrange,
                    value: showAppName,
                    onChanged: (v) => setDialogState(() => showAppName = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: sharing ? null : () => Navigator.pop(ctx),
                child: Text('إلغاء', style: TextStyle(color: thalabMuted(context))),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: sharing
                    ? null
                    : () async {
                        setDialogState(() => sharing = true);
                        final bytes = await captureVerseCard(_verseCardKey);
                        if (bytes == null) {
                          setDialogState(() => sharing = false);
                          messenger.showSnackBar(const SnackBar(
                            content: Text('تعذّر تجهيز الصورة، شاركنا كنص بدلاً منها'),
                          ));
                          await Share.share(shareText);
                          return;
                        }
                        final dir = await getTemporaryDirectory();
                        final file = File('${dir.path}/thalab_verse_card.jpg');
                        await file.writeAsBytes(bytes, flush: true);
                        if (ctx.mounted) Navigator.pop(ctx);
                        try {
                          await Share.shareXFiles(
                            [XFile(file.path, mimeType: 'image/jpeg')],
                            text: shareText,
                          );
                        } catch (e) {
                          debugPrint('verse share failed: $e');
                          await Share.share(shareText);
                        }
                      },
                icon: sharing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.share_rounded, size: 18),
                label: Text(sharing ? 'جارٍ التجهيز…' : 'مشاركة الصورة'),
              ),
            ],
          );
        },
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
                    selectedBackgroundColor: ThalabTheme.foxOrange,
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
                  activeColor: ThalabTheme.foxOrange,
                  onChanged: (val) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setDouble('quran_font_size', val);
                    setState(() => _fontSize = val);
                    setModalState(() {});
                  },
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('وضع القراءة الليلية الهادئة'),
                activeColor: ThalabTheme.foxOrange,
                value: _isNightPaper,
                onChanged: (val) async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('quran_night_paper', val);
                  setState(() => _isNightPaper = val);
                  setModalState(() {});
                },
              ),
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
                  icon: const Icon(Icons.download_for_offline_rounded, color: ThalabTheme.foxOrange),
                  label: const Text('تنزيل كل الصفحات (604) للقراءة بدون إنترنت'),
                ),
              ),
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

    final Color paperBg = _isNightPaper
        ? const Color(0xFF141312)
        : const Color(0xFFFFFDF7);
    final Color appBarTextColor = _isNightPaper ? Colors.white : ThalabTheme.darkSlate;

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
                    backgroundColor: ThalabTheme.foxOrange.withOpacity(0.12),
                    valueColor: const AlwaysStoppedAnimation<Color>(ThalabTheme.foxOrange),
                  ),
                ),
              ),
              iconTheme: IconThemeData(color: appBarTextColor),
              actions: [
                IconButton(
                  tooltip: 'حفظ علامة مرجعية',
                  icon: Icon(
                    isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: ThalabTheme.foxOrange,
                  ),
                  onPressed: _toggleBookmark,
                ),
                IconButton(
                  tooltip: 'مشاركة الصفحة',
                  icon: const Icon(Icons.share_rounded, color: ThalabTheme.foxOrange),
                  onPressed: () {
                    Share.share(
                      'أقرأ الآن سورة ${quran.getSurahNameArabic(firstSurah)} - صفحة $_currentPage من تطبيق الثعلب.',
                    );
                  },
                ),
                IconButton(
                  tooltip: 'إعدادات العرض (مصور / نصي)',
                  icon: const Icon(Icons.tune_rounded, color: ThalabTheme.foxOrange),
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
                color: _isNightPaper ? const Color(0xFF221F1C) : Colors.white,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.18)),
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
                        color: _isNightPaper
                            ? const Color(0xFF282522)
                            : ThalabTheme.cardSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: ThalabTheme.softBorder),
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
                          const Icon(Icons.unfold_more_rounded,
                              size: 16, color: ThalabTheme.foxOrange),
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
                              isCompleted ? const Color(0xFF1B8A5A) : ThalabTheme.foxOrange,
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
    final padded = pageNum.toString().padLeft(3, '0');
    final imageUrl = 'https://android.quran.com/data/width_1024/page$padded.png';
    final localFile = _docsPath.isNotEmpty ? File('$_docsPath/mushaf_pages/page_$pageNum.png') : null;
    final hasLocalFile = localFile != null && localFile.existsSync();

    Widget imageWidget;
    if (hasLocalFile) {
      imageWidget = Image.file(localFile, fit: BoxFit.contain);
    } else {
      imageWidget = Image.network(
        imageUrl,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(color: ThalabTheme.foxOrange),
          );
        },
        errorBuilder: (_, __, ___) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 46, color: ThalabTheme.foxOrange),
                const SizedBox(height: 12),
                Text(
                  'تعذر تحميل صورة الصفحة لعدم توفر اتصال بالإنترنت.\nيمكنك التبديل الفوري إلى النص العثماني (أميري) أو تنزيل الصفحات عند توفر الشبكة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, height: 1.6, color: thalabMuted(context)),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabTheme.foxOrange,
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

    if (_isNightPaper) {
      imageWidget = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -1, 0, 0, 0, 255,
          0, -1, 0, 0, 255,
          0, 0, -1, 0, 255,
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
          color: _isNightPaper ? const Color(0xFF1C1A18) : const Color(0xFFFFFAF0),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: ThalabTheme.foxOrange.withOpacity(_isNightPaper ? 0.25 : 0.35),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_isNightPaper ? 0.25 : 0.04),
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
    final textColor = _isNightPaper ? const Color(0xFFF4EDE4) : const Color(0xFF1F1D1A);
    final frameBg = _isNightPaper ? const Color(0xFF23201D) : const Color(0xFFFFFAF2);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: frameBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: ThalabTheme.foxOrange.withOpacity(0.45),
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
                    color: ThalabTheme.foxOrange,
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
                          ThalabTheme.foxOrange.withOpacity(0.16),
                          ThalabTheme.foxOrangeLight.withOpacity(0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          quran.getPlaceOfRevelation(surahNum) == 'Makkah' ? 'مكية' : 'مدنية',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: ThalabTheme.foxOrange,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'سورة ${quran.getSurahNameArabic(surahNum)}',
                          style: GoogleFonts.amiri(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: ThalabTheme.foxOrange,
                          ),
                        ),
                        Text(
                          'آياتها ${quran.getVerseCount(surahNum)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: ThalabTheme.foxOrange,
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
                            backgroundColor: ThalabTheme.foxOrange.withOpacity(0.08),
                            side: BorderSide(color: ThalabTheme.foxOrange.withOpacity(0.25)),
                            label: Text(
                              'آية ${_toArabicDigits(v)}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: ThalabTheme.foxOrange,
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
  final String type;
  final String title;
  final String subtitle;
  final int page;

  const _QuranSearchMatch({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.page,
  });
}

class _QuranSmartSearchDelegate extends SearchDelegate<void> {
  final ValueChanged<int> onSelectPage;

  _QuranSmartSearchDelegate({required this.onSelectPage});

  @override
  String get searchFieldLabel => 'ابحث باسم السورة أو كلمة من القرآن...';

  @override
  ThemeData appBarTheme(BuildContext context) {
    return Theme.of(context);
  }

  String _normalizeArabic(String input) {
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

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear_rounded, color: ThalabTheme.foxOrange),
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
  Widget buildResults(BuildContext context) => _buildSearchBody(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchBody(context);

  Widget _buildSearchBody(BuildContext context) {
    final normQuery = _normalizeArabic(query);
    if (normQuery.isEmpty) {
      return Center(
        child: Text(
          'اكتب اسم السورة أو جزءاً من آية للبحث الفوري',
          style: TextStyle(color: thalabMuted(context)),
        ),
      );
    }

    final List<_QuranSearchMatch> matches = [];

    for (int s = 1; s <= 114; s++) {
      final surahAr = quran.getSurahNameArabic(s);
      if (_normalizeArabic(surahAr).contains(normQuery)) {
        matches.add(
          _QuranSearchMatch(
            type: 'surah',
            title: 'سورة $surahAr',
            subtitle: 'صفحة ${quran.getSurahPages(s).first} • ${quran.getVerseCount(s)} آية',
            page: quran.getSurahPages(s).first,
          ),
        );
      }
    }

    for (int s = 1; s <= 114 && matches.length < 35; s++) {
      final count = quran.getVerseCount(s);
      for (int v = 1; v <= count && matches.length < 35; v++) {
        final verse = quran.getVerse(s, v, verseEndSymbol: false);
        if (_normalizeArabic(verse).contains(normQuery)) {
          matches.add(
            _QuranSearchMatch(
              type: 'verse',
              title: 'سورة ${quran.getSurahNameArabic(s)} • آية $v',
              subtitle: verse,
              page: quran.getPageNumber(s, v),
            ),
          );
        }
      }
    }

    if (matches.isEmpty) {
      return Center(
        child: Text('لا توجد نتائج مطابقة لبحثك', style: TextStyle(color: thalabMuted(context))),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: matches.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = matches[index];
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            close(context, null);
            onSelectPage(item.page);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  item.type == 'surah' ? Icons.menu_book_rounded : Icons.format_quote_rounded,
                  color: ThalabTheme.foxOrange,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: thalabMuted(context), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text(
                  'ص ${item.page}',
                  style: const TextStyle(color: ThalabTheme.foxOrange, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
