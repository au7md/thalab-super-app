import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/labelled_switch.dart';

import 'package:flutter/foundation.dart' show compute, kDebugMode;

import '../../core/transitions.dart';

import 'package:flutter/rendering.dart';

import '../../core/haptics.dart';
import '../../core/khatma_ward_progress.dart';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;
import 'package:audio_session/audio_session.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/verse_text_style.dart';
import '../../core/ui_kit.dart';
import '../../core/motion.dart';
import '../../core/mushaf_page_integrity.dart';
import '../../core/screen_awake.dart';
import '../../core/storage_space.dart';
import '../../l10n/app_localizations.dart';
import 'mushaf_page_fill.dart';
import 'quran_search.dart';
import '../music/audio_channel_hub.dart';
import 'recitations_screen.dart';
import '../../core/error_log.dart';
import '../../core/content_sources.dart';
import '../../core/audio_playback_coordinator.dart';

part 'quran_mushaf_logic.dart';
part 'quran_mushaf_data.dart';
part 'quran_khatma.dart';
part 'quran_reader_marks.dart';
part 'quran_tafsir_data.dart';
part 'quran_audio_data.dart';
part 'quran_reader.dart';
part 'quran_reader_logic.dart';
part 'quran_reader_verse_sheet.dart';
part 'quran_reader_share.dart';
part 'quran_reader_index.dart';
part 'quran_reader_settings.dart';
part 'quran_reader_page.dart';
part 'quran_reader_search.dart';

/// صور صفحات المصحف تُستضاف على GitHub Pages لمستودع thalab.
/// حقوق الرسم لمجمع الملك فهد، ورخصة مساهمة quran.ws هي CC BY 4.0
/// (راجع docs/mushaf/NOTICE.md في ذلك المستودع).
const String kMushafPagesBaseUrl =
    'https://au7md.github.io/thalab/mushaf/v1.1.1';
const String kMushafPagesDirName = 'mushaf_pages_v2';

/// لون ورق صفحة المصحف الواحد: الشريط العلوي وخلفية الشاشة
/// وخلفية الصفحة نفسها لون واحد فلا فاصل بينها، فاتحًا وداكنًا.
const Color kMushafPaperLight = Color(0xFFFDF8EC);
const Color kMushafPaperNight = Color(0xFF211A14);

String _mushafPageUrl(int page) =>
    '$kMushafPagesBaseUrl/page_${page.toString().padLeft(3, '0')}.webp';

/// سقف حجم صفحة مصحف واحدة عند التنزيل: الصفحة الحقيقية مئات
/// الكيلوبايت، فأي أكبر من هذا رد غريب/خبيث لا يُكتب على الجهاز.
const int kMushafPageMaxBytes = 8 * 1024 * 1024;

/// هل تبدأ البايتات بترويسة WebP فعلًا (RIFF....WEBP)؟ صفحة خطأ
/// HTML بحالة 200 كانت تُحفظ كأنها صفحة مصحف.
bool isMushafWebpHeader(List<int> head) =>
    head.length >= 12 &&
    head[0] == 0x52 && // R
    head[1] == 0x49 && // I
    head[2] == 0x46 && // F
    head[3] == 0x46 && // F
    head[8] == 0x57 && // W
    head[9] == 0x45 && // E
    head[10] == 0x42 && // B
    head[11] == 0x50; // P

/// ملف آخر بيان بصمات صالح على الجهاز، بجانب الصفحات نفسها.
/// وجوده يعني أن البيان نُشر وجُلب بنجاح مرة على الأقل،
/// فغيابه/فساده بعدها لا يُهبط بالتحقق صامتًا إلى فحص
/// الترويسة وحده. مسار الصفحات مُصدَّر (v1.1.1) فمحتواه
/// ثابت بتصميمه؛ أي صفحات جديدة تحتاج مسار إصدار جديدًا.
Future<File> _mushafManifestCacheFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File(
    '${dir.path}/$kMushafPagesDirName/${MushafPageIntegrity.manifestName}',
  );
}

Future<Map<int, String>?> _readCachedMushafManifest() async {
  try {
    final file = await _mushafManifestCacheFile();
    if (!await file.exists()) return null;
    if (await file.length() > 256 * 1024) return null;
    return MushafPageIntegrity.parseManifest(await file.readAsString());
  } catch (e) {
    if (kDebugMode) debugPrint('quran manifest cache read: $e');
    return null;
  }
}

Future<void> _cacheMushafManifest(String text) async {
  try {
    final file = await _mushafManifestCacheFile();
    await file.parent.create(recursive: true);
    // كتابة ذرية: بيان ناقص بسبب قتل التطبيق لا يحل محل صالح.
    final tmp = File('${file.path}.part');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  } catch (e) {
    // فشل الحفظ لا يكسر التنزيل؛ البيان الحالي صالح لهذه الجولة.
    if (kDebugMode) debugPrint('quran manifest cache write: $e');
  }
}

/// يجلب بيان بصمات الصفحات من نفس أصل الاستضافة. عند أي
/// غياب/فشل/بيان ناقص يرجع لآخر بيان صالح محفوظ على
/// الجهاز إن وجد، وإلا null فيبقى فحص الترويسة والحجم
/// وحده ولا يُدّعى تحقق بصمة لم يحدث (انظر MushafPageIntegrity).
Future<Map<int, String>?> fetchMushafManifest(HttpClient client) async {
  try {
    final url = Uri.parse(
      '$kMushafPagesBaseUrl/${MushafPageIntegrity.manifestName}',
    );
    final req = await client.getUrl(url).timeout(const Duration(seconds: 15));
    final res = await req.close().timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      await res.drain<void>().timeout(const Duration(seconds: 15));
      return await _readCachedMushafManifest();
    }
    // البيان 604 أسطر قصيرة؛ سقف صارم حتى لا يُبتلع رد غريب.
    final bytes = <int>[];
    await for (final chunk in res.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      if (bytes.length > 256 * 1024) return await _readCachedMushafManifest();
    }
    final text = utf8.decode(bytes);
    final manifest = MushafPageIntegrity.parseManifest(text);
    if (manifest == null) return await _readCachedMushafManifest();
    await _cacheMushafManifest(text);
    return manifest;
  } catch (e) {
    if (kDebugMode) debugPrint('quran manifest: $e');
    return await _readCachedMushafManifest();
  }
}

/// صفحة محفوظة صالحة: حجم معقول وبنية WebP مكتملة (حجم
/// RIFF المعلن يساوي طول الملف)، لا مجرد وجود ملف بترويسة
/// سليمة — الملف المقطوع أثناء تنزيل/كتابة كان يُعدّ صفحة
/// كاملة. عند توفر [manifest] و[page] تُشترط مطابقة بصمة
/// SHA-256 أيضًا (عند التنزيل/الإصلاح؛ عدّ الجاهزية اليومي
/// بنيوي حتى لا تُحسب بصمة ٦٠٤ صفحات عند كل فتح).
Future<bool> isValidMushafPageFile(
  File file, {
  Map<int, String>? manifest,
  int? page,
}) async {
  try {
    final len = await file.length();
    if (len <= 1024 || len > kMushafPageMaxBytes) return false;
    if (manifest != null && page != null) {
      // قراءة واحدة للملف كله: البنية والبصمة من نفس
      // البايتات، لا فتحتان قد تختلفان لو تغيّر الملف بينهما.
      final bytes = await file.readAsBytes();
      if (bytes.length != len ||
          !MushafPageIntegrity.isStructurallyCompleteWebp(bytes, len)) {
        return false;
      }
      return MushafPageIntegrity.matchesManifest(manifest, page, bytes);
    }
    final raf = await file.open();
    try {
      final head = await raf.read(20);
      return MushafPageIntegrity.isStructurallyCompleteWebp(head, len);
    } finally {
      await raf.close();
    }
  } on PathNotFoundException {
    // صفحة غير منزّلة بعد: غيابها هو جواب الفحص نفسه أثناء
    // العدّ والتنزيل، لا خطأ يُسجَّل لكل صفحة من ٦٠٤.
    return false;
  } catch (e) {
    ErrorLog.instance.record(
      'quran: page integrity check failed',
      StackTrace.current,
      kind: 'quran',
      where: 'quran:page-integrity-check',
      errorType: '${e.runtimeType}',
    );
    return false;
  }
}

/// أرقام مشرقية (٠١٢٣) لأرقام الآيات والصفحات في الواجهة العربية.
/// رقم الآية داخل نص المصحف نفسه يبقى مشرقيًا دائمًا.
String toArabicDigits(int number) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  return number.toString().split('').map((c) {
    final d = int.tryParse(c);
    return d == null ? c : eastern[d];
  }).join();
}

String _verseDigits(BuildContext context, int verse) =>
    Localizations.localeOf(context).languageCode == 'ar'
    ? toArabicDigits(verse)
    : '$verse';

class QuranScreen extends StatefulWidget {
  const QuranScreen({
    super.key,
    this.initialPage,
    this.openKhatma = false,
    this.initialSurah,
    this.initialVerse,
  });

  /// صفحة تُفتح مباشرة في القارئ (ورد رفيقي/الكهف/محطة الضحى مثلًا).
  final int? initialPage;

  /// فتح شاشة الختمة مباشرة فوق رئيسية المصحف.
  final bool openKhatma;

  /// آية بعينها تُركَّز عند فتح [initialPage] (ويدجت آية اليوم).
  final int? initialSurah;
  final int? initialVerse;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final PageController _recentController = PageController();
  int _recentIndex = 0;
  int _lastPage = 1;
  Set<String> _favSurahs = {};
  List<_RecentActivity> _recent = const [];
  List<_KhatmaPlan> _khatmas = const [];

  bool _isDownloadingOffline = false;
  int _downloadedOfflineCount = 0;
  int _downloadOfflineTotal = 604;

  /// آخر نتيجة ناقصة/ملغاة تبقى في البانر بإعادة محاولتها
  /// حتى يغلقها المستخدم، لا تختفي بانتهاء الجولة.
  MushafDownloadResult? _lastDownloadResult;
  (int, int)? _lastDownloadRange;

  /// الصفحات المنزّلة فعلًا، لبوابة المساحة: الحجم التقريبي
  /// للناقص من النطاق وحده لا للنطاق كله.
  Set<int> _localDownloadedPages = const {};

  /// الصفحات المنزّلة فعلًا على الجهاز، لعلامة الصح بجانب
  /// السورة/الجزء المنزّل في القوائم وحالة التنزيل الحقيقية.

  /// المصحف محمّل بالكامل على الجهاز فعلاً (تم التحقق من الملفات لا من العلم فقط)
  bool _offlineReady = false;
  bool _didAutoOpen = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    MushafDownloadEngine.status.addListener(_onDownloadStatus);
    _loadProgress();
  }

  /// حالة المحرك هي المرجع: تنزيل بدأ من القارئ يظهر هنا
  /// بتقدمه، ونتيجته الناقصة تبقى حتى تُغلق يدويًا.
  void _onDownloadStatus() {
    final status = MushafDownloadEngine.status.value;
    if (!mounted || status == null) return;
    setState(() {
      _isDownloadingOffline = status.running;
      _downloadedOfflineCount = status.done;
      _downloadOfflineTotal = status.total;
      final result = status.result;
      if (!status.running && result != null && !result.complete) {
        _lastDownloadResult = result;
        _lastDownloadRange = (result.fromPage, result.toPage);
      }
    });
  }

  @override
  void dispose() {
    MushafDownloadEngine.status.removeListener(_onDownloadStatus);
    _tabController.dispose();
    _recentController.dispose();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final lastPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
    var recent = await _MushafStore.loadRecent(prefs);
    final khatmas = await _MushafStore.loadKhatmas(prefs);

    // أول تشغيل بعد التحديث، أو إغلاق التطبيق داخل القارئ: الأنشطة
    // الأخيرة تُبنى من آخر صفحة محفوظة أصلًا، فلا يبدأ المستخدم من صفر.
    if (recent.isEmpty || recent.first.page != lastPage) {
      final first = quran.getPageData(lastPage).first;
      final fromKhatma =
          (prefs.getBool('quran_is_khatmah_entry') ?? false) &&
          khatmas.any((plan) => !plan.finished);
      final activePlan = khatmas.where((plan) => !plan.finished).firstOrNull;
      recent = await _MushafStore.upsertRecent(
        prefs,
        _RecentActivity(
          page: lastPage,
          surah: first['surah'] as int,
          verse: first['start'] as int,
          kind: fromKhatma
              ? _MushafActivityKind.khatma
              : _MushafActivityKind.reading,
          planId: fromKhatma ? activePlan?.id : null,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _lastPage = lastPage;
      _favSurahs = (prefs.getStringList('quran_fav_surahs') ?? const [])
          .toSet();
      _recent = recent;
      _khatmas = khatmas;
      if (_recentIndex >= _recent.length) _recentIndex = 0;
    });
    await _checkOfflineReady();
    if (!_didAutoOpen && mounted) {
      _didAutoOpen = true;
      if (widget.openKhatma) {
        await _openKhatma();
      } else if (widget.initialPage != null) {
        await _openPage(
          widget.initialPage!,
          surah: widget.initialSurah,
          verse: widget.initialVerse,
          focusVerse: widget.initialVerse != null,
        );
      }
    }
  }

  /// يتحقق من اكتمال صفحات المصحف الـ604 على الجهاز فعلًا
  /// (كل ملف موجود وبنيته مكتملة)، ويزامن العلم مع الواقع
  /// في الاتجاهين. قبلًا كان العلم وحده بوابة الفحص: اكتمال
  /// بلا علم (تنزيل نطاقات متتابعة أكمل الكل، أو علم مُسح)
  /// لا يُكتشف أبدًا، وعلمٌ باقٍ فوق ملفات تالفة/مقطوعة
  /// يُصدَّق. الفحص دفعات متوازية حتى لا يطول فتح الشاشة.
  Future<void> _checkOfflineReady() async {
    var pages = <int>{};
    try {
      final dir = await getApplicationDocumentsDirectory();
      pages = await compute(scanMushafLocalPagesSync, dir.path);
    } catch (e) {
      if (kDebugMode) debugPrint('offline check: $e');
    }
    final ready = pages.length == 604;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('mushaf_offline_downloaded') != ready) {
      await prefs.setBool('mushaf_offline_downloaded', ready);
    }
    if (mounted) {
      setState(() {
        _offlineReady = ready;
        _localDownloadedPages = pages;
      });
    }
  }

  Future<void> _openPage(
    int pageNumber, {
    int? surah,
    int? verse,
    bool focusVerse = false,
    _MushafActivityKind kind = _MushafActivityKind.reading,
    String? planId,
  }) async {
    final safePage = pageNumber.clamp(1, 604);
    final first = quran.getPageData(safePage).first;
    final activitySurah = surah ?? first['surah'] as int;
    final activityVerse = verse ?? first['start'] as int;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_page', safePage);
    await prefs.setBool(
      'quran_is_khatmah_entry',
      kind == _MushafActivityKind.khatma,
    );
    final recent = await _MushafStore.upsertRecent(
      prefs,
      _RecentActivity(
        page: safePage,
        surah: activitySurah,
        verse: activityVerse,
        kind: kind,
        planId: planId,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (!mounted) return;
    setState(() {
      _lastPage = safePage;
      _recent = recent;
      _recentIndex = 0;
    });
    if (_recentController.hasClients) _recentController.jumpToPage(0);

    await Navigator.push(
      context,
      ThalabPageRoute(
        builder: (_) => QuranPageReaderScreen(
          initialPage: safePage,
          isKhatmahMode: kind == _MushafActivityKind.khatma,
          khatmaPlanId: planId,
          focusSurah: focusVerse ? activitySurah : null,
          focusVerse: focusVerse ? activityVerse : null,
          onDownloadAllRequested: ({onProgress}) =>
              _startOfflineDownload(onProgress: onProgress),
          onDownloadRangeRequested: (from, to, {onProgress}) =>
              _startOfflineDownload(
                fromPage: from,
                toPage: to,
                onProgress: onProgress,
              ),
        ),
      ),
    );
    await _loadProgress();
  }

  /// تنزيل نطاق صفحات (كامل أو جزء أو سورة) بمحرك واحد:
  /// صورة ومضلعات معًا، استكمال يتخطى الصالح، تقدم بعدد ما
  /// اكتمل فعلًا من النطاق، ونتيجة لا تدّعي اكتمال المصحف
  /// عند تنزيل سورة. رسالة النتيجة يعرضها طالب التنزيل
  /// (بطاقة «المزيد» أو قائمة النطاق) بنطاقها الصحيح.
  Future<MushafDownloadResult> _startOfflineDownload({
    int fromPage = 1,
    int toPage = 604,
    void Function(int done, int total)? onProgress,
  }) async {
    // بوابة مساحة قبل أي شبكة: الحجم التقريبي للناقص وحده،
    // والرفض نتيجة صريحة لا بدء ثم امتلاء وفشل غامض.
    final missingPages =
        (toPage - fromPage + 1) -
        mushafDownloadedInRange(_localDownloadedPages, fromPage, toPage);
    final approxBytes = mushafApproxDownloadBytes(missingPages);
    if (!mushafDownloadFits(await StorageSpace.freeBytes(), approxBytes)) {
      final result = MushafDownloadResult(
        fromPage: fromPage,
        toPage: toPage,
        downloaded: (toPage - fromPage + 1) - missingPages,
        missing: missingPages,
        insufficientSpace: true,
      );
      MushafDownloadEngine.status.value = MushafDownloadStatus(
        done: result.downloaded,
        total: result.total,
        running: false,
        result: result,
      );
      return result;
    }
    if (mounted) {
      setState(() {
        _isDownloadingOffline = true;
        _downloadedOfflineCount = 0;
        _downloadOfflineTotal = toPage - fromPage + 1;
        _lastDownloadResult = null;
        _lastDownloadRange = (fromPage, toPage);
      });
    }
    try {
      final result = await MushafDownloadEngine.downloadRange(
        fromPage: fromPage,
        toPage: toPage,
        onProgress: (done, total) {
          if (mounted) {
            setState(() {
              _downloadedOfflineCount = done;
              _downloadOfflineTotal = total;
            });
          }
          onProgress?.call(done, total);
        },
      );
      // الحالة من الملفات نفسها بعد الجولة، لا من نية التنزيل:
      // نطاق مكتمل قد يُكمل المصحف كله أو يبقى جزئيًا بصدق.
      await _checkOfflineReady();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('mushaf_offline_downloaded', _offlineReady);
      return result;
    } finally {
      if (mounted && !MushafDownloadEngine.isDownloading) {
        setState(() => _isDownloadingOffline = false);
      }
    }
  }

  void _openSearch() {
    showSearch(
      context: context,
      delegate: _QuranSmartSearchDelegate(
        l10n: AppLocalizations.of(context),
        // نتيجة آية تفتح صفحتها المصوّرة مع بطاقة الآية؛ نتيجة
        // سورة/صفحة كما كانت تمامًا بلا بطاقة.
        onSelectMatch: (match) => _openPage(
          match.page,
          surah: match.surahNum,
          verse: match.verseNum ?? 1,
          focusVerse: match.verseNum != null,
        ),
      ),
    );
  }

  Future<void> _openFavorites() async {
    await Navigator.push(
      context,
      ThalabPageRoute(
        builder: (_) => _MushafFavoritesScreen(
          onOpenPage: _openPage,
          onSearchMatch: (match) =>
              _openPage(match.page, surah: match.surahNum, verse: 1),
        ),
      ),
    );
    await _loadProgress();
  }

  Future<void> _openKhatma() async {
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    if (!mounted) return;
    setState(() => _khatmas = plans);
    await Navigator.push(
      context,
      ThalabPageRoute(
        builder: (_) => plans.isEmpty
            ? _KhatmaSetupScreen(
                initialStartPage: _lastPage,
                onOpenPage: _openPage,
              )
            : _KhatmaDetailsScreen(onOpenPage: _openPage),
      ),
    );
    await _loadProgress();
  }

  Future<void> _toggleFavSurah(int surahNum) async {
    Haptics.selectionClick();
    final favorites = _resolveFavoriteSurahs(_favSurahs);
    final adding = !favorites.contains(surahNum);
    if (adding) {
      favorites.add(surahNum);
    } else {
      favorites.remove(surahNum);
    }
    // عند أول تعديل تُكتب المفضلة بأرقام السور، بعد قراءة أي أسماء
    // قديمة وتحويلها، فلا تضيع سورة كانت محفوظة باسمها.
    final next = favorites.map((surah) => '$surah').toSet();
    setState(() => _favSurahs = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran_fav_surahs', next.toList()..sort());
  }

  /// الجزء الذي تقع فيه الصفحة الحالية.
  int _currentJuz() {
    final first = quran.getPageData(_lastPage).first;
    return quran.getJuzNumber(first['surah'] as int, first['start'] as int);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasActiveKhatma = _khatmas.any((plan) => !plan.finished);

    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: AppBar(
        backgroundColor: _mushafBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        toolbarHeight: 58,
        leadingWidth: 48,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: _MushafCircleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: l10n.commonBack,
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        titleSpacing: 4,
        // أربعة اختصارات دائرية بمساحة لمس كاملة؛ العنوان يصغر
        // على الشاشات الضيقة بدل ما يزاحمها أو يُقصّ.
        title: MediaQuery.sizeOf(context).width < 360
            ? const SizedBox.shrink()
            : Text(
                l10n.mushafQuranTitle,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: _mushafInk(context),
                  fontSize: MediaQuery.sizeOf(context).width < 390 ? 20 : 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
        // الترتيب بأمر أحمد: البحث مكان التلاوة والتلاوة مكان
        // البحث، وبينهما الختمة (كتاب مفتوح) والمفضلة كما هما.
        actions: [
          // بحث المصحف وحده هنا؛ البحث الشامل مكانه بانر رفيق.
          _MushafCircleButton(
            icon: Icons.search_rounded,
            tooltip: l10n.mushafSearchTitle,
            onPressed: _openSearch,
          ),
          _MushafCircleButton(
            icon: Icons.menu_book_rounded,
            tooltip: l10n.mushafKhatmaTitle,
            showDot: hasActiveKhatma,
            onPressed: _openKhatma,
          ),
          _MushafCircleButton(
            icon: Icons.bookmark_border_rounded,
            tooltip: l10n.mushafBookmarksFavoritesTitle,
            onPressed: _openFavorites,
          ),
          _MushafCircleButton(
            icon: Icons.headphones_rounded,
            tooltip: l10n.recitationsTitle,
            onPressed: () {
              Haptics.selectionClick();
              Navigator.of(context).push(
                ThalabPageRoute<void>(
                  builder: (_) => const RecitationsScreen(),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isDownloadingOffline || _lastDownloadResult != null)
            _buildDownloadBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
            child: Text(
              l10n.mushafRecentActivities,
              style: TextStyle(
                color: _mushafInk(context),
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          SizedBox(
            height: _recentCardHeight(context),
            child: PageView.builder(
              controller: _recentController,
              itemCount: _recent.length,
              onPageChanged: (index) => setState(() => _recentIndex = index),
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: _buildRecentCard(_recent[index]),
              ),
            ),
          ),
          _mushafDots(context, _recent.length, _recentIndex),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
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

  /// ارتفاع ويدجت المتابعة: ٦٤ عند الخط العادي كما في المحاكاة،
  /// ويكبر مع مقياس خط النظام حتى لا يفيض النص عند 1.3×/1.5×.
  double _recentCardHeight(BuildContext context) =>
      64 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);

  Widget _buildRecentCard(_RecentActivity activity) {
    final l10n = AppLocalizations.of(context);
    final plan = activity.planId == null
        ? null
        : _khatmas.where((item) => item.id == activity.planId).firstOrNull;
    final wardChunk = plan?.currentWardChunkPages ?? const <int>[];
    final wardDone = plan == null
        ? 0
        : wardChunk.where(plan.completedPages.contains).length;
    final subtitle = plan == null
        ? _uiDigits(context, l10n.mushafContinuePageOnly(activity.page))
        : _uiDigits(
            context,
            l10n.mushafContinueWard(
              activity.page,
              wardDone,
              wardChunk.isEmpty ? plan.pagesPerDay : wardChunk.length,
            ),
          );
    // ويدجت متابعة هادئة صغيرة (٦٤) كما في المحاكاة: علامة صغيرة،
    // سطر عنوان مضبوط وسطر بيانات، وزر انتقال صغير — بلا ازدحام.
    return Material(
      color: _mushafIsDark(context)
          ? ThalabPalette.nightCard
          : const Color(0xFFF2F7EA),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openPage(
          activity.page,
          surah: activity.surah,
          verse: activity.verse,
          kind: activity.kind,
          planId: activity.planId,
        ),
        child: Container(
          height: _recentCardHeight(context),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _mushafIsDark(context)
                  ? ThalabPalette.nightSoft
                  : const Color(0xFFDCE8CC),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _mushafIsDark(context)
                      ? ThalabPalette.nightSoft
                      : Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.bookmark_rounded,
                  size: 17,
                  color: Color(0xFF5F7D4A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.mushafContinueReading(
                        quran.getSurahNameArabic(activity.surah),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _mushafInk(context),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _mushafMuted(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                thalabForwardChevron(context),
                size: 20,
                color: _mushafMuted(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// بانر التنزيل: تقدم وإلغاء أثناء الجولة، وبعدها النتيجة
  /// الناقصة/الملغاة باقية بإعادة محاولتها حتى يغلقها
  /// المستخدم — لا حالة تختفي بانتهاء الجولة أو مغادرة القارئ.
  Widget _buildDownloadBanner() {
    final l10n = AppLocalizations.of(context);
    final result = _isDownloadingOffline ? null : _lastDownloadResult;
    return Container(
      key: const Key('mushaf_download_banner'),
      margin: const EdgeInsets.fromLTRB(18, 4, 18, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: ThalabPalette.orange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          if (_isDownloadingOffline)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ThalabPalette.orange,
              ),
            )
          else
            const Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: ThalabPalette.ember,
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _uiDigits(
                context,
                result != null
                    ? mushafDownloadResultMessage(
                        l10n,
                        result,
                        localPages: _localDownloadedPages.length,
                      )
                    : '${l10n.mushafDownloadStartedOffline} • '
                          '$_downloadedOfflineCount / $_downloadOfflineTotal',
              ),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _mushafInk(context),
              ),
            ),
          ),
          if (_isDownloadingOffline)
            TextButton(
              key: const Key('mushaf_download_banner_cancel'),
              onPressed: MushafDownloadEngine.cancelDownloads,
              child: Text(l10n.commonCancel),
            )
          else ...[
            if (_lastDownloadRange != null)
              TextButton(
                key: const Key('mushaf_download_banner_retry'),
                onPressed: () {
                  final range = _lastDownloadRange!;
                  unawaited(
                    _startOfflineDownload(fromPage: range.$1, toPage: range.$2),
                  );
                },
                child: Text(l10n.commonRetry),
              ),
            IconButton(
              key: const Key('mushaf_download_banner_close'),
              tooltip: l10n.commonCancel,
              onPressed: () => setState(() => _lastDownloadResult = null),
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabSwitcher() {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _mushafTabBg(context),
        borderRadius: BorderRadius.circular(99),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: _mushafCard(context),
          borderRadius: BorderRadius.circular(99),
          boxShadow: [
            BoxShadow(
              color: ThalabPalette.ember.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: _mushafIsDark(context)
            ? ThalabPalette.peach
            : ThalabPalette.ember,
        unselectedLabelColor: _mushafMuted(context),
        labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
        dividerColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        tabs: [
          Tab(height: 34, text: l10n.mushafSurahTab),
          Tab(height: 34, text: l10n.mushafJuzTab),
        ],
      ),
    );
  }

  Widget _buildSurahsList() {
    final l10n = AppLocalizations.of(context);
    final favorites = _resolveFavoriteSurahs(_favSurahs);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
      itemCount: 114,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final surahNum = index + 1;
        final isMakki = quran.getPlaceOfRevelation(surahNum) == 'Makkah';
        final startPage = quran.getSurahPages(surahNum).first;
        final isFavorite = favorites.contains(surahNum);
        return _QuranRow(
          number: _uiDigits(context, surahNum),
          title: quran.getSurahNameArabic(surahNum),
          amiriTitle: true,
          meta: _uiDigits(
            context,
            l10n.mushafSurahMeta(
              isMakki ? l10n.mushafMakki : l10n.mushafMadani,
              quran.getVerseCount(surahNum),
            ),
          ),
          current: quran.getSurahPages(surahNum).contains(_lastPage),
          isFav: isFavorite,
          onFav: isFavorite ? () => _toggleFavSurah(surahNum) : null,
          onLongPress: () => _toggleFavSurah(surahNum),
          onTap: () => _openPage(startPage, surah: surahNum, verse: 1),
        );
      },
    );
  }

  Widget _buildJuzList() {
    final l10n = AppLocalizations.of(context);
    final juzNow = _currentJuz();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
      itemCount: 30,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final juzNum = index + 1;
        final juzSurahs = quran.getSurahAndVersesFromJuz(juzNum);
        final firstSurah = juzSurahs.keys.first;
        final firstVerse = juzSurahs[firstSurah]!.first;
        final page = quran.getPageNumber(firstSurah, firstVerse);
        return _QuranRow(
          number: _uiDigits(context, juzNum),
          title: _uiDigits(context, l10n.mushafJuzTitle(juzNum)),
          amiriTitle: false,
          meta: _uiDigits(context, l10n.mushafJuzStartPage(page)),
          current: juzNum == juzNow,
          onTap: () => _openPage(page, surah: firstSurah, verse: firstVerse),
        );
      },
    );
  }
}

/// صف بطاقة موحّد للسور والأجزاء ونتائج البحث والمفضلة والفهرس.
class _QuranRow extends StatelessWidget {
  final String number;
  final String title;
  final bool amiriTitle;
  final String meta;
  final String? trailing;
  final bool current;

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isFav;
  final VoidCallback? onFav;

  const _QuranRow({
    required this.number,
    required this.title,
    required this.amiriTitle,
    required this.meta,
    required this.onTap,
    this.onLongPress,
    this.trailing,
    this.current = false,
    this.isFav = false,
    this.onFav,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final titleStyle = amiriTitle
        ? GoogleFonts.amiri(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: _mushafInk(context),
          )
        : TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: _mushafInk(context),
          );
    final metaStyle = TextStyle(color: _mushafMuted(context), fontSize: 13);
    return _MushafCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      onTap: onTap,
      onLongPress: onLongPress,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // عند أكبر خط أو عرض ضيق تنزل البيانات تحت العنوان بدل
          // ما تزاحم شارة «أنت هنا» وتفيض الصف.
          final compact =
              constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3;
          return Row(
            children: [
              _HexBadge(text: number),
              SizedBox(width: compact ? 10 : 14),
              Expanded(
                child: compact
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                          Text(
                            trailing ?? meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle,
                          ),
                        ],
                      )
                    : Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
              ),
              if (current) ...[
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _mushafPeach(context),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      l10n.mushafYouAreHere,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _mushafIsDark(context)
                            ? ThalabPalette.peach
                            : ThalabPalette.ember,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!compact)
                Flexible(
                  child: Text(
                    trailing ?? meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: metaStyle,
                  ),
                ),
              if (onFav != null)
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  tooltip: isFav ? l10n.mushafFavRemove : l10n.mushafFavAdd,
                  icon: Icon(
                    isFav ? Icons.star_rounded : Icons.star_border_rounded,
                    color: isFav
                        ? ThalabPalette.orange
                        : _mushafMuted(context).withValues(alpha: 0.55),
                    size: 21,
                  ),
                  onPressed: onFav,
                ),
            ],
          );
        },
      ),
    );
  }
}
