// شاشة البحث الشامل — مسار مستقل.
//
// مفيش تاب ولا أيقونة هنا عن قصد: مكان الدخول قرار المستخدم. الشاشة
// جاهزة إن الربط يبقى سطر واحد (`AppRoutes.push(context, AppRoute.search)`
// أو زرار في أي شاشة).
//
// قواعد ظاهرة للمستخدم:
// - البحث في: الآيات، الأذكار، الملاحظات (خزنة مفتوحة + سريعة)،
//   الأدوات وأقسام رفيق والإعدادات.
// - ملاحظات الخزنة بتظهر بس لو الجيب مفتوح في الذاكرة؛ الشاشة
//   **مابتفتحش** الجيب ولا بتطلب PIN، فمفيش فك تشفير من ورا
//   المستخدم. الملاحظات السريعة محلية غير مشفّرة فتظهر دائمًا.
// - «آخر ما بحثت» محلي على الجهاز وبيتمسح بزرار.

import 'dart:async';

// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import '../../core/search_history.dart';
import '../../core/theme.dart';
import '../../core/unified_search.dart';
import '../../core/vault2_models.dart';
import '../../core/vault2_store.dart';
import '../../core/vault_visibility.dart';
import '../../l10n/app_localizations.dart';
import '../more/more_registry.dart';
import '../more/quick_notes_screen.dart';
import '../more/system/app_settings_screen.dart';
import '../rafiq/adhkar_hub_screen.dart';
import '../rafiq/adhkar_reader_screen.dart';
import '../rafiq/quran_screen.dart';
import '../rafiq/rafiqi_screen.dart';
import '../rafiq/recitations_screen.dart';
import '../rafiq/sadaqah_screen.dart';
import 'unified_search_controller.dart';
import 'unified_search_feeds.dart';

class UnifiedSearchScreen extends StatefulWidget {
  const UnifiedSearchScreen({super.key});

  @override
  State<UnifiedSearchScreen> createState() => _UnifiedSearchScreenState();
}

class _UnifiedSearchScreenState extends State<UnifiedSearchScreen> {
  static const Duration _debounce = Duration(milliseconds: 220);

  final UnifiedSearchController _controller = UnifiedSearchController();
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();

  Timer? _timer;
  UnifiedSearchResults? _results;
  List<String> _recent = const <String>[];
  UnifiedSearchKind? _expanded;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // قفل الخزنة أو إخفاؤها أثناء فتح الشاشة ينعكس فورًا: الملاحظات
    // تُمسح من الفهرس والنتائج، وأداة الخزنة المخفية تختفي.
    Vault2Store.instance.addListener(_onVaultLockChanged);
    VaultVisibility.hidden.addListener(_onVaultHiddenChanged);
    // بعد أول إطار: الترجمة والـTheme محتاجين الـcontext يكون جاهز.
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  void _onVaultLockChanged() {
    if (Vault2Store.instance.unlocked) return;
    _controller.wipeVaultNotes();
    // الملاحظات السريعة ليست خزنة: تبقى معروضة بعد قفل الجيب.
    _purgeResults(
      (hit) =>
          hit.doc.kind == UnifiedSearchKind.note &&
          !hit.doc.id.startsWith(kQuickNoteDocPrefix),
    );
  }

  void _onVaultHiddenChanged() {
    if (!VaultVisibility.hidden.value) return;
    _controller.wipeVaultTool();
    _purgeResults(
      (hit) =>
          hit.doc.kind == UnifiedSearchKind.tool &&
          (hit.doc.id == 'vault' ||
              hit.doc.id == '${kSettingsDocPrefix}vault_secure' ||
              hit.doc.id == '${kSettingsDocPrefix}vault_hidden'),
    );
  }

  /// حذف نتائج معروضة فورًا (قفل/إخفاء) بلا انتظار بحث جديد،
  /// وتحديث إجمالي تصنيفها حتى لا يبقى «شوف الكل» بعدد شبح.
  void _purgeResults(bool Function(UnifiedSearchHit hit) test) {
    final results = _results;
    if (results == null || !results.hits.any(test)) return;
    final hits = results.hits.where((hit) => !test(hit)).toList();
    final totals = Map<UnifiedSearchKind, int>.of(results.totalsByKind);
    for (final kind in UnifiedSearchKind.values) {
      final removed = results.hits
          .where((hit) => hit.doc.kind == kind && test(hit))
          .length;
      if (removed == 0) continue;
      final remaining = hits.where((hit) => hit.doc.kind == kind).length;
      final total = (totals[kind] ?? remaining + removed) - removed;
      if (total <= 0) {
        totals.remove(kind);
      } else {
        totals[kind] = total < remaining ? remaining : total;
      }
    }
    if (!mounted) {
      _results = UnifiedSearchResults(hits, totals);
      return;
    }
    setState(() => _results = UnifiedSearchResults(hits, totals));
  }

  Future<void> _boot() async {
    final l10n = AppLocalizations.of(context);
    final store = Vault2Store.instance;
    // حالة الإخفاء المحفوظة قبل بناء الفهرس، وإلا أداة خزنة مخفية
    // تظهر لأن القيمة الحية لسه بافتراضيها قبل أول تحميل.
    final vaultHidden = await VaultVisibility.load();
    if (!mounted) return;
    // ملاحظات الخزنة بتروح للبحث بس لو الجيب مفتوح أصلًا — بلا فتح
    // ولا PIN. الملاحظات السريعة من تخزينها المحلي المعتمد مباشرة.
    final items = store.unlocked ? store.items : const <Vault2Item>[];
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final quickNotes = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
    _controller.ensureLoaded(
      l10n: l10n,
      vaultItems: items,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      vaultHidden: vaultHidden,
      quickNotes: [for (final n in quickNotes) (id: n.id, text: n.text)],
    );
    final recent = await SearchHistory.load();
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _ready = true;
    });
    // لا نفتح الكيبورد تلقائيًا: شاشة الدخول نفسها فيها اختصارات
    // وآخر بحث، والكيبورد كان بيغطيها ويخليها تبان فاضية.
  }

  @override
  void dispose() {
    Vault2Store.instance.removeListener(_onVaultLockChanged);
    VaultVisibility.hidden.removeListener(_onVaultHiddenChanged);
    _timer?.cancel();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _timer?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _expanded = null;
      });
      return;
    }
    // استعلام جديد = عرض مجمّع من الأول: توسيع تصنيف لاستعلام
    // سابق لا يلتصق بالجديد ويخفي باقي التصنيفات.
    if (_expanded != null) setState(() => _expanded = null);
    _timer = Timer(_debounce, () => _run(query, remember: false));
  }

  Future<void> _run(String query, {required bool remember}) async {
    // دفاع أخير لو القفل حصل بلا إشعار وصلنا: لا بحث في ملاحظات
    // خزنة مقفولة أبدًا.
    if (!Vault2Store.instance.unlocked) _controller.wipeVaultNotes();
    if (VaultVisibility.hidden.value) _controller.wipeVaultTool();
    // «شوف الكل» يعرض الكل فعلًا لا خمسين: سقف الآيات وحده ١٠٠٠
    // لأن كل نتيجة آية مقتطف مبني، وباقي التصنيفات محدودة بحجم
    // فهرسها المحلي أصلًا. العرض كسول (ListView.builder) فلا
    // تُبنى البطاقات إلا الظاهر منها.
    final limits = _expanded == null
        ? null
        : <UnifiedSearchKind, int>{
            _expanded!: _expanded == UnifiedSearchKind.ayah ? 1000 : 100000,
          };
    final results = _controller.search(query, limits: limits);
    if (!mounted) return;
    setState(() => _results = results);
    if (!remember) return;
    final recent = await SearchHistory.remember(query);
    if (!mounted) return;
    setState(() => _recent = recent);
  }

  void _submit(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    _timer?.cancel();
    _run(query, remember: true);
  }

  void _useRecent(String query) {
    _expanded = null;
    _input.text = query;
    _input.selection = TextSelection.collapsed(offset: query.length);
    _run(query, remember: true);
  }

  Future<void> _clearRecent() async {
    await SearchHistory.clear();
    if (!mounted) return;
    setState(() => _recent = const <String>[]);
  }

  /// فتح نتيجة = بحث ناجح يستحق السجل، حتى لو المستخدم ما ضغطش
  /// زر البحث في الكيبورد (المسار الشائع: كتابة ثم نقر نتيجة).
  Future<void> _rememberCurrentQuery() async {
    final query = _input.text.trim();
    if (query.isEmpty) return;
    final recent = await SearchHistory.remember(query);
    if (!mounted) return;
    setState(() => _recent = recent);
  }

  Future<void> _openHit(UnifiedSearchHit hit) async {
    // تحقق قابلية الفتح أولًا: نتيجة لا تفتح لا تدخل السجل.
    if (hit.doc.kind == UnifiedSearchKind.ayah) {
      final parts = hit.doc.id.split(':');
      if (parts.length != 2 ||
          int.tryParse(parts[0]) == null ||
          int.tryParse(parts[1]) == null) {
        return;
      }
    }
    if (hit.doc.kind == UnifiedSearchKind.tool &&
        !MoreRegistry.all.any((t) => t.id == hit.doc.id) &&
        !hit.doc.id.startsWith(kRafiqDocPrefix) &&
        !hit.doc.id.startsWith(kSettingsDocPrefix)) {
      return;
    }
    await _rememberCurrentQuery();
    if (!mounted) return;
    switch (hit.doc.kind) {
      case UnifiedSearchKind.ayah:
        final parts = hit.doc.id.split(':');
        if (parts.length != 2) return;
        final surah = int.tryParse(parts[0]);
        final verse = int.tryParse(parts[1]);
        if (surah == null || verse == null) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            // صفحة الآية نفسها تُفتح مباشرة ومركّزة عليها؛
            // بلا initialPage كانت النتيجة تقف عند بيت المصحف.
            builder: (_) => QuranScreen(
              initialPage: quran.getPageNumber(surah, verse),
              initialSurah: surah,
              initialVerse: verse,
            ),
          ),
        );
      case UnifiedSearchKind.tool:
        await _openToolHit(hit.doc.id);
      case UnifiedSearchKind.note:
        if (hit.doc.id.startsWith(kQuickNoteDocPrefix)) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => QuickNotesScreen(
                initialNoteId: hit.doc.id.substring(kQuickNoteDocPrefix.length),
              ),
            ),
          );
        } else {
          await AppRoutes.push(context, AppRoute.vault2);
        }
      case UnifiedSearchKind.dhikr:
        await _openDhikrHit(hit.doc.id);
    }
  }

  /// فتح الذكر بعينه في قارئ قسمه وموضعه، لا باب الأذكار فقط.
  /// معرّف غير معروف يرجع للباب بدل شاشة فارغة.
  Future<void> _openDhikrHit(String id) async {
    final hash = id.lastIndexOf('#');
    final index = hash > 0 ? int.tryParse(id.substring(hash + 1)) : null;
    final key = hash > 0 ? id.substring(0, hash) : '';
    for (final category in adhkarCategories()) {
      if (category.key != key || index == null) continue;
      if (index < 0 || index >= category.items.length) break;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => AdhkarReaderScreen(
            title: category.titleFor(AppLocalizations.of(context)),
            categoryKey: category.key,
            items: category.items,
            accent: category.color,
            initialIndex: index,
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    await AppRoutes.push(context, AppRoute.adhkar);
  }

  /// فتح نتيجة «أدوات وأقسام»: أداة «المزيد» بمسارها، وقسم رفيق
  /// بشاشته، وإدخال إعدادات بشاشة الإعدادات (أو شاشته الأصلية
  /// لمركز الإشعارات وسجل الأخطاء). شاشة الإعدادات لا تقبل مرساة
  /// تمرير من خارجها، فتُفتح من أولها وبحثها الداخلي يكمل.
  Future<void> _openToolHit(String id) async {
    if (id.startsWith(kRafiqDocPrefix)) {
      switch (id.substring(kRafiqDocPrefix.length)) {
        case 'mushaf':
          await AppRoutes.push(context, AppRoute.quran);
        case 'adhkar':
          await AppRoutes.push(context, AppRoute.adhkar);
        case 'tasbih':
          await AppRoutes.push(context, AppRoute.tasbih);
        case 'qibla':
          await AppRoutes.push(context, AppRoute.qibla);
        case 'calendar':
          await AppRoutes.push(context, AppRoute.hijriEvents);
        case 'ramadan':
          await AppRoutes.push(context, AppRoute.ramadanMode);
        case 'rafiqi':
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const RafiqiScreen()),
          );
        case 'sadaqah':
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const SadaqahScreen()),
          );
        case 'recitations':
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const RecitationsScreen()),
          );
      }
      return;
    }
    if (id.startsWith(kSettingsDocPrefix)) {
      switch (id.substring(kSettingsDocPrefix.length)) {
        case 'notifications_center':
          await AppRoutes.push(context, AppRoute.notificationsHub);
        case 'error_log':
          await AppRoutes.push(context, AppRoute.errorLog);
        default:
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const AppSettingsScreen()),
          );
      }
      return;
    }
    final match = MoreRegistry.all.where((t) => t.id == id);
    if (match.isEmpty) return;
    await match.first.open(context);
  }

  String _groupTitle(AppLocalizations l10n, UnifiedSearchKind kind) =>
      switch (kind) {
        UnifiedSearchKind.ayah => l10n.searchGroupAyahs,
        UnifiedSearchKind.dhikr => l10n.searchGroupAdhkar,
        UnifiedSearchKind.note => l10n.searchGroupNotes,
        UnifiedSearchKind.tool => l10n.searchGroupTools,
      };

  String _digits(int value) => String.fromCharCodes(
    '$value'.codeUnits.map(
      (c) => (c >= 0x30 && c <= 0x39) ? c + 0x660 - 0x30 : c,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final query = _input.text.trim();
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Material(
                    color: theme.cardColor,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: l10n.commonBack,
                      onPressed: () => Navigator.maybePop(context),
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        size: 21,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        textInputAction: TextInputAction.search,
                        onChanged: _onChanged,
                        onSubmitted: _submit,
                        style: TextStyle(color: ThalabPalette.text(context)),
                        decoration: InputDecoration(
                          hintText: l10n.searchHint,
                          hintStyle: TextStyle(
                            color: ThalabPalette.muted(context),
                          ),
                          isDense: true,
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: ThalabPalette.muted(context),
                          ),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: l10n.commonClose,
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: ThalabPalette.muted(context),
                                  ),
                                  onPressed: () {
                                    _input.clear();
                                    _onChanged('');
                                  },
                                ),
                          filled: true,
                          fillColor: theme.cardColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: ThalabPalette.muted(context)
                                  .withValues(alpha: 0.18),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: ThalabPalette.muted(context)
                                  .withValues(alpha: 0.18),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: theme.colorScheme.primary,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: !_ready
                  ? const Center(child: CircularProgressIndicator())
                  : query.isEmpty
                  ? _buildHome(l10n, theme)
                  : _buildResults(l10n, theme, query),
            ),
          ],
        ),
      ),
    );
  }

  IconData _kindIcon(UnifiedSearchKind kind) => switch (kind) {
    UnifiedSearchKind.ayah => Icons.menu_book_rounded,
    UnifiedSearchKind.dhikr => Icons.spa_rounded,
    UnifiedSearchKind.note => Icons.sticky_note_2_rounded,
    UnifiedSearchKind.tool => Icons.grid_view_rounded,
  };

  Future<void> _openKind(UnifiedSearchKind kind) async {
    switch (kind) {
      case UnifiedSearchKind.ayah:
        await AppRoutes.push(context, AppRoute.quran);
      case UnifiedSearchKind.dhikr:
        await AppRoutes.push(context, AppRoute.adhkar);
      case UnifiedSearchKind.note:
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (_) => const QuickNotesScreen()),
        );
      case UnifiedSearchKind.tool:
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (_) => const AppSettingsScreen()),
        );
    }
  }

  /// شاشة دخول كاملة حتى من غير سجل بحث: عنوان واضح، أربع بوابات
  /// لتصنيفات البحث، آخر بحث إن وجد، وتذكير خصوصية هادئ. لا تعرض
  /// أي محتوى خزنة؛ ملاحظاتها لا تدخل الفهرس إلا وهي مفتوحة أصلًا.
  Widget _buildHome(AppLocalizations l10n, ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Text(
          l10n.searchTitle,
          style: TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.w900,
            color: ThalabPalette.text(context),
          ),
        ),
        const SizedBox(height: 18),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            for (final kind in UnifiedSearchKind.values)
              Material(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openKind(kind),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor: theme.colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            _kindIcon(kind),
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          _groupTitle(l10n, kind),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: ThalabPalette.text(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.searchRecentTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  textStyle: theme.textTheme.labelLarge,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: _clearRecent,
                child: Text(l10n.searchRecentClear),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _recent)
                ActionChip(
                  avatar: Icon(
                    Icons.history_rounded,
                    size: 17,
                    color: ThalabPalette.muted(context),
                  ),
                  label: Text(entry),
                  labelStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: ThalabPalette.text(context),
                    fontWeight: FontWeight.w700,
                  ),
                  backgroundColor: theme.cardColor,
                  side: BorderSide(
                    color: ThalabPalette.muted(context).withValues(alpha: 0.16),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  onPressed: () => _useRecent(entry),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(
                Icons.lock_rounded,
                size: 19,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${l10n.onboardingPromiseDataOnDevice} • '
                  '${l10n.vaultEncryptedOnDevice}',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResults(AppLocalizations l10n, ThemeData theme, String query) {
    final results = _results;
    if (results == null) return const SizedBox.shrink();
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 42,
                color: ThalabPalette.muted(context),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.searchEmptyTitle,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.text(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.searchEmptyHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: ThalabPalette.muted(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final byKind = <UnifiedSearchKind, List<UnifiedSearchHit>>{};
    for (final hit in results.hits) {
      byKind.putIfAbsent(hit.doc.kind, () => <UnifiedSearchHit>[]).add(hit);
    }

    // صفوف مسطّحة (عنوان تصنيف أو نتيجة) تُبنى كسولًا: «شوف الكل»
    // قد يعرض مئات النتائج، وبناؤها كلها دفعة واحدة يجمّد الإطار.
    final rows = <(UnifiedSearchKind, UnifiedSearchHit?)>[];
    for (final kind in UnifiedSearchKind.values) {
      final hits = byKind[kind];
      if (hits == null || hits.isEmpty) continue;
      rows.add((kind, null));
      for (final hit in hits) {
        rows.add((kind, hit));
      }
    }
    final totalAll = UnifiedSearchKind.values.fold<int>(
      0,
      (sum, kind) => sum + results.totalOf(kind),
    );
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final (kind, hit) = rows[i];
        if (hit != null) return _hitTile(l10n, theme, hit);
        final hits = byKind[kind]!;
        final total = results.totalOf(kind);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                child: Text(
                  l10n.searchResultsSummary(
                    _digits(totalAll),
                    _digits(byKind.length),
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: theme.colorScheme.primary.withValues(
                      alpha: 0.12,
                    ),
                    child: Icon(
                      _kindIcon(kind),
                      size: 17,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _groupTitle(l10n, kind),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                  ),
                  if (total > hits.length && _expanded != kind)
                    TextButton(
                      // خط التطبيق صريحًا: زرار النص الافتراضي بياخد خط
                      // المنصة، والخط ده مش ضامن حروف عربية على كل جهاز.
                      style: TextButton.styleFrom(
                        textStyle: theme.textTheme.labelLarge,
                      ),
                      onPressed: () {
                        setState(() => _expanded = kind);
                        _run(query, remember: false);
                      },
                      child: Text(
                        '${l10n.searchSeeAll} '
                        '${l10n.searchGroupCount(_digits(total))}',
                      ),
                    )
                  else if (total > hits.length)
                    Text(
                      l10n.searchGroupCount(_digits(total)),
                      style: TextStyle(
                        fontSize: 12,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _hitTile(
    AppLocalizations l10n,
    ThemeData theme,
    UnifiedSearchHit hit,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openHit(hit),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: theme.colorScheme.primary.withValues(
                    alpha: 0.10,
                  ),
                  child: Icon(
                    _kindIcon(hit.doc.kind),
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hit.doc.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.4,
                          fontWeight: FontWeight.w900,
                          color: ThalabPalette.text(context),
                        ),
                      ),
                      if (hit.snippet.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _snippet(hit),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 15,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _snippet(UnifiedSearchHit hit) {
    final text = hit.snippet;
    final match = hit.snippetMatch;
    // نص الآية بخط القرآن المستخدم في شاشات المصحف، ونص الذكر بخط
    // Amiri: الاتنين فيهم علامات وقف قرآنية مش في خط الواجهة.
    // لون النص من أسطح الثيم (ليلي/نهاري) صريحًا: خطوط GoogleFonts
    // بلا لون كانت ترث الافتراضي وقد تختفي ليلًا فوق البطاقة.
    final base = switch (hit.doc.kind) {
      UnifiedSearchKind.ayah => GoogleFonts.amiriQuran(
        fontSize: 17,
        height: 2.0,
        color: ThalabPalette.text(context),
      ),
      UnifiedSearchKind.dhikr => GoogleFonts.amiri(
        fontSize: 14,
        height: 1.95,
        color: ThalabPalette.muted(context),
      ),
      _ => TextStyle(
        fontSize: 12.5,
        height: 1.8,
        color: ThalabPalette.muted(context),
      ),
    };
    if (match == null ||
        match.start < 0 ||
        match.end > text.length ||
        match.start >= match.end) {
      return Text(text, style: base);
    }
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: text.substring(0, match.start)),
          TextSpan(
            text: text.substring(match.start, match.end),
            style: TextStyle(
              fontWeight: FontWeight.w900,
              backgroundColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.16),
            ),
          ),
          TextSpan(text: text.substring(match.end)),
        ],
      ),
    );
  }
}
