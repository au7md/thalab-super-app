import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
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
import '../../core/design/tokens.dart';
import '../../core/design/components.dart';
import 'mushaf_offline_screen.dart';
import '../../core/ui_kit.dart';
import 'verse_card.dart';

part 'quran_reader.dart';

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

class _QuranScreenState extends State<QuranScreen>
    with SingleTickerProviderStateMixin {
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
      _khatmahGoalDays = prefs.getInt('khatmah_goal_days') ?? 30;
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
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      if (missing == 0) {
        messenger.showSnackBar(
          const SnackBar(
              content: Text(
                  'تم تنزيل المصحف كاملًا (604 صفحة) وسيعمل الآن بدون إنترنت.')),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Text(
                'تعذّر تنزيل $missing صفحة. تأكد من اتصالك بالإنترنت ثم أعد المحاولة، وما تم تنزيله يبقى محفوظًا.'),
            action: SnackBarAction(
                label: 'إعادة المحاولة', onPressed: _startOfflineDownloadAll),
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
                color: ThalabPalette.accent(context),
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

  Future<void> _confirmResetKhatmah(
      void Function(void Function()) setSheetState) async {
    final danger = ThalabPalette.danger(context);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      builder: (c) => ThalabSheet(
        title: 'تصفير الختمة؟',
        subtitle: 'علامات الإتمام لكل الصفحات هتتشال — مفيش رجوع',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: ThalabPalette.inkSecondary(context),
                      side: BorderSide(color: ThalabPalette.line(context)),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(ThalabRadius.inner)),
                    ),
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('إلغاء',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: danger,
                      foregroundColor: ThalabPalette.on(danger),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(ThalabRadius.inner)),
                    ),
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('تصفير',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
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
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final int done = _completedPagesCount;
          final int remaining = (604 - done).clamp(0, 604);
          final int pagesPerDay = (604 / _khatmahGoalDays).ceil();
          final int daysLeft =
              remaining == 0 ? 0 : (remaining / pagesPerDay).ceil();
          final double pct = (done / 604).clamp(0.0, 1.0).toDouble();
          final bool finished = remaining == 0;

          final int startPage = _nextUnreadPage();
          final int endPage = (startPage + pagesPerDay - 1).clamp(1, 604);
          final startData = quran.getPageData(startPage).first;
          final endData = quran.getPageData(endPage).last;

          return ThalabSheet(
            title: 'ختمتك للقرآن',
            subtitle: finished
                ? 'خلصت الختمة — تقبّل الله'
                : 'هدفك اليومي وحالة الختمة الحالية',
            padding: EdgeInsets.fromLTRB(
                18, 8, 18, MediaQuery.of(context).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                                    ThalabPalette.accent(context)),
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
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: thalabMuted(context)),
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
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: _textColor),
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
                            color: selected
                                ? ThalabPalette.onAccent(context)
                                : _textColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        selected: selected,
                        selectedColor: ThalabPalette.accent(context),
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
                            ThalabPalette.accent(context)
                                .withValues(alpha: 0.16),
                            _innerBg,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: ThalabPalette.accent(context)
                                .withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('ورد اليوم ($pagesPerDay ص)',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: thalabMuted(context))),
                                Text(
                                  '${quran.getSurahNameArabic(startData['surah'])} : ${startData['start']}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: _textColor),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_back_rounded,
                              color: ThalabPalette.accent(context)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('إلى (ص $endPage)',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: thalabMuted(context))),
                                Text(
                                  '${quran.getSurahNameArabic(endData['surah'])} : ${endData['end']}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: _textColor),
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
                            backgroundColor: ThalabPalette.accent(context),
                            foregroundColor: ThalabPalette.onAccent(context),
                            minimumSize: const Size(0, 50),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18)),
                          ),
                          onPressed: finished
                              ? null
                              : () {
                                  Navigator.pop(ctx);
                                  _openPage(startPage, khatmahOverride: true);
                                },
                          icon: Icon(finished
                              ? Icons.emoji_events_rounded
                              : Icons.play_arrow_rounded),
                          label: Text(
                            finished
                                ? 'ختمت القرآن، بارك الله فيك'
                                : 'ابدأ ورد اليوم (ص $startPage)',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                        ),
                        onPressed: done == 0
                            ? null
                            : () => _confirmResetKhatmah(setSheetState),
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
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      builder: (_) => ThalabSheet(
        title: 'العلامات المرجعية',
        // التوضيح بيحمل العدد بس؛ والحالة الفاضية بتحمل الرسالة كاملة —
        // عشان الحالة الواحدة ما تبقاش ليها صوتين.
        subtitle: sorted.isEmpty ? null : '${sorted.length} صفحة محفوظة',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sorted.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Icon(Icons.bookmark_border_rounded,
                        size: 34, color: ThalabPalette.inkTertiary(context)),
                    const SizedBox(height: 8),
                    Text('لسه مفيش صفحات متعلَّمة',
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: ThalabPalette.ink(context))),
                    const SizedBox(height: 3),
                    Text('علّم أي صفحة من القارئ وإحنا نحفظها لك هنا',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12,
                            color: ThalabPalette.inkSecondary(context))),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: sorted.map((p) {
                  final surahNum = quran.getPageData(p).first['surah'] as int;
                  return ActionChip(
                    avatar: Icon(Icons.bookmark_rounded,
                        size: 16, color: ThalabPalette.accent(context)),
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
    final double progress =
        (_completedPagesCount / 604).clamp(0.0, 1.0).toDouble();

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
          if (_isDownloadingOffline)
            _buildDownloadBanner()
          else if (!_offlineReady)
            _buildOfflineEntry(),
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
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          // صفحة صحيحة = رقم بين 1 و604 (بأرقام عربية أو هندية).
          int? pageOf() {
            final raw = ctrl.text.trim().replaceAllMapped(
                  RegExp('[\u0660-\u0669]'),
                  (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
                );
            final n = int.tryParse(raw);
            if (n == null || n < 1 || n > 604) return null;
            return n;
          }

          void go() {
            final n = pageOf();
            if (n == null) return;
            Navigator.pop(ctx);
            _openPage(n, khatmahOverride: false);
          }

          final page = pageOf();
          return ThalabSheet(
            title: 'الانتقال إلى صفحة',
            subtitle: 'رقم الصفحة في المصحف، من 1 إلى 604',
            padding: EdgeInsets.fromLTRB(
                18, 8, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w900),
                  onChanged: (_) => setSheetState(() {}),
                  decoration: InputDecoration(
                    hint: Text('رقم الصفحة',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ThalabPalette.inkTertiary(context))),
                    filled: true,
                    fillColor: ThalabPalette.surfaceSunken(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.inner),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (_) => go(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          foregroundColor: ThalabPalette.inkSecondary(context),
                          side: BorderSide(color: ThalabPalette.line(context)),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(ThalabRadius.inner)),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('إلغاء',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: page == null
                              ? ThalabPalette.surfaceSunken(context)
                              : ThalabPalette.accent(context),
                          foregroundColor: page == null
                              ? ThalabPalette.inkSecondary(context)
                              : ThalabPalette.onAccent(context),
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(ThalabRadius.inner)),
                        ),
                        // معطّل لحد ما يكون فيه رقم صفحة صحيح.
                        onPressed: page == null ? null : go,
                        child: const Text('انتقال',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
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

  /// مدخل تحميل المصحف للعمل بدون نت: الحجم مكتوب صريح قبل ما يبدأ.
  Widget _buildOfflineEntry() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: ThalabCard(
        kind: CardKind.quran,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        tint: DomainHue.quran.of(context),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MushafOfflineScreen()),
        ),
        child: Row(
          children: [
            ThalabIconChip(
              icon: Icons.cloud_download_rounded,
              color: DomainHue.quran.of(context),
              size: 34,
            ),
            const SizedBox(width: ThalabSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'حمّل المصحف للعمل بدون نت',
                    style: ThalabType.body.copyWith(
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.ink(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '604 صفحة • ${pagesSizeLabel(kMushafPageCount)} ميجا • جزء جزء',
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              textDirection: TextDirection.ltr,
              size: 18,
              color: ThalabPalette.inkTertiary(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: ThalabPalette.accent(context).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: ThalabPalette.accent(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'جاري التنزيل للقراءة بدون إنترنت: $_downloadedOfflineCount / 604',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _textColor),
            ),
          ),
        ],
      ),
    );
  }

  /// كل الاختصارات في شريط واحد أعلى الشاشة.
  Widget _buildShortcutsBar() {
    // كل الاختصارات بلون نطاق واحد: كان فيهم أزرق وبنفسجي وأحمر
    // وأخضر في نفس الشريط، فالشريط كان بيبان زي لوحة ألوان.
    final hue = DomainHue.quran.of(context);
    final items = <_TopShortcut>[
      _TopShortcut('بحث', Icons.search_rounded, hue, _openSearch),
      _TopShortcut('انتقال', Icons.input_rounded, hue, _openJumpDialog),
      _TopShortcut(
          'العلامات', Icons.bookmark_rounded, hue, _openBookmarksSheet),
      _TopShortcut('الورد', Icons.flag_rounded, hue, _openWirdSettingsSheet),
      // لو المصحف محمّل بالكامل، الاختصار يتحوّل لتأكيد جاهزية العمل بدون إنترنت
      if (_offlineReady)
        _TopShortcut('المصحف محمّل', Icons.offline_pin_rounded, hue, () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'المصحف كامل (604 صفحة) محفوظ على جهازك ويعمل بدون إنترنت ✓')),
          );
        })
      else
        _TopShortcut('بدون نت', Icons.download_for_offline_rounded, hue,
            _startOfflineDownloadAll),
    ];
    return ThalabCard(
      kind: CardKind.quran,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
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
                          color: _textColor),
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
    // حبر الشريط بيتحسب من أفتح درجة في التدرّج مش أبيض مفترض.
    final ink = ThalabPalette.on(ThalabPalette.accentBright(context));
    return GestureDetector(
      onTap: () => _openPage(_lastPage, khatmahOverride: _isKhatmahMode),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              ThalabPalette.accent(context),
              ThalabPalette.accentBright(context)
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: ThalabPalette.accent(context).withValues(alpha: 0.2),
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
                  decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                  child: Icon(Icons.play_arrow_rounded,
                      color: ThalabPalette.accentBright(context), size: 24),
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
                          color: ink,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          height: 1.2,
                        ),
                      ),
                      Text(
                        '${_isKhatmahMode ? 'الختمة • ' : ''}ص $_lastPage • الجزء $juz • ورد اليوم $pagesPerDay ص',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ink, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: ink.withValues(alpha: 0.25),
                valueColor: AlwaysStoppedAnimation<Color>(ink),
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
        color: ThalabPalette.surfaceSunken(context),
        borderRadius: BorderRadius.circular(ThalabRadius.inner + 2),
        border: Border.all(color: ThalabPalette.line(context)),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: ThalabPalette.accent(context),
          borderRadius: BorderRadius.circular(ThalabRadius.inner - 2),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: ThalabPalette.onAccent(context),
        unselectedLabelColor: _textColor,
        labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          border: Border.all(color: ThalabPalette.line(context)),
          boxShadow: ThalabShadow.card,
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
            color: selected ? ThalabPalette.accent(context) : _cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: selected ? ThalabPalette.accent(context) : _borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 14,
                    color: selected
                        ? ThalabPalette.onAccent(context)
                        : ThalabPalette.accentInk(context)),
                const SizedBox(width: 4),
              ],
              Text(
                '$label  $count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color:
                      selected ? ThalabPalette.onAccent(context) : _textColor,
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
              _filterChip('الكل', 0, 114),
              _filterChip('مكية', 1, makkiCount),
              _filterChip('مدنية', 2, 114 - makkiCount),
              _filterChip('المفضلة', 3, _favSurahs.length,
                  icon: Icons.star_rounded),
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
                            size: 70, mood: FoxMood.praying, showBadge: false),
                        const SizedBox(height: 10),
                        Text(
                          'لا توجد سور مفضلة بعد',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: _textColor),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اضغط النجمة بجانب أي سورة لإضافتها هنا',
                          style: TextStyle(
                              fontSize: 12, color: thalabMuted(context)),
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
                      // لون واحد لكل السور: الفرق مكية/مدنية في النص تحت
                      // الاسم، مش في لون الشارة. الشارة الكاملة للسورة الحالية بس.
                      final accent = ThalabPalette.accent(context);

                      return _QuranRow(
                        number: '$surahNum',
                        title: 'سورة $nameAr',
                        amiriTitle: true,
                        meta:
                            '${isMakki ? 'مكية' : 'مدنية'} • $versesCount آية',
                        trailing: 'ص $startPage',
                        accent: accent,
                        current: pages.contains(_lastPage),
                        textColor: _textColor,
                        mutedColor: thalabMuted(context),
                        dotColor: null,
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
            title: 'الجزء $juzNum',
            amiriTitle: false,
            meta:
                'يبدأ من سورة ${quran.getSurahNameArabic(firstSurah)} • آية $firstVerse',
            trailing: 'ص $page',
            accent: ThalabPalette.accent(context),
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
        path, Paint()..color = filled ? color : color.withValues(alpha: 0.12));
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
                      color: current ? ThalabPalette.on(accent) : accent,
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
                                  color: textColor)
                              : TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: textColor),
                        ),
                      ),
                      if (current) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            'أنت هنا',
                            style: TextStyle(
                                color: ThalabPalette.on(accent),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800),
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
                              color: dotColor, shape: BoxShape.circle),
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
                  color: mutedColor),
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
